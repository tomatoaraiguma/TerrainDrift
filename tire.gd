extends VehicleWheel3D

const SkidSmoke := preload("res://SkidSmoke.gd")

# ---------------- グリップ ----------------
# カーブの横軸は -1〜1。縦軸はグリップの割合（1.0 = normal_grip）。
# カーブを使う場合は、エディタで Curve の min_domain = -1、max_domain = 1 にしておく。
#
# 前輪：横 = ハンドルの切れ量（左が＋、右が－）。
#   左右対称にして、両端（切っている）を強く、中央（直進）を弱くする。
# 後輪：横 = 進行方向とのズレ角 ÷ rear_max_angle_deg（90°なら 0.33 = 30°）。
#   ＋側 = ハンドルを切った向きに滑っている（ドリフト中）
#    0   = 滑り始め
#   －側 = 逆向きに滑っている（カウンターステア側）
#   ＋側の 0〜0.33 を弱くすると滑り、立ち上がる位置が滑りの止まる角度になる。
#   －側は強くして、ハンドルを戻す／逆に切ると、すぐグリップが戻るようにする。
# カーブを空にすると、下の標準カーブが使われる。
@export_group("Grip グリップ")
@export var normal_grip: float = 1.2         # グリップの強さ（カーブの値1.0のときの値）
@export var drift_steer: float = 0.15        # ハンドルがこの角度(ラジアン)以上で「しっかり切っている」扱い
@export var rear_max_angle_deg: float = 90.0 # rear_curve の端(±1)の角度(度)
@export var front_curve: Curve               # 前輪のカーブ（横=ハンドルの切れ量 -1〜1）
@export var rear_curve: Curve                # 後輪のカーブ（横=ズレ角 -1〜1）
@export var drift_min_speed: float = 8.0     # この速さ(m/s)より遅いと、後輪の滑りが弱まる

@export_group("Handbrake ハンドブレーキ")
@export var handbrake_grip: float = 0.05     # 押し続けて最終的に落ち着くグリップ値
@export var hb_boost_grip: float = 1.5       # 押した瞬間のグリップ倍率（normal_grip × これ）
@export var hb_boost_time: float = 0.2       # 高グリップを保つ時間(s)
@export var hb_fall_time: float = 0.3        # そこから handbrake_grip まで下がる時間(s)
## 押している間、逆ステアでないときは後輪を滑らせ、逆ステアのときはグリップを戻して立て直せるようにする
@export var hb_counter_enabled: bool = true
## 横滑り角がこの角度(度)を超えて逆ステアしたら、グリップを戻し始める
@export var hb_counter_deg: float = 6.0
## そこから何度ぶんかけて、グリップが完全に戻るか(度)。小さいほど急に戻る
@export var hb_counter_ramp_deg: float = 10.0
## 逆ステア時に戻すグリップ（normal_grip × これ）。1.0で通常のグリップ
@export var hb_counter_grip: float = 1.0
## 逆ステアとみなすのに必要なハンドルの切れ量（drift_steer に対する割合 0〜1）
@export var hb_counter_steer_ratio: float = 0.5
## グリップが目標へ近づく速さ(1/s)。ハンドブレーキ中の切り替えの速さ
@export var hb_follow_rate: float = 12.0
## 逆ステアでないとき（ハンドルを切っていない／滑る向きに切っている）、押した瞬間から後輪をよく滑らせる
@export var hb_slide_enabled: bool = true
## 押した瞬間のグリップ（normal_grip × これ）。hb_boost_grip の高グリップは使わず、ここから下げる
@export var hb_slide_start_grip: float = 0.5
## 滑り切ったときのグリップ値。小さいほどよく滑る
@export var hb_slide_grip: float = 0.03
## start から hb_slide_grip まで下がる時間(s)。小さいほど押した瞬間にスッと滑る
@export var hb_slide_fall_time: float = 0.12

@export_group("Skid スキッドマーク")
@export var skid_enabled := true
@export var skid_scene: PackedScene = preload("res://SkidMark.tscn")
@export var skid_slip_threshold := 0.8       # skidinfoがこれ未満で描く(1=グリップ、小さいほど滑り)
@export var skid_brake_threshold := 0.95     # ブレーキ中はこれ未満で描く（急ブレーキ痕用）
@export var skid_min_speed := 4.0            # この速さ(m/s)未満では描かない
@export var skid_debug := false              # trueでskidinfoをprint（しきい値調整用）

@export_group("Smoke 煙")
@export var smoke_enabled := true
@export var smoke_threshold := 0.7           # skidinfoがこれ未満で煙を出す（0.9で軽く滑るだけで出る / 1.1で走行中ずっと）
@export var smoke_min_speed := 6.0           # この速さ(m/s)未満では出さない

@export_group("Crash Detach 脱落")
@export var enable_detach: bool = true
@export var detach_speed: float = 12.0       # 衝突で失った速度(m/s)がこれ以上で脱落（12 ≒ 43km/h）
@export var detach_radius: float = 2.0       # 衝突位置からこの距離(m)以内のタイヤだけが外れる
@export var detach_chance: float = 1.0       # 条件を満たしたとき外れる確率（0〜1）
@export var detach_delay: float = 0.05       # 衝突を感知してから外れるまでの時間(s)
@export var wheel_mass: float = 20.0         # 外れたタイヤの重さ(kg)
@export var wheel_width: float = 0.25        # 外れたタイヤの太さ(m)
@export var kick_speed: float = 0.4          # 衝突の強さに対する、弾き飛ばす速さの割合
@export var kick_up: float = 0.5             # 弾き飛ばす速さのうち、上向きの割合
@export var wheel_lifetime: float = 20.0     # 外れたタイヤが消えるまでの時間(s)

var detached: bool = false                   # true の間、このタイヤは存在しない扱い
var _is_front: bool = false
var _curve: Curve
var _pending: bool = false
var _vel_buf: Array[Vector3] = []            # 直近の車の速度（衝突前の勢いを知るため）
var _hidden: Array[Node3D] = []
var _flying: RigidBody3D = null
var _orig: Dictionary = {}
var _skid: Node = null
var _smoke: GPUParticles3D = null
var _hb_time := -1.0                         # ハンドブレーキを押してからの経過時間（押していない間は -1）


func _ready() -> void:
	_is_front = use_as_steering      # ステアリングするタイヤ = 前輪
	_curve = front_curve if _is_front else rear_curve
	if _curve == null:
		_curve = _default_curve(_is_front)
	_orig = {
		"stiff": suspension_stiffness,
		"max_force": suspension_max_force,
		"trac": use_as_traction,
		"steer": use_as_steering,
	}
	wheel_friction_slip = normal_grip
	var vehicle := get_parent() as VehicleBody3D
	if vehicle and vehicle.has_signal("crashed"):
		vehicle.crashed.connect(_on_car_crashed)

	if smoke_enabled:
		_smoke = SkidSmoke.new()
		add_child(_smoke)

# カーブが未設定のときの標準カーブ（x は -1〜1）
func _default_curve(front: bool) -> Curve:
	var pts: Array = [[-1.0, 1.0], [-0.5, 0.6], [0.0, 0.5], [0.5, 0.6], [1.0, 1.0]] if front \
		else [[-1.0, 1.0], [-0.1, 1.0], [0.0, 0.4], [0.17, 0.45], [0.33, 1.0], [1.0, 1.0]]
	var c := Curve.new()
	c.min_domain = -1.0
	c.max_domain = 1.0
	for p in pts:
		c.add_point(Vector2(p[0], p[1]), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c


func _physics_process(delta: float) -> void:
	var vehicle := get_parent() as VehicleBody3D
	if not vehicle:
		return

	# ハンドブレーキを押してからの経過時間
	if Input.is_action_just_pressed("ui_select"):
		_hb_time = 0.0
	elif Input.is_action_pressed("ui_select"):
		if _hb_time >= 0.0:
			_hb_time += delta
		else:
			_hb_time = 0.0
	else:
		_hb_time = -1.0

	_vel_buf.append(vehicle.linear_velocity)
	if _vel_buf.size() > 8:
		_vel_buf.pop_front()

	_update_skid(vehicle, delta)

	if detached or not is_in_contact():
		return

	# ハンドブレーキ中だけ切り替えの速さを変えられる。それ以外は今までと同じ速さ
	var follow := hb_follow_rate if (_hb_time >= 0.0 and not _is_front) else 12.0
	wheel_friction_slip = lerpf(wheel_friction_slip, _target_grip(vehicle), clampf(follow * delta, 0.0, 1.0))

# 進行方向と車の向きのズレ角（度）。左が＋
func _slip_angle_deg(vehicle: VehicleBody3D) -> float:
	var vb := vehicle.global_transform.basis
	var vf := vb.z.dot(vehicle.linear_velocity)    # 前向きの速さ
	var vx := vb.x.dot(vehicle.linear_velocity)    # 横向きの速さ（＋が左側）
	return rad_to_deg(atan2(vx, vf))

# 目標のグリップを決める
func _target_grip(vehicle: VehicleBody3D) -> float:
	# 前輪：ハンドルの切れ量（符号付き -1〜1）でグリップを決める
	if _is_front:
		var s := clampf(vehicle.steering / maxf(drift_steer, 0.001), -1.0, 1.0)
		return normal_grip * _curve.sample(s)

	# 後輪：ハンドブレーキ。押した瞬間は高グリップ → だんだん handbrake_grip へ下がる
	if _hb_time >= 0.0:
		var boost := normal_grip * hb_boost_grip
		var hb_target := boost
		if _hb_time >= hb_boost_time:
			var t := clampf((_hb_time - hb_boost_time) / maxf(hb_fall_time, 0.001), 0.0, 1.0)
			hb_target = lerpf(boost, handbrake_grip, t)

		# 逆ステアでないときは、高グリップの山をなくして、押した瞬間から滑らせる
		if hb_slide_enabled:
			var ts := clampf(_hb_time / maxf(hb_slide_fall_time, 0.001), 0.0, 1.0)
			hb_target = lerpf(normal_grip * hb_slide_start_grip, hb_slide_grip, ts)

		# 逆ステア（横滑りと反対にハンドルを切っている）なら、グリップを戻して立て直せるようにする
		# 逆ステアでなければ、上の滑るグリップのまま
		if hb_counter_enabled:
			var vb2 := vehicle.global_transform.basis
			var vf2 := vb2.z.dot(vehicle.linear_velocity)
			var spd2 := vehicle.linear_velocity.length()
			if vf2 > 1.0 and spd2 > 2.0 and absf(vehicle.steering) > drift_steer * hb_counter_steer_ratio:
				var beta2 := _slip_angle_deg(vehicle)
				var d2 := -beta2 * signf(vehicle.steering)    # ＋：切った向きに滑っている／－：逆ステア側
				var counter := clampf((-d2 - hb_counter_deg) / maxf(hb_counter_ramp_deg, 0.001), 0.0, 1.0)
				if counter > 0.0:
					hb_target = lerpf(hb_target, normal_grip * hb_counter_grip, counter)
		return hb_target

	var steer_amt := clampf(absf(vehicle.steering) / maxf(drift_steer, 0.001), 0.0, 1.0)

	# 後輪：進行方向と車の向きのズレ角（ドリフト側が＋）でグリップを決める
	var vb := vehicle.global_transform.basis
	var vf := vb.z.dot(vehicle.linear_velocity)    # 前向きの速さ
	var vx := vb.x.dot(vehicle.linear_velocity)    # 横向きの速さ（＋が左側）
	var spd := Vector2(vf, vx).length()
	if vf < 1.0 or spd < 1.0:
		return normal_grip

	var beta := rad_to_deg(atan2(vx, vf))                    # 車の向きに対する進行方向（左が＋）
	var d := -beta * signf(vehicle.steering)                  # ハンドルを切った向きに滑っているとき＋（ドリフト中）
	var drift := _curve.sample(clampf(d / rear_max_angle_deg, -1.0, 1.0))
	var speed_blend := smoothstep(drift_min_speed * 0.5, drift_min_speed * 1.5, spd)
	# ハンドルを切っていないとき／遅いときは、満グリップ
	return normal_grip * lerpf(1.0, drift, steer_amt * speed_blend)


# ---------------- スキッドマーク・煙 ----------------

func _update_skid(vehicle: VehicleBody3D, delta: float) -> void:
	var speed := vehicle.linear_velocity.length()
	var in_contact := not detached and is_in_contact()
	var info := 1.0
	var slipping := false
	var smoking := false

	if in_contact:
		info = get_skidinfo()
		var braking := vehicle.brake > 0.0
		if skid_enabled and speed > skid_min_speed:
			slipping = info < skid_slip_threshold or (braking and info < skid_brake_threshold)
		if smoke_enabled and speed > smoke_min_speed:
			smoking = info < smoke_threshold or (braking and info < 0.85)
		if skid_debug:
			print("[%s] skidinfo=%.2f slipping=%s smoking=%s" % [name, info, slipping, smoking])

	var up := vehicle.global_transform.basis.y
	var strength := clampf((1.0 - info) * 2.0, 0.5, 1.0)

	# ---- 煙：タイヤの真下から。スキッドマークとは独立 ----
	if _smoke != null:
		var ground := global_position - up * wheel_radius
		_smoke.update_smoke(ground, strength, smoking, vehicle.linear_velocity, delta)

	# ---- スキッドマーク ----
	if not slipping:
		_end_skid()
		return

	var from := global_position
	var to := from - up * (wheel_radius + 0.5)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [vehicle.get_rid()]
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_end_skid()
		return

	if _skid == null or not is_instance_valid(_skid):
		_skid = skid_scene.instantiate()
		get_tree().current_scene.add_child(_skid)
	_skid.add_point(hit["position"], hit["normal"], strength)

func _end_skid() -> void:
	if _skid != null:
		if is_instance_valid(_skid):
			_skid.finish()
		_skid = null


# ---------------- 衝突でタイヤが外れる ----------------

# car.gd の crashed(speed, world_pos) シグナルを受け取る
func _on_car_crashed(speed: float, world_pos: Vector3) -> void:
	if not enable_detach or detached or _pending:
		return
	if speed < detach_speed:
		return
	if global_position.distance_to(world_pos) > detach_radius:
		return
	if randf() > detach_chance:
		return
	_pending = true
	await get_tree().create_timer(detach_delay).timeout
	_pending = false
	if not detached and is_inside_tree():
		_detach(speed, world_pos)

func _detach(speed: float, hit_pos: Vector3) -> void:
	var vehicle := get_parent() as VehicleBody3D
	if vehicle == null:
		return
	detached = true

	var xf := global_transform
	var basis_n := xf.basis.orthonormalized()
	var r := maxf(wheel_radius, 0.05)

	# --- 飛んでいくタイヤ本体 ---
	var body := RigidBody3D.new()
	body.mass = wheel_mass
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.35
	body.physics_material_override = pm
	body.collision_layer = 2    # 壁(レイヤー1)とは別。車の板金ノードに拾われない
	body.collision_mask = 1

	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = wheel_width
	cs.shape = cyl
	cs.rotation = Vector3(0.0, 0.0, PI * 0.5)    # 円柱の軸(Y)を、タイヤの横方向(X)に向ける
	body.add_child(cs)

	# 見た目：タイヤの子（メッシュ）をコピーして、元は隠す（煙は除く）
	_hidden.clear()
	for c in get_children():
		if c is Node3D and c != _smoke:
			body.add_child(c.duplicate())
			(c as Node3D).visible = false
			_hidden.append(c as Node3D)

	get_tree().current_scene.add_child(body)
	body.global_transform = Transform3D(basis_n, xf.origin)
	_flying = body

	# --- 衝突前の勢いを引き継ぎ、衝突点から外へ弾き飛ばす ---
	var v_pre: Vector3 = _vel_buf[0] if not _vel_buf.is_empty() else vehicle.linear_velocity
	var out := global_position - hit_pos
	out.y = 0.0
	if out.length() < 0.01:
		var side := signf(vehicle.to_local(global_position).x)
		out = vehicle.global_transform.basis.x * (side if side != 0.0 else 1.0)
	out = out.normalized()
	var kick := clampf(speed * kick_speed, 3.0, 25.0)
	body.linear_velocity = v_pre * 0.7 \
		+ out * kick * randf_range(0.7, 1.2) \
		+ Vector3.UP * kick * kick_up * randf_range(0.8, 1.3)

	# 走っていたときの回転を引き継ぎ（転がりながら飛ぶ）、少しだけ不規則にぶれさせる
	var forward := -basis_n.z
	var spin := v_pre.dot(forward) / r
	body.angular_velocity = -basis_n.x * spin \
		+ Vector3(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))

	# 外れた直後は車に引っかからないようにして、少ししたら当たり判定を戻す
	body.add_collision_exception_with(vehicle)
	get_tree().create_timer(0.6).timeout.connect(func():
		if is_instance_valid(body) and is_instance_valid(vehicle):
			body.remove_collision_exception_with(vehicle))
	get_tree().create_timer(wheel_lifetime).timeout.connect(func():
		if is_instance_valid(body):
			body.queue_free())

	# --- 車側：このタイヤは無いものとして扱う（その角が沈む）---
	use_as_traction = false
	use_as_steering = false
	wheel_friction_slip = 0.0
	suspension_stiffness = 0.0
	suspension_max_force = 0.0

# 修理・リセットで元に戻す（car.gd の repair_vehicle から呼ばれる）
func reattach() -> void:
	if not detached:
		return
	detached = false
	_pending = false
	use_as_traction = _orig["trac"]
	use_as_steering = _orig["steer"]
	suspension_stiffness = _orig["stiff"]
	suspension_max_force = _orig["max_force"]
	wheel_friction_slip = normal_grip
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = true
	_hidden.clear()
	if is_instance_valid(_flying):
		_flying.queue_free()
	_flying = null
