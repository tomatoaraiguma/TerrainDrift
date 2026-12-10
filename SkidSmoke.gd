extends GPUParticles3D

# タイヤの真下から出る煙。
# 出た瞬間は車と同じ速度で動き、空気抵抗で減速して、その場に残って上へ昇る。
# update_smoke(タイヤの真下, 濃さ0〜1, 出すか, 車の速度, delta) を毎フレーム呼ぶ。

var puff_size := 2.4                # 煙1個の大きさ(m)。大きいほど重い
var smoke_tint := Color(0.95, 0.95, 0.95, 1.0)
var max_alpha := 0.18               # 1個あたりの濃さ
var spacing := 0.45                 # 煙を置く間隔(m)。大きいほど軽い
var hold_time := 0.25
var start_height := 0.4
var inherit_velocity := 1.0
var stop_time := 0.6
var rise_speed := 1.2

const MAX_AMOUNT := 90              # 最大数。lifetime 2.2秒なら最大 約41個/秒
const LIFETIME := 2.2
const TEX_SIZE := 64
const WARMUP_FRAMES := 3

# 4輪で共有（煙の絵は1回だけ作る）
static var _shared_tex: ImageTexture = null

var _hold := 0.0
var _pm: ParticleProcessMaterial
var _mat: StandardMaterial3D
var _warm := WARMUP_FRAMES

static func _get_soft_texture() -> ImageTexture:
	if _shared_tex != null:
		return _shared_tex
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var c := (TEX_SIZE - 1) * 0.5
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_shared_tex = ImageTexture.create_from_image(img)
	return _shared_tex

func _ready() -> void:
	top_level = true
	amount = MAX_AMOUNT
	lifetime = LIFETIME
	local_coords = false
	one_shot = false
	explosiveness = 0.0
	randomness = 0.8
	fixed_fps = 60
	interpolate = true
	draw_order = GPUParticles3D.DRAW_ORDER_INDEX      # 並べ替えなし＝軽い
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 20, 120))

	_pm = ParticleProcessMaterial.new()
	_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_pm.emission_box_extents = Vector3(0.15, 0.1, 0.15)
	_pm.direction = Vector3(0, 1, 0)
	_pm.spread = 15.0
	_pm.initial_velocity_min = 1.0
	_pm.initial_velocity_max = 2.0
	_pm.gravity = Vector3(0.0, 0.8, 0.0)
	_pm.damping_min = 1.0
	_pm.damping_max = 2.0
	_pm.angle_min = -180.0
	_pm.angle_max = 180.0
	_pm.scale_min = 0.7
	_pm.scale_max = 1.2

	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.3))
	sc.add_point(Vector2(0.5, 0.95))
	sc.add_point(Vector2(1.0, 1.6))
	var sct := CurveTexture.new()
	sct.curve = sc
	_pm.scale_curve = sct

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	g.colors = PackedColorArray([
		Color(1, 1, 1, 0.0),
		Color(1, 1, 1, 1.0),
		Color(1, 1, 1, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	_pm.color_ramp = gt

	process_material = _pm

	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat.billboard_keep_scale = true
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_texture = _get_soft_texture()
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_mat.disable_receive_shadows = true
	# ウォームアップ中は完全に透明（見えない）
	_mat.albedo_color = Color(smoke_tint.r, smoke_tint.g, smoke_tint.b, 0.0)

	var quad := QuadMesh.new()
	quad.size = Vector2(puff_size, puff_size)
	quad.material = _mat
	draw_pass_1 = quad

	# ウォームアップ：透明な煙を数フレームだけ出して、描画の準備を先に済ませる
	amount_ratio = 0.2
	emitting = true

func update_smoke(ground_pos: Vector3, strength: float, active: bool, car_vel: Vector3 = Vector3.ZERO, delta: float = 0.016) -> void:
	# ウォームアップ中は、位置だけ合わせて待つ（見えない）
	if _warm > 0:
		_warm -= 1
		global_transform = Transform3D(Basis.IDENTITY, ground_pos + Vector3.UP * start_height)
		if _warm == 0:
			emitting = false
			_mat.albedo_color = Color(smoke_tint.r, smoke_tint.g, smoke_tint.b, max_alpha)
		return

	var v := car_vel
	v.y = 0.0
	var speed := v.length()

	if active:
		_hold = hold_time

		var rate := speed / maxf(spacing, 0.05)
		var max_rate := float(MAX_AMOUNT) / LIFETIME
		amount_ratio = clampf(rate / max_rate, 0.2, 1.0) * lerpf(0.6, 1.0, strength)

		var h := v * inherit_velocity
		var vel := h + Vector3.UP * rise_speed
		var mag := vel.length()
		_pm.direction = vel / maxf(mag, 0.001)
		_pm.initial_velocity_min = mag * 0.88
		_pm.initial_velocity_max = mag * 1.12

		var decel := maxf(h.length() / maxf(stop_time, 0.1), 1.0)
		_pm.damping_min = decel * 0.8
		_pm.damping_max = decel * 1.2

		_pm.emission_box_extents = Vector3(0.15, 0.1, maxf(0.15, speed * delta * 0.5 + 0.1))
	else:
		_hold -= delta

	var basis := Basis.IDENTITY
	if speed > 0.5:
		basis = Basis.looking_at(v.normalized(), Vector3.UP)
	global_transform = Transform3D(basis, ground_pos + Vector3.UP * start_height)

	var want := _hold > 0.0
	if emitting != want:
		emitting = want
