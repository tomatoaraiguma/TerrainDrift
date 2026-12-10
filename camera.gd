extends Camera3D

@export_group("Target Settings")
## カメラが常に注視するノード（空欄なら車の中心）
@export var look_target_node: Node3D

@export_group("Follow Settings")
@export var distance: float = 8.0
@export var height: float = 2.0
## 追従の滑らかさ（高いほど早く追従する）
@export var smoothness: float = 5.0
## 中間地点の比率 (0.0: 現在位置を維持, 0.5: 完全な中間, 1.0: 車両に完全追従)
@export_range(0.0, 1.0) var blend_factor: float = 0.5

var target: VehicleBody3D
var current_dir: Vector2 = Vector2.ZERO

func _ready() -> void:
	target = get_parent().get_parent() as VehicleBody3D

	if is_instance_valid(target):
		var back_dir = target.global_transform.basis.z
		current_dir = Vector2(back_dir.x, back_dir.z).normalized()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		target = get_parent().get_parent() as VehicleBody3D
		if not is_instance_valid(target):
			return

	# 1. 注視点の決定
	var center_pos: Vector3
	if is_instance_valid(look_target_node):
		center_pos = look_target_node.global_position
	else:
		center_pos = target.global_position

	# 2. 車両側の理想的な背面方向を計算
	var vehicle_ideal_dir: Vector2
	var velocity = target.linear_velocity
	var vel_2d = Vector2(velocity.x, velocity.z)

	if vel_2d.length_squared() > 0.5:
		vehicle_ideal_dir = -vel_2d.normalized()
	else:
		var back_dir = target.global_transform.basis.z
		vehicle_ideal_dir = Vector2(back_dir.x, back_dir.z).normalized()

	# 3. 「現在の方向」と「車両の理想方向」の中間方向を算出
	# Slerp（球面線形補間）に近い挙動をVector2のlerpとnormalizedで実現します
	var blended_dir = current_dir.lerp(vehicle_ideal_dir, blend_factor).normalized()

	# 4. 算出した中間方向に向けて、時間軸で滑らかに補間
	current_dir = current_dir.lerp(blended_dir, smoothness * delta).normalized()

	# 5. 位置の確定
	var offset = Vector3(current_dir.x, 0, current_dir.y) * distance
	global_position = center_pos + offset + Vector3(0, height, 0)

	# 6. 注視
	look_at(center_pos, Vector3.UP)
