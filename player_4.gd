extends VehicleBody3D

signal crashed(speed: float, world_pos: Vector3)

@export_group("car control")
@export var MAX_STEER = 0.5
@export var ENGINE_POWOR = 10000
@export var BRAKE_POWER = 25
@export var HANDBRAKE_POWER = 120
@export var steer_speed := 2.0

@export_group("Drift Assist ドリフト補助")
@export var forward_is_plus_z := true
@export var drift_enabled := true
@export var drift_enter_deg := 10.0
@export var drift_exit_deg := 5.0
@export var drift_min_speed := 6.0
@export var drift_top_speed := 30.0
@export var drift_thrust := 15000.0
@export var drift_handbrake_scale := 0.3
@export var drift_counter_scale := 0.01

@export_group("Mouse Control")
@export var use_mouse_control := true
@export var stick_radius := 100.0
@export var stick_curve := 1.5
@export var stick_deadzone := 0.04

@export_group("Steering Assist 自動カウンターステア")
@export var counter_steer_assist := 0.1
@export var assist_start_deg := 30.0
@export var assist_min_speed := 3.0

@export_group("Mesh Deformation")
@export var deform_shader: Shader
@export var deform_meshes: Array[MeshInstance3D] = []
@export var node_spacing := 0.3          # 小さいほど細かいへこみ（重くなる）
@export var max_deform := 0.5            # 1ノードの最大変位(m)
@export var cabin_ratio := 0.3
@export var cabin_mobility := 0.3        # キャビンのへこみやすさ(0=へこまない)

@export_group("Collision 小さい箱＋へこむ外殻")
## 自分で用意した「潰れない小さい箱」のCollisionShape3D。ここに入れたものだけ物理に残り、他は全部無効になる
@export var core_shapes: Array[CollisionShape3D] = []
## core_shapes が空のとき、メッシュより一回り小さい箱を自動で作る
@export var auto_core := true
@export var core_inset := 0.12           # 自動の箱をメッシュ外形より内側へ縮める量(m)。これがへこみ代

@export_group("Dent ぺこん")
## 壁として扱うレイヤーだけ（地面・Terrain3D・道路は含めない）
@export_flags_3d_physics var obstacle_mask: int = 1
@export var contact_reach := 0.15        # 壁にこの距離(m)まで近いノードをへこませる
@export var dent_per_speed := 0.2       # 衝突速度1m/sあたりのへこみ深さ(m)
@export var max_dent := 0.2              # 1回のへこみの最大深さ(m)。core_inset より少し大きめに
@export var min_dent_speed := 1.5        # この速さ(m/s)未満では速度ぶんのへこみは付けない
@export var dent_rate := 0.6             # 1フレームでへこみ目標に近づく割合(0〜1)
@export var dent_hardening := 3.0        # へこむほど硬くなる度合い
@export var spread_ring1 := 0.65         # 隣のノードへ広がる割合
@export var spread_ring2 := 0.3          # さらに隣へ広がる割合
@export var paint_range := 0.2
@export var min_crash_speed := 2.0

@export_group("Slide 滑り・跳ね返り防止")
@export var wall_max_ny := 0.5           # 法線Yの絶対値がこれ超は地面・坂とみなし無視
@export var ground_clearance := 0.15     # 車体の底からこの高さ以下は壁判定しない
@export var max_rebound := 0.5           # 壁から離れる速さの上限(m/s)。0で完全に跳ねない
@export var slide_friction := 0.8        # 壁に沿う速度の減衰(1/s)。小さいほどよく滑る
@export var contact_ang_damp := 2.0      # 接触中の回転の減衰(1/s)
@export var approach_memory := 0.25      # 衝突後この時間(s)だけ跳ね返り防止を効かせる
@export var body_friction := 0.2         # 車体の摩擦（PhysicsMaterial未設定時に作成）
@export var body_bounce := 0.0           # 車体の反発

@export_group("Ground Safety 地形にめり込まない")
@export var frozen_height := 0.2         # 底からこの高さ以下のノードは固定
@export var down_limit := 0.02           # 基準より下へ動ける最大量(m)
## Terrain3D・道路のレイヤー。0なら押し上げ補正なし
@export_flags_3d_physics var ground_mask: int = 0
@export var ground_check_disp := 0.02
@export var ground_margin := 0.05

@export_group("Damage Effects")
@export var engine_loss_at_full_damage := 0
@export var full_damage_disp := 0.08     # ノード平均変位がこれで「全壊」

@export_group("Rewind 巻き戻し")
@export var rewind_action := "rewind"
@export var rewind_interval := 0.5
@export var rewind_max_count := 10
@export var rewind_deform := true

@export_group("Air Control 空中挙動 (GTA風)")
@export var air_control_enabled := true
@export var air_detect_time := 0.15      # 全輪が浮いてからこの時間(s)で「空中」とみなす
## ピッチ(↑↓/W S)の立ち上がりの強さ(rad/s²)。大きいほどキビキビ
@export var air_pitch_rate := 7.0
## ロール(←→)の立ち上がりの強さ(rad/s²)
@export var air_roll_rate := 10.0
## ピッチの最大回転速度(rad/s)
@export var air_pitch_max := 2.2
## ロールの最大回転速度(rad/s)
@export var air_roll_max := 3.0
## キー入力がなめらかに0→1へ変わる速さ(1/s)。小さいほどゆっくり傾き始める
@export var air_input_smooth := 7.0
## 逆方向へ入れたときの反応倍率。大きいほど切り返しが速い
@export var air_reverse_boost := 2.0
## 入力を離したときに回転が止まる速さ(rad/s²)。小さいほど回りっぱなしになる
@export var air_stop_rate := 3.5
## 車体の左右の向き（ヨー）の回転の減衰(1/s)。空中で勝手にクルクル回らないようにする
@export var air_yaw_damp := 1.2
@export var air_gravity_scale := 0.6     # 空中の重力倍率。大きいほどストンと落ちる

@export_group("Landing Cushion 着地クッション")
@export var landing_cushion_enabled := true
@export var landing_min_air_time := 0.2      # この時間(s)以上浮いていたときだけ効かせる
@export var landing_fall_threshold := 4.0    # 落下速度(m/s)がこれを超えた分だけ吸収する
@export var landing_absorb := 0.6            # 超えた分の落下速度を吸収する割合(0〜1)
@export var landing_cushion_time := 0.35     # 着地後にクッションを効かせる時間(s)
@export var landing_ang_damp := 6.0          # 着地直後の回転の減衰(1/s)。時間とともに弱まる
@export var landing_level_strength := 4.0    # 着地直後に車体を水平へ戻す力(1/s²)。0で無効
@export var landing_damping_scale := 2.0     # 着地直後のサスの沈み込み減衰の倍率(damping_compression)

@export_group("Debug")
@export var debug_print := true

@onready var speed_label = $CanvasLayer/SpeedLabel
@onready var distance_label = $CanvasLayer/DistanceLabel

var total_distance: float = 0.0
const SAVE_PATH = "user://save_data.cfg"

var drifting := false

# 空中
var _air_time := 0.0
var _base_gravity_scale := 1.0
var _air_in_roll := 0.0
var _air_in_pitch := 0.0

# 着地クッション
var _lnd_air_time := 0.0
var _lnd_peak_fall := 0.0
var _landing_timer := 99.0
var _wheel_damp: Dictionary = {}         # VehicleWheel3D -> 元の damping_compression

# ノード
var _r := PackedVector3Array()
var _x := PackedVector3Array()
var _n0 := PackedVector3Array()
var _w := PackedFloat32Array()
var _node_scuff := PackedFloat32Array()
var _adj: Array = []

# 接触
var _probe_sphere: SphereShape3D
var _sph_q: PhysicsShapeQueryParameters3D
var _probe_box: BoxShape3D
var _box_q: PhysicsShapeQueryParameters3D
var _ground_sphere: SphereShape3D
var _gnd_q: PhysicsShapeQueryParameters3D
var _since_contact := 99.0
var _approach_timer := 99.0
var _v_buf: Array[Vector3] = []
var _dirty := false

var _core_size := Vector3.ZERO

# 描画
var _node_img: Image
var _node_tex: ImageTexture
var _aabb: AABB
var _deform_materials: Array[ShaderMaterial] = []
var _deform_ready := false

var damage_ratio := 0.0

# リワインド
var _history: Array[Dictionary] = []
var _rec_timer := 0.0

# マウス
var _dragging := false
var _drag_origin := Vector2.ZERO
var _stick := 0.0
var _stick_base: Panel
var _stick_knob: Panel

func _ready() -> void:
	_base_gravity_scale = gravity_scale
	for ch in get_children():
		if ch is VehicleWheel3D:
			_wheel_damp[ch] = ch.damping_compression
	if not InputMap.has_action(rewind_action):
		InputMap.add_action(rewind_action)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_R
		InputMap.action_add_event(rewind_action, ev)
	if physics_material_override == null:
		var pm := PhysicsMaterial.new()
		pm.friction = body_friction
		pm.bounce = body_bounce
		physics_material_override = pm
	load_distance()
	_setup_deformation()
	_create_stick_ui()

func _exit_tree() -> void:
	save_distance()

# ---------------- 向き・滑り ----------------

func _fwd() -> Vector3:
	var b := global_transform.basis.z
	return b if forward_is_plus_z else -b

func _right_axis() -> Vector3:
	var b := global_transform.basis.x
	return -b if forward_is_plus_z else b

func _fwd_speed() -> float:
	return _fwd().dot(linear_velocity)

func get_drift_angle_deg() -> float:
	var vf := _fwd_speed()
	var vr := _right_axis().dot(linear_velocity)
	if Vector2(vf, vr).length() < 0.5:
		return 0.0
	var beta := rad_to_deg(atan2(vr, vf))
	var s := signf(steering) if absf(steering) > 0.01 else 1.0
	return beta * s

# ---------------- 入力 ----------------

func _input(event: InputEvent) -> void:
	if use_mouse_control and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_drag_origin = get_viewport().get_mouse_position()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dragging = false

func _update_stick() -> void:
	_stick = 0.0
	if _dragging:
		var dx := clampf((get_viewport().get_mouse_position().x - _drag_origin.x) / stick_radius, -1.0, 1.0)
		if absf(dx) > stick_deadzone:
			_stick = signf(dx) * pow(absf(dx), stick_curve)

func _make_circle(d: float, fill: Color, parent: Node) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = Vector2(d, d)
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = Color(1, 1, 1, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(d * 0.5))
	p.add_theme_stylebox_override("panel", sb)
	p.visible = false
	parent.add_child(p)
	return p

func _create_stick_ui() -> void:
	var layer := get_node_or_null("CanvasLayer")
	if layer == null:
		layer = CanvasLayer.new()
		add_child(layer)
	_stick_base = _make_circle(stick_radius * 2.0, Color(1, 1, 1, 0.12), layer)
	_stick_knob = _make_circle(44.0, Color(1, 1, 1, 0.55), layer)

func _update_stick_ui() -> void:
	var active := use_mouse_control and _dragging
	_stick_base.visible = active
	_stick_knob.visible = active
	if active:
		var dx := clampf(get_viewport().get_mouse_position().x - _drag_origin.x, -stick_radius, stick_radius)
		_stick_base.position = _drag_origin - _stick_base.size * 0.5
		_stick_knob.position = _drag_origin + Vector2(dx, 0.0) - _stick_knob.size * 0.5

func _get_steer_input() -> float:
	if use_mouse_control and _dragging:
		return -_stick
	return Input.get_axis("ui_right", "ui_left")

func _get_throttle_input() -> float:
	var k := Input.get_axis("ui_down", "ui_up")
	k += float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	return clampf(k, -1.0, 1.0)

# ---------------- ノード構築 ----------------

func _cell(p: Vector3, s: float) -> Vector3i:
	return Vector3i(floori(p.x / s), floori(p.y / s), floori(p.z / s))

func _setup_deformation() -> void:
	if deform_shader == null:
		push_warning("deform_shader が未設定です。変形は無効です。")
		return

	var inv := global_transform.affine_inverse()

	# 1) 頂点を車のローカル空間で集める
	var surfs: Array = []
	var first := true
	for m in deform_meshes:
		if m == null or m.mesh == null:
			continue
		var t: Transform3D = inv * m.global_transform
		var nbasis: Basis = t.basis.inverse().transposed()
		for s in m.mesh.get_surface_count():
			if m.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays := m.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var nv = arrays[Mesh.ARRAY_NORMAL]
			var has_norm: bool = nv is PackedVector3Array and (nv as PackedVector3Array).size() == verts.size()
			var iv = arrays[Mesh.ARRAY_INDEX]
			var idx := PackedInt32Array()
			if iv is PackedInt32Array and (iv as PackedInt32Array).size() > 0:
				idx = iv
			else:
				idx.resize(verts.size())
				for i in verts.size():
					idx[i] = i
			var pos := PackedVector3Array()
			var nrm := PackedVector3Array()
			pos.resize(verts.size())
			nrm.resize(verts.size())
			for i in verts.size():
				var p: Vector3 = t * verts[i]
				pos[i] = p
				nrm[i] = (nbasis * (nv as PackedVector3Array)[i]).normalized() if has_norm else Vector3.UP
				if first:
					_aabb = AABB(p, Vector3.ZERO)
					first = false
				else:
					_aabb = _aabb.expand(p)
			surfs.append({"mesh": m, "s": s, "arrays": arrays, "pos": pos, "nrm": nrm, "idx": idx})
	if surfs.is_empty():
		push_warning("変形対象のメッシュ（三角形）が見つかりません。")
		return
	_aabb = _aabb.grow(0.05)

	# 2) 格子でまとめてノードにする
	var sp := maxf(node_spacing, 0.12)
	var cell_node := {}
	var pos_sum := PackedVector3Array()
	var nrm_sum := PackedVector3Array()
	var vcount := 0
	var cnt := PackedInt32Array()
	for sf in surfs:
		var pos: PackedVector3Array = sf["pos"]
		var nrm: PackedVector3Array = sf["nrm"]
		var vn := PackedInt32Array()
		vn.resize(pos.size())
		for i in pos.size():
			var c := _cell(pos[i], sp)
			var ni: int
			if cell_node.has(c):
				ni = cell_node[c]
			else:
				ni = pos_sum.size()
				cell_node[c] = ni
				pos_sum.append(Vector3.ZERO)
				nrm_sum.append(Vector3.ZERO)
				cnt.append(0)
			pos_sum[ni] += pos[i]
			nrm_sum[ni] += nrm[i]
			cnt[ni] += 1
			vn[i] = ni
		sf["vnode"] = vn
		vcount += pos.size()

	var count := pos_sum.size()
	_r.resize(count)
	_x.resize(count)
	_n0.resize(count)
	_w.resize(count)
	_node_scuff.resize(count)
	_node_scuff.fill(0.0)
	for i in count:
		_r[i] = pos_sum[i] / float(cnt[i])
		_x[i] = _r[i]
		var nn := nrm_sum[i]
		_n0[i] = nn.normalized() if nn.length() > 0.0001 else Vector3.UP

	# 3) キャビンは硬く、底は固定
	var ax := 0
	if _aabb.size.y > _aabb.size[ax]:
		ax = 1
	if _aabb.size.z > _aabb.size[ax]:
		ax = 2
	var ctr := _aabb.get_center()
	for i in count:
		var cz := (_r[i][ax] - ctr[ax]) / maxf(_aabb.size[ax], 0.001)
		_w[i] = cabin_mobility if absf(cz) <= cabin_ratio * 0.5 else 1.0
		if _r[i].y < _aabb.position.y + frozen_height:
			_w[i] = 0.0

	# 4) 隣接関係（三角形の辺）
	_adj.clear()
	for i in count:
		_adj.append([])
	var edge_set := {}
	for sf in surfs:
		var vn: PackedInt32Array = sf["vnode"]
		var idx: PackedInt32Array = sf["idx"]
		for t in range(0, idx.size() - 2, 3):
			var na := vn[idx[t]]
			var nb := vn[idx[t + 1]]
			var nc := vn[idx[t + 2]]
			for pr in [[na, nb], [nb, nc], [nc, na]]:
				var a: int = pr[0]
				var b: int = pr[1]
				if a == b:
					continue
				var lo := mini(a, b)
				var hi := maxi(a, b)
				var key := lo * count + hi
				if not edge_set.has(key):
					edge_set[key] = true
					_adj[lo].append(hi)
					_adj[hi].append(lo)

	# 5) ノード情報テクスチャ
	_node_img = Image.create(count, 4, false, Image.FORMAT_RGBAF)
	for i in count:
		_node_img.set_pixel(i, 0, Color(0, 0, 0, 0))
		_node_img.set_pixel(i, 1, Color(1, 0, 0, 0))
		_node_img.set_pixel(i, 2, Color(0, 1, 0, 0))
		_node_img.set_pixel(i, 3, Color(0, 0, 1, 0))
	_node_tex = ImageTexture.create_from_image(_node_img)

	# 6) GPUスキニング用の重み
	var skin: Dictionary = {}
	for sf in surfs:
		var pos: PackedVector3Array = sf["pos"]
		var c0 := PackedFloat32Array()
		var c1 := PackedFloat32Array()
		c0.resize(pos.size() * 4)
		c1.resize(pos.size() * 4)
		for v in pos.size():
			var cc := _cell(pos[v], sp)
			var bd: Array[float] = [INF, INF, INF, INF]
			var bi: Array[int] = [-1, -1, -1, -1]
			for dz in range(-1, 2):
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var ni: int = cell_node.get(Vector3i(cc.x + dx, cc.y + dy, cc.z + dz), -1)
						if ni < 0:
							continue
						var d := pos[v].distance_to(_r[ni])
						if d < bd[3]:
							var k := 3
							while k > 0 and d < bd[k - 1]:
								bd[k] = bd[k - 1]
								bi[k] = bi[k - 1]
								k -= 1
							bd[k] = d
							bi[k] = ni
			var ws: Array[float] = [0.0, 0.0, 0.0, 0.0]
			var wsum := 0.0
			for k in 4:
				if bi[k] >= 0 and (k == 0 or bd[k] < sp * 1.8):
					ws[k] = 1.0 / (bd[k] * bd[k] + sp * sp * 0.01)
					wsum += ws[k]
			for k in 4:
				c0[v * 4 + k] = float(maxi(bi[k], 0))
				c1[v * 4 + k] = ws[k] / wsum if wsum > 0.0 else 0.0
		skin["%d_%d" % [(sf["mesh"] as Node).get_instance_id(), sf["s"]]] = {"c0": c0, "c1": c1}

	# 7) メッシュ作り直し・マテリアル
	var custom_flags: int = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	for m in deform_meshes:
		if m == null or m.mesh == null:
			continue
		if m.material_override != null:
			push_warning("%s に material_override が設定されています。空にしてください。" % m.name)
		var old_mesh: Mesh = m.mesh
		var new_mesh := ArrayMesh.new()
		var skinned: Array[int] = []
		var olds: Array[Material] = []
		for s in old_mesh.get_surface_count():
			olds.append(m.get_active_material(s))
			var arrays := old_mesh.surface_get_arrays(s)
			var prim: Mesh.PrimitiveType = old_mesh.surface_get_primitive_type(s)
			var k := "%d_%d" % [m.get_instance_id(), s]
			if skin.has(k):
				arrays[Mesh.ARRAY_CUSTOM0] = skin[k]["c0"]
				arrays[Mesh.ARRAY_CUSTOM1] = skin[k]["c1"]
				new_mesh.add_surface_from_arrays(prim, arrays, [], {}, custom_flags)
				skinned.append(s)
			else:
				new_mesh.add_surface_from_arrays(prim, arrays)
			new_mesh.surface_set_material(s, olds[s])
		m.mesh = new_mesh

		for s in skinned:
			var old: Material = olds[s]
			var mat := ShaderMaterial.new()
			mat.shader = deform_shader
			mat.set_shader_parameter("node_tex", _node_tex)
			mat.set_shader_parameter("car_world", global_transform)
			mat.set_shader_parameter("car_inv_world", inv)
			if old is BaseMaterial3D:
				mat.set_shader_parameter("albedo_color", old.albedo_color)
				mat.set_shader_parameter("roughness", old.roughness)
				mat.set_shader_parameter("metallic", old.metallic)
				if old.albedo_texture:
					mat.set_shader_parameter("albedo_tex", old.albedo_texture)
					mat.set_shader_parameter("use_texture", true)
			m.set_surface_override_material(s, mat)
			_deform_materials.append(mat)
		m.extra_cull_margin = max_deform + 0.5

	# 8) 接触検出の準備
	_probe_sphere = SphereShape3D.new()
	_probe_sphere.radius = contact_reach
	_sph_q = PhysicsShapeQueryParameters3D.new()
	_sph_q.shape = _probe_sphere
	_sph_q.collision_mask = obstacle_mask
	_sph_q.exclude = [get_rid()]
	_probe_box = BoxShape3D.new()
	_box_q = PhysicsShapeQueryParameters3D.new()
	_box_q.shape = _probe_box
	_box_q.collision_mask = obstacle_mask
	_box_q.exclude = [get_rid()]
	_ground_sphere = SphereShape3D.new()
	_ground_sphere.radius = ground_margin
	_gnd_q = PhysicsShapeQueryParameters3D.new()
	_gnd_q.shape = _ground_sphere
	_gnd_q.collision_mask = ground_mask
	_gnd_q.exclude = [get_rid()]

	# 9) コリジョン：用意した箱だけ残し、あとは無効にする
	if not core_shapes.is_empty():
		for node in find_children("*", "CollisionShape3D", true, false):
			var cs := node as CollisionShape3D
			if cs != null and not core_shapes.has(cs):
				cs.set_deferred("disabled", true)
	elif auto_core:
		_build_core(ax)

	_deform_ready = true

	if debug_print:
		print("[car] 構築完了  頂点=%d  ノード=%d  コア=%s" % [vcount, count, str(_core_size)])

func _update_deform_matrices() -> void:
	var xf := global_transform
	var inv := xf.affine_inverse()
	for mat in _deform_materials:
		mat.set_shader_parameter("car_world", xf)
		mat.set_shader_parameter("car_inv_world", inv)

# ---------------- 描画用データ ----------------

func _normal_matrix(i: int) -> Basis:
	var nb: Array = _adj[i]
	if nb.size() < 2:
		return Basis.IDENTITY
	var n0 := _n0[i]
	var s0 := Vector3.ZERO
	var s1 := Vector3.ZERO
	var s2 := Vector3.ZERO
	var m0 := Vector3.ZERO
	var m1 := Vector3.ZERO
	var m2 := Vector3.ZERO
	var ri := _r[i]
	var xi := _x[i]
	for j in nb:
		var dr: Vector3 = _r[j] - ri
		var dp: Vector3 = _x[j] - xi
		s0 += dp * dr.x
		s1 += dp * dr.y
		s2 += dp * dr.z
		m0 += dr * dr.x
		m1 += dr * dr.y
		m2 += dr * dr.z
	var lam := (m0.x + m1.y + m2.z) / 3.0 + 0.000001
	s0 += n0 * (n0.x * lam)
	s1 += n0 * (n0.y * lam)
	s2 += n0 * (n0.z * lam)
	m0 += n0 * (n0.x * lam)
	m1 += n0 * (n0.y * lam)
	m2 += n0 * (n0.z * lam)
	var mb := Basis(m0, m1, m2)
	if absf(mb.determinant()) < 0.000000001:
		return Basis.IDENTITY
	var f := Basis(s0, s1, s2) * mb.inverse()
	if absf(f.determinant()) < 0.0001:
		return Basis.IDENTITY
	return f.inverse().transposed()

func _update_node_data() -> void:
	var disp_sum := 0.0
	for i in _x.size():
		var u := _x[i] - _r[i]
		var ul := u.length()
		disp_sum += ul
		var g := _normal_matrix(i)
		var paint := clampf(maxf(_node_scuff[i], ul / maxf(paint_range, 0.01)), 0.0, 1.0)
		_node_img.set_pixel(i, 0, Color(u.x, u.y, u.z, paint))
		_node_img.set_pixel(i, 1, Color(g.x.x, g.x.y, g.x.z, 0.0))
		_node_img.set_pixel(i, 2, Color(g.y.x, g.y.y, g.y.z, 0.0))
		_node_img.set_pixel(i, 3, Color(g.z.x, g.z.y, g.z.z, 0.0))
	_node_tex.update(_node_img)
	var avg := disp_sum / float(maxi(_x.size(), 1))
	damage_ratio = clampf(avg / maxf(full_damage_disp, 0.0001), 0.0, 1.0)
	_dirty = false

# ---------------- 潰れない小さい箱（自動作成） ----------------

func _build_core(_ax: int) -> void:
	for node in find_children("*", "CollisionShape3D", true, false):
		var old := node as CollisionShape3D
		if old != null and not old.disabled:
			old.set_deferred("disabled", true)
	var ctr := _aabb.get_center()
	var sz := _aabb.size
	var core := Vector3(
		maxf(sz.x - core_inset * 2.0, 0.3),
		maxf(sz.y - core_inset - 0.1, 0.2),
		maxf(sz.z - core_inset * 2.0, 0.3))
	var box := BoxShape3D.new()
	box.size = core
	var core_cs := CollisionShape3D.new()
	core_cs.shape = box
	core_cs.position = Vector3(ctr.x, _aabb.position.y + 0.1 + core.y * 0.5, ctr.z)
	add_child(core_cs)
	_core_size = core
	if debug_print:
		print("[car] 潰れない箱を作成 大きさ=%s" % str(core))

# ---------------- ぺこんと凹む ----------------

func _near_obstacle(space: PhysicsDirectSpaceState3D, xf: Transform3D, delta: float) -> bool:
	var m := linear_velocity.length() * delta * 2.0 + contact_reach + 0.2
	var bottom := _aabb.position.y + ground_clearance
	var top := _aabb.end.y + m
	if top <= bottom:
		return false
	var c := Vector3(_aabb.get_center().x, (bottom + top) * 0.5, _aabb.get_center().z)
	_probe_box.size = Vector3(_aabb.size.x + m * 2.0, top - bottom, _aabb.size.z + m * 2.0)
	_box_q.transform = xf * Transform3D(Basis.IDENTITY, c)
	return not space.intersect_shape(_box_q, 1).is_empty()

# ノード j を、方向 d（ローカル）へ少なくとも |d|*f だけへこませる（塑性＝戻らない）
func _apply_dent(j: int, d: Vector3, f: float) -> void:
	if _w[j] <= 0.0:
		return
	var t := d * f * minf(_w[j], 1.0)
	var tl := t.length()
	if tl < 0.0001:
		return
	var dir := t / tl
	var cur := _x[j] - _r[j]
	var along := cur.dot(dir)
	if along < tl:
		var harden := 1.0 + dent_hardening * cur.length() / maxf(max_dent, 0.001)
		cur += dir * ((tl - along) * dent_rate / harden)
		if cur.y < -down_limit:
			cur.y = -down_limit
		var cl := cur.length()
		if cl > max_deform:
			cur *= max_deform / cl
		_x[j] = _r[j] + cur
		_node_scuff[j] = minf(_node_scuff[j] + 0.25, 1.0)
		_dirty = true

func _step_shell(delta: float) -> void:
	var xf := global_transform
	var inv := xf.affine_inverse()
	var space := get_world_3d().direct_space_state

	if not _near_obstacle(space, xf, delta):
		return

	var low_y := _aabb.position.y + ground_clearance
	var center := xf * _aabb.get_center()
	var hit_i: Array[int] = []
	var hit_n: Array[Vector3] = []     # ワールド：壁→車
	var hit_f: Array[float] = []       # 近さ(0〜1)
	var hit_pen: Array[float] = []     # 壁にめり込んでいる量(m)
	var n_sum := Vector3.ZERO
	var p_sum := Vector3.ZERO
	var w_sum := 0.0

	for i in _x.size():
		if _r[i].y < low_y:
			continue
		var wp := xf * _x[i]
		_sph_q.transform = Transform3D(Basis.IDENTITY, wp)
		var ri := space.get_rest_info(_sph_q)
		if ri.is_empty():
			continue
		var p: Vector3 = ri["point"]
		var n: Vector3 = (ri["normal"] as Vector3).normalized()
		if n.dot(center - p) < 0.0:
			n = -n                       # 車の中心の側へ向ける（壁の内側でも正しく向く）
		if absf(n.y) > wall_max_ny:
			continue                     # 地面・坂は壁ではない
		var dist := (wp - p).dot(n)      # マイナス = 壁にめり込んでいる
		var prox := clampf(1.0 - dist / maxf(contact_reach, 0.001), 0.0, 1.0)
		if prox <= 0.0:
			continue
		hit_i.append(i)
		hit_n.append(n)
		hit_f.append(prox)
		hit_pen.append(maxf(-dist, 0.0))
		n_sum += n * prox
		p_sum += p * prox
		w_sum += prox

	if hit_i.is_empty():
		return

	var n_avg := n_sum.normalized()
	var cp := p_sum / w_sum

	# 直近の速度履歴から、壁へ向かっていた最大の速さを求める
	var approach := 0.0
	for v in _v_buf:
		approach = maxf(approach, -v.dot(n_avg))
	approach = maxf(approach, -linear_velocity.dot(n_avg))

	if approach > 1.0:
		_approach_timer = 0.0
	if approach >= min_crash_speed and _since_contact > 0.3:
		crashed.emit(approach, cp)
		if debug_print:
			print("[car] 衝突 速度=%.1f m/s  接触ノード=%d" % [approach, hit_i.size()])
	_since_contact = 0.0

	# ぺこん：めり込んだ量 + 衝突速度ぶんだけ、壁の法線方向へへこませる
	var speed_bonus := 0.0
	if approach > min_dent_speed:
		speed_bonus = approach * dent_per_speed
	for k in hit_i.size():
		var depth := minf(hit_pen[k] + speed_bonus * hit_f[k], max_dent)
		if depth < 0.003:
			continue
		var i := hit_i[k]
		var ln := (inv.basis * hit_n[k]).normalized()
		var dvec := -ln * depth          # 壁の向き（車の内側）へ押し込む
		_apply_dent(i, dvec, 1.0)
		for j in _adj[i]:
			_apply_dent(j, dvec, spread_ring1)
			for q in _adj[j]:
				if q != i:
					_apply_dent(q, dvec, spread_ring2)

	# 跳ね返り防止と滑り（衝突直後の短い間だけ）
	if _approach_timer < approach_memory:
		var vo := linear_velocity.dot(n_avg)
		if vo > max_rebound:
			linear_velocity -= n_avg * (vo - max_rebound)
		var vt := linear_velocity - n_avg * linear_velocity.dot(n_avg)
		linear_velocity -= vt * minf(slide_friction * delta, 1.0)
		angular_velocity *= maxf(1.0 - contact_ang_damp * delta, 0.0)

	# 地面にめり込んだノードを押し上げる
	_ground_pass(space, xf, inv)

	if _dirty:
		_update_node_data()

# 変形したノードが地面・道路に入っていたら押し上げる
func _ground_pass(space: PhysicsDirectSpaceState3D, xf: Transform3D, inv: Transform3D) -> void:
	if ground_mask == 0:
		return
	for i in _x.size():
		var u := _x[i] - _r[i]
		if u.length() < ground_check_disp:
			continue
		var wp := xf * _x[i]
		_gnd_q.transform = Transform3D(Basis.IDENTITY, wp)
		var ri := space.get_rest_info(_gnd_q)
		if ri.is_empty():
			continue
		var p: Vector3 = ri["point"]
		var n: Vector3 = (ri["normal"] as Vector3).normalized()
		if n.dot(wp - p) < 0.0:
			n = -n
		var push := (p + n * ground_margin - wp).dot(n)
		if push > 0.0:
			_x[i] = inv * (wp + n * minf(push, 0.3))
			_dirty = true

func repair_vehicle() -> void:
	if not _deform_ready:
		return
	for i in _x.size():
		_x[i] = _r[i]
	for ch in get_children():
		if ch is VehicleWheel3D and ch.has_method("reattach"):
			ch.reattach()
	_node_scuff.fill(0.0)
	_v_buf.clear()
	_approach_timer = 99.0
	_update_node_data()

# ---------------- リワインド ----------------

func _record_snapshot() -> void:
	var snap := {
		"xf": global_transform,
		"lv": linear_velocity,
		"av": angular_velocity,
		"steer": steering,
	}
	if rewind_deform and _deform_ready:
		snap["x"] = _x.duplicate()
		snap["scuff"] = _node_scuff.duplicate()
	_history.append(snap)
	if _history.size() > rewind_max_count:
		_history.pop_front()

func rewind_steps(n: int = 1) -> void:
	if _history.is_empty():
		return
	var idx := maxi(_history.size() - n, 0)
	var snap: Dictionary = _history[idx]
	_history.resize(idx)

	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, snap["xf"])
	linear_velocity = snap["lv"]
	angular_velocity = snap["av"]
	steering = snap["steer"]
	drifting = false
	_v_buf.clear()
	_approach_timer = 99.0
	_reset_air_state()

	if snap.has("x"):
		_x = (snap["x"] as PackedVector3Array).duplicate()
		_node_scuff = (snap["scuff"] as PackedFloat32Array).duplicate()
		_update_node_data()
	_rec_timer = 0.0

# ---------------- ドリフト補助 ----------------

func _update_drift_state() -> void:
	if not drift_enabled:
		drifting = false
		return
	var fs := _fwd_speed()
	var ang := absf(get_drift_angle_deg())
	if drifting:
		if ang < drift_exit_deg or fs < drift_min_speed * 0.5:
			drifting = false
	else:
		if ang > drift_enter_deg and fs > drift_min_speed:
			drifting = true

# ---------------- 空中挙動（GTA風） ----------------

func _is_grounded() -> bool:
	for ch in get_children():
		if ch is VehicleWheel3D and ch.is_in_contact():
			return true
	return false

# 回転速度 cur を、入力 input（-1〜1）に応じた目標へ近づける。入力なしなら止める
func _air_axis_step(cur: float, input: float, max_rate: float, accel: float, delta: float) -> float:
	if absf(input) < 0.01:
		return move_toward(cur, 0.0, air_stop_rate * delta)
	var target := input * max_rate
	var a := accel
	if absf(cur) > 0.05 and signf(cur) != signf(target):
		a *= air_reverse_boost           # 逆向きへ入れたときは素早く切り返す
	return move_toward(cur, target, a * delta)

func _update_air(delta: float) -> void:
	if not air_control_enabled:
		return
	if _is_grounded():
		_air_time = 0.0
	else:
		_air_time += delta

	var airborne := _air_time > air_detect_time
	gravity_scale = air_gravity_scale if airborne else _base_gravity_scale
	if not airborne:
		_air_in_roll = 0.0
		_air_in_pitch = 0.0
		return

	# 左(＋入力)でロール左、Wでピッチ下げ。軸は車の前方向／右方向まわり
	var roll_cmd := -_get_steer_input()
	var pitch_cmd := -_get_throttle_input()

	# キー入力をなめらかにして、アナログのように傾け始める
	_air_in_roll = move_toward(_air_in_roll, roll_cmd, air_input_smooth * delta)
	_air_in_pitch = move_toward(_air_in_pitch, pitch_cmd, air_input_smooth * delta)

	var fwd := _fwd()
	var rt := _right_axis()
	var up := global_transform.basis.y
	var av := angular_velocity

	var w_roll := av.dot(fwd)
	var w_pitch := av.dot(rt)
	var w_yaw := av.dot(up)

	w_roll = _air_axis_step(w_roll, _air_in_roll, air_roll_max, air_roll_rate, delta)
	w_pitch = _air_axis_step(w_pitch, _air_in_pitch, air_pitch_max, air_pitch_rate, delta)
	w_yaw *= maxf(1.0 - air_yaw_damp * delta, 0.0)

	angular_velocity = fwd * w_roll + rt * w_pitch + up * w_yaw

# ---------------- 着地クッション ----------------

func _set_wheel_damping(scale: float) -> void:
	for ch in _wheel_damp.keys():
		if is_instance_valid(ch):
			ch.damping_compression = _wheel_damp[ch] * scale

func _end_landing() -> void:
	_landing_timer = 99.0
	_set_wheel_damping(1.0)

func _reset_air_state() -> void:
	_air_time = 0.0
	_air_in_roll = 0.0
	_air_in_pitch = 0.0
	_lnd_air_time = 0.0
	_lnd_peak_fall = 0.0
	gravity_scale = _base_gravity_scale
	_end_landing()

func _start_landing() -> void:
	# 着地の瞬間に、しきい値を超えた落下速度の一部を吸収する
	var excess := _lnd_peak_fall - landing_fall_threshold
	var absorbed := excess * clampf(landing_absorb, 0.0, 1.0)
	if linear_velocity.y < 0.0:
		linear_velocity.y = minf(linear_velocity.y + absorbed, 0.0)
	_landing_timer = 0.0
	_set_wheel_damping(landing_damping_scale)
	if debug_print:
		print("[car] 着地 落下速度=%.1f m/s  吸収=%.1f m/s" % [_lnd_peak_fall, absorbed])

func _update_landing(delta: float) -> void:
	if not landing_cushion_enabled:
		if _landing_timer < 99.0:
			_end_landing()
		return

	# 空中にいた時間と、最大の落下速度を記録して、接地した瞬間に着地とみなす
	if _is_grounded():
		if _lnd_air_time >= landing_min_air_time and _lnd_peak_fall > landing_fall_threshold:
			_start_landing()
		_lnd_air_time = 0.0
		_lnd_peak_fall = 0.0
	else:
		_lnd_air_time += delta
		_lnd_peak_fall = maxf(_lnd_peak_fall, -linear_velocity.y)

	if _landing_timer >= 99.0:
		return

	_landing_timer += delta
	if _landing_timer >= landing_cushion_time:
		_end_landing()
		return

	# 時間とともに弱まる補正（1 → 0）
	var fade := 1.0 - _landing_timer / maxf(landing_cushion_time, 0.001)

	var av := angular_velocity
	av *= maxf(1.0 - landing_ang_damp * fade * delta, 0.0)

	# 車体が極端に傾いていなければ、水平へゆっくり戻す
	var up := global_transform.basis.y
	if landing_level_strength > 0.0 and up.dot(Vector3.UP) > 0.3:
		av += up.cross(Vector3.UP) * landing_level_strength * fade * delta
	angular_velocity = av

# ---------------- 物理処理 ----------------

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("reset_key"):
		reset_vehicle()

	if Input.is_action_just_pressed(rewind_action):
		rewind_steps(1)

	total_distance += linear_velocity.length() * delta

	_update_air(delta)
	_update_landing(delta)

	_update_drift_state()

	if drifting:
		var throttle := _get_throttle_input()
		if throttle > 0.0 and _fwd_speed() < drift_top_speed and not Input.is_action_pressed("ui_select"):
			apply_central_force(_fwd() * drift_thrust * throttle)

	if _deform_ready:
		_since_contact += delta
		_approach_timer += delta
		_step_shell(delta)
		_v_buf.append(linear_velocity)      # 衝突の少し前の速度を残す
		if _v_buf.size() > 4:
			_v_buf.pop_front()

	_rec_timer += delta
	if _rec_timer >= rewind_interval:
		_rec_timer -= rewind_interval
		_record_snapshot()

func reset_vehicle() -> void:
	var target_position = global_transform.origin + Vector3(0, 1.0, 1.0)

	PhysicsServer3D.body_set_state(
		get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM,
		Transform3D(Basis.IDENTITY, target_position)
	)

	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steering = 0.0
	engine_force = 0.0
	brake = 0.0
	drifting = false
	_reset_air_state()

	_history.clear()
	repair_vehicle()
	save_distance()

func _process(delta: float) -> void:
	if _deform_ready:
		_update_deform_matrices()

	_update_stick()
	_update_stick_ui()

	var forward_speed := _fwd_speed()
	var speed_factor = clamp(1.0 - (abs(forward_speed) / 200.0), 0.3, 1.0)
	var current_max_steer = MAX_STEER * speed_factor

	var assist := 0.0
	var vf := _fwd_speed()
	var vr := _right_axis().dot(linear_velocity)
	var spd := linear_velocity.length()
	if vf > 1.0 and spd > assist_min_speed:
		var beta := atan2(vr, vf)
		var over := absf(beta) - deg_to_rad(assist_start_deg)
		if over > 0.0:
			var k := counter_steer_assist * (drift_counter_scale if drifting else 1.0)
			assist = clampf(-signf(beta) * over * k, -MAX_STEER, MAX_STEER)
	var target_steer = clampf(_get_steer_input() * current_max_steer + assist, -MAX_STEER, MAX_STEER)
	steering = move_toward(steering, target_steer, steer_speed * delta)

	var input_forward = _get_throttle_input()
	engine_force = 0.0
	brake = 0.0

	var current_speed_kmh = linear_velocity.length() * 3.6

	var high_speed_boost = 1.0
	if abs(forward_speed) > 100.0:
		var excess_speed = abs(forward_speed) - 100.0
		high_speed_boost += (excess_speed / 200.0) * 2

	var power_mult = 1.0 - damage_ratio * engine_loss_at_full_damage

	if input_forward > 0:
		if forward_speed < -2.0: brake = BRAKE_POWER
		else: engine_force = input_forward * ENGINE_POWOR * high_speed_boost * power_mult
	elif input_forward < 0:
		if forward_speed > 2.0: brake = BRAKE_POWER
		else: engine_force = input_forward * (ENGINE_POWOR * 0.5) * power_mult

	if Input.is_action_pressed("ui_select"):
		brake = HANDBRAKE_POWER * (drift_handbrake_scale if drifting else 1.0)

	speed_label.text = str(floor(current_speed_kmh)) + " km/h"
	distance_label.text = str(snapped(total_distance / 1000.0, 0.01)) + " km"

# ---------------- 保存 ----------------

func save_distance() -> void:
	var config := ConfigFile.new()
	config.set_value("PlayerData", "total_distance", total_distance)
	config.save(SAVE_PATH)

func load_distance() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		total_distance = config.get_value("PlayerData", "total_distance", 0.0)
