extends Camera3D

@export_group("Target Settings")
## カメラが常に注視するノード（空欄なら車の中心）
@export var look_target_node: Node3D

@export_group("Follow Settings")
@export var distance: float = 5.0
@export var height: float = 1.0
## 注視点の高さオフセット
@export var look_height: float = 0.4
## 向きの追従の滑らかさ（小さいほどドリフト時にカメラが遅れて車体が回り込んで見える）
@export var yaw_smoothness: float = 3.0
## 進行方向への追従度 (0.0: 車体の向きのみ, 1.0: 進行方向のみ)
@export_range(0.0, 1.0) var velocity_follow: float = 0.6
## 車体の向きとカメラの向きの最大差(度)。これ以上は車が画面から背を向けない
@export_range(0.0, 180.0) var max_angle_offset_deg: float = 70.0

@export_group("Speed Settings")
## この速度(m/s)以下では車体の向きだけを見る
@export var min_speed: float = 3.0
## この速度(m/s)で進行方向追従・FOV変化が最大になる
@export var full_speed: float = 50.0
## 速度による距離の増加量（最大時）
@export var speed_distance_gain: float = 1
## 進行方向への先読み（注視点を進行方向に前へずらす）
@export var lookahead: float = 0.12

@export_group("Drift Settings")
## ドリフト判定の基準スリップ角(度)
@export var drift_angle_deg: float = 30.0
## ドリフト時に引く距離
@export var drift_extra_distance: float = 1.5
## ドリフト時のFOV増加(度)
@export var drift_extra_fov: float = 6.0
## ドリフト時のカメラ傾き(度)。逆に傾くなら符号を反転
@export var drift_roll_deg: float = 2.5

@export_group("FOV Settings")
@export var base_fov: float = 70.0
@export var speed_fov_gain: float = 10.0

var target: VehicleBody3D
var yaw: float = 0.0
var cur_distance: float
var look_offset: Vector3 = Vector3.ZERO
var drift_signed: float = 0.0 # -1..1 スムージング済みドリフト量


func _ready() -> void:
	cur_distance = distance
	_find_target()
	if is_instance_valid(target):
		var back := target.global_transform.basis.z
		yaw = atan2(back.x, back.z)


func _find_target() -> void:
	target = get_parent().get_parent() as VehicleBody3D


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		_find_target()
		if not is_instance_valid(target):
			return

	# 1. 注視の中心
	var center_pos: Vector3
	if is_instance_valid(look_target_node):
		center_pos = look_target_node.global_position
	else:
		center_pos = target.global_position

	# 2. 車体の向き(背面方向のヨー角)と速度
	var back := -1 * target.global_transform.basis.z
	var heading_yaw := atan2(back.x, back.z)

	var vel := target.linear_velocity
	var flat_vel := Vector3(vel.x, 0.0, vel.z)
	var speed := flat_vel.length()
	var moving_forward := flat_vel.dot(-back) > 0.0

	# 進行方向の背面ヨー角（後退中・低速時は車体の向きを使う）
	var vel_yaw := heading_yaw
	if speed > min_speed and moving_forward:
		vel_yaw = atan2(-flat_vel.x, -flat_vel.z)

	# 3. 速度が上がるほど進行方向寄りにする
	var speed_t := smoothstep(min_speed, full_speed, speed)
	var slip := angle_difference(heading_yaw, vel_yaw) # 符号付きスリップ角
	var target_yaw := heading_yaw + slip * velocity_follow * speed_t

	# 4. フレームレート非依存の角度補間（ベクトルlerpの180度付近の破綻を回避）
	yaw = lerp_angle(yaw, target_yaw, 1.0 - exp(-yaw_smoothness * delta))

	# 5. 車体との角度差を制限（車が完全に横や後ろを向いて見えなくなるのを防ぐ）
	var max_off := deg_to_rad(max_angle_offset_deg)
	var off := clampf(angle_difference(heading_yaw, yaw), -max_off, max_off)
	yaw = heading_yaw + off

	# 6. ドリフト量
	var drift_target := 0.0
	if speed > min_speed and moving_forward:
		drift_target = clampf(slip / deg_to_rad(drift_angle_deg), -1.0, 1.0)
	drift_signed = lerpf(drift_signed, drift_target, 1.0 - exp(-5.0 * delta))
	var drift_amount := absf(drift_signed)

	# 7. 距離：速度とドリフトで引く
	var desired_dist := distance + speed_distance_gain * speed_t + drift_extra_distance * drift_amount
	cur_distance = lerpf(cur_distance, desired_dist, 1.0 - exp(-3.0 * delta))

	# 8. 位置
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	global_position = center_pos + dir * cur_distance + Vector3(0.0, height, 0.0)

	# 9. 注視点：進行方向へ先読みして、ドリフト中は車が画面の端に寄って見える
	var desired_look := flat_vel * lookahead
	look_offset = look_offset.lerp(desired_look, 1.0 - exp(-4.0 * delta))
	look_at(center_pos + look_offset + Vector3(0.0, look_height, 0.0), Vector3.UP)

	# 10. ドリフト時の微妙なロール
	rotate_object_local(Vector3.FORWARD, deg_to_rad(drift_roll_deg) * drift_signed)

	# 11. FOV：速度とドリフトで広げて速度感を出す
	var target_fov := base_fov + speed_fov_gain * speed_t + drift_extra_fov * drift_amount
	fov = lerpf(fov, target_fov, 1.0 - exp(-4.0 * delta))
