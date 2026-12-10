extends Camera3D

@export_group("Target Settings")
## カメラが注視するノード（空欄なら車の中心）
@export var look_target_node: Node3D

@export_group("Spectator Trigger Settings")
## 車がこの距離以上離れたら、新しい位置にワープする
@export var max_distance: float = 50.0
## 車の方へ近づく一定速度 (m/s) - 人の歩行速度なら 1.0 ~ 2.0 程度
@export var follow_speed: float = 10

@export_group("Placement Fine Settings (車からの相対配置)")
@export var forward_min: float = 10.0      
@export var forward_max: float = 20.0     
@export var side_distance: float = 10.0    
@export var height: float = 5           
@export var allow_left: bool = true       
@export var allow_right: bool = true      

@export_group("Zoom Settings (拡大・縮小)")
@export var min_fov: float = 25.0         
@export var max_fov: float = 75.0         
@export var zoom_start_distance: float = 10.0 
@export var zoom_max_distance: float = 40.0   
@export var zoom_lerp_speed: float = 5.0   

var target: VehicleBody3D
var current_target_fov: float
var occlusion_timer: float = 0.0 
## 現在の配置で維持すべき車からの相対オフセット
var current_offset: Vector3

func _ready() -> void:
	target = get_parent().get_parent() as VehicleBody3D
	current_target_fov = max_fov
	fov = max_fov
	reset_camera_position()

func _process(delta: float) -> void:
	if not current:
		return

	if not is_instance_valid(target):
		target = get_parent().get_parent() as VehicleBody3D
		if not is_instance_valid(target):
			return

	var center_pos: Vector3
	if is_instance_valid(look_target_node):
		center_pos = look_target_node.global_position
	else:
		center_pos = target.global_position

	var dist = global_position.distance_to(center_pos)

	if occlusion_timer > 0.0:
		occlusion_timer -= delta

	var needs_reset = false

	# 1. 距離によるリセット判定
	if dist > max_distance:
		needs_reset = true
	
	# 2. カメラ自身の衝突（埋まり）判定
	if not needs_reset:
		if is_camera_colliding():
			needs_reset = true
			occlusion_timer = 1.0

	# 3. 遮蔽物によるリセット判定
	if not needs_reset and occlusion_timer <= 0.0:
		var space_state = get_world_3d().direct_space_state
		var query = PhysicsRayQueryParameters3D.create(global_position, center_pos)
		var result = space_state.intersect_ray(query)
		
		if result:
			var collider = result.collider
			if collider != target and not target.is_ancestor_of(collider) and collider != look_target_node:
				needs_reset = true
				occlusion_timer = 1.0 

	if needs_reset:
		reset_camera_position()
		dist = global_position.distance_to(center_pos)
	else:
		# --- 修正: 一定速度で近づく処理 ---
		# 現在の理想的なグローバル位置を計算
		var ideal_global_pos = center_pos + current_offset
		# move_towardを使用することで、目的地まで「一定の速度」で直線的に移動する
		global_position = global_position.move_toward(ideal_global_pos, follow_speed * delta)
		# --------------------------------

	if dist <= zoom_start_distance:
		current_target_fov = max_fov
	else:
		var t = inverse_lerp(zoom_start_distance, zoom_max_distance, dist)
		t = clamp(t, 0.0, 1.0)
		current_target_fov = lerp(max_fov, min_fov, t)

	fov = lerp(fov, current_target_fov, zoom_lerp_speed * delta)
	look_at(center_pos, Vector3.UP)

func is_camera_colliding() -> bool:
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsShapeQueryParameters3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 0.5 # 必要に応じて export 変数にしてください
	query.shape = sphere
	query.transform = Transform3D(Basis(), global_position)
	var results = space_state.intersect_shape(query)
	for result in results:
		var collider = result.collider
		if collider != target and not target.is_ancestor_of(collider) and collider != look_target_node:
			return true
	return false

func reset_camera_position() -> void:
	if not is_instance_valid(target):
		return

	var center_pos: Vector3
	if is_instance_valid(look_target_node):
		center_pos = look_target_node.global_position
	else:
		center_pos = target.global_position

	var velocity = target.linear_velocity
	var forward = velocity.normalized() if velocity.length_squared() > 1.0 else -target.global_transform.basis.z.normalized()
	var right = forward.cross(Vector3.UP).normalized()

	var rand_forward = randf_range(forward_min, forward_max)

	var side_sign = 1.0
	if allow_left and allow_right:
		side_sign = 1.0 if randf() > 0.5 else -1.0
	elif allow_left:
		side_sign = -1.0
	elif allow_right:
		side_sign = 1.0

	current_offset = (forward * rand_forward) + (right * side_distance * side_sign)
	current_offset.y = height

	global_position = center_pos + current_offset
	look_at(center_pos, Vector3.UP)
