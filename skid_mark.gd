extends MeshInstance3D

# ---- 調整用 ----
var max_points := 400
var half_width := 0.11        # 片側の幅(m)。タイヤ幅に合わせる
var min_dist := 0.12          # 点を打つ最小間隔(m)
var lift := 0.04              # 路面からの浮き(m)
var fade_time := 15.0         # 描画が止まってから消えるまでの時間(s)
var uv_tile := 1.0            # 1mごとにUVのvを1進める

var points: Array[Vector3] = []
var normals: Array[Vector3] = []
var strengths: Array[float] = []
var dists: Array[float] = []   # 線の始点からの累積距離
var _total := 0.0
var _age := 0.0
var _finished := false
var _mat: ShaderMaterial

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 rubber_color : source_color = vec4(0.02, 0.02, 0.02, 1.0);
uniform float fade = 1.0;
uniform float opacity = 0.9;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float u = UV.x;                 // 0..1 幅方向
	float v = UV.y;                 // 長さ方向(m)
	float strength = COLOR.a;       // 滑りの強さ
	float taper = COLOR.r;          // 始点・終点の細り(0..1)

	float across = abs(u - 0.5) * 2.0;           // 中央0 → 端1
	float edge_soft = 1.0 - smoothstep(0.7, 1.0, across);

	// 溝(トレッド)に沿った縦すじ
	float streak = vnoise(vec2(u * 22.0, v * 1.2));
	// ゴムの細かい粒
	float grain = vnoise(vec2(u * 70.0, v * 45.0));
	// 大きなかすれ(弱いほどかすれる)
	float patch = vnoise(vec2(u * 9.0, v * 3.5));

	// タイヤの両端は荷重が高くて濃い
	float ridge = smoothstep(0.55, 0.9, across) * 0.35;

	float a = (0.55 + 0.45 * streak) * mix(0.65, 1.0, grain);
	a += ridge;
	a *= smoothstep(0.55 - strength * 0.5, 0.8 - strength * 0.5, patch + 0.3 * grain);
	a *= strength;
	a *= edge_soft * taper * fade * opacity;

	ALBEDO = rubber_color.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

func _ready() -> void:
	mesh = ImmediateMesh.new()
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.render_priority = 1
	material_override = _mat

# pos: 接地点, normal: 路面の法線, strength: 0〜1(濃さ)
func add_point(pos: Vector3, normal: Vector3 = Vector3.UP, strength: float = 1.0) -> void:
	var p := pos + normal * lift
	if not points.is_empty():
		var d := points[-1].distance_to(p)
		if d < min_dist:
			return
		_total += d
	points.append(p)
	normals.append(normal)
	strengths.append(clampf(strength, 0.0, 1.0))
	dists.append(_total)
	if points.size() > max_points:
		points.remove_at(0)
		normals.remove_at(0)
		strengths.remove_at(0)
		dists.remove_at(0)
	_rebuild()

# 描画が止まったら呼ぶ。時間で薄れて消える
func finish() -> void:
	_finished = true

func _rebuild() -> void:
	var im := mesh as ImmediateMesh
	im.clear_surfaces()
	var n := points.size()
	if n < 2:
		return

	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		# 前後の向きの平均で、カーブでも折れずに滑らかに
		var dir := Vector3.ZERO
		if i > 0:
			dir += (points[i] - points[i - 1]).normalized()
		if i < n - 1:
			dir += (points[i + 1] - points[i]).normalized()
		if dir.length() < 0.0001:
			dir = Vector3.FORWARD
		var side := dir.cross(normals[i]).normalized() * half_width

		# 始点・終点を細くする
		var taper := minf(minf(float(i), float(n - 1 - i)) / 5.0, 1.0)
		var c := Color(taper, 0.0, 0.0, strengths[i])
		var v := dists[i] * uv_tile

		im.surface_set_color(c)
		im.surface_set_uv(Vector2(0.0, v))
		im.surface_add_vertex(points[i] - side)
		im.surface_set_color(c)
		im.surface_set_uv(Vector2(1.0, v))
		im.surface_add_vertex(points[i] + side)
	im.surface_end()

func _process(delta: float) -> void:
	if _finished:
		_age += delta
		if _age > fade_time:
			queue_free()
		else:
			_mat.set_shader_parameter("fade", 1.0 - _age / fade_time)
