extends VehicleBody3D

@export var max_engine_force: float = 10000.0  
@export var max_steering_angle: float = 0.5
@export var speed_multiplier: float = 1.1
@export var max_life_time: float = 600.0

var is_crashed: bool = false
var path_node: Path3D 

var look_ahead_distance: float = 3.0 
var calculation_timer: float = 0.0
var calculation_interval: float = 0.1 
var saved_target_global_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	print("--- CPU Car Initialized ---")
	print("ID: ", get_instance_id(), " / PathNode assigned: ", path_node != null)
	
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(max_life_time).timeout.connect(
		func(): 
			if is_instance_valid(self): 
				print("CPU Car: Lifespan ended. Deleting...")
				queue_free()
	)

func _physics_process(delta: float) -> void:
	if not path_node:
		# ここがずっと出続ける場合は、スポナーからパスが渡されていない
		# print("CPU Car Error: No path_node assigned!") 
		return
		
	if is_crashed:
		return

	# --- 1. パス計算 ---
	calculation_timer += delta
	if calculation_timer >= calculation_interval or saved_target_global_pos == Vector3.ZERO:
		calculation_timer = 0.0 
		var path_curve = path_node.curve
		var path_global_transform = path_node.global_transform
		var my_local_to_path = path_global_transform.affine_inverse() * global_position
		var my_offset = path_curve.get_closest_offset(my_local_to_path)
		
		if my_offset >= path_curve.get_baked_length() - 1.0:
			print("CPU Car: Reached the end of the path. Deleting...")
			queue_free()
			return

		var target_offset = my_offset + look_ahead_distance
		var target_local_pos = path_curve.sample_baked(target_offset)
		saved_target_global_pos = path_node.to_global(target_local_pos)
		# print("CPU Car: Target updated to ", saved_target_global_pos) # 頻繁に出るので必要ならONに

	# --- 2. 速度決定 ---
	var target_speed = 20.0 
	var player = get_tree().get_first_node_in_group("player")
	
	if player is VehicleBody3D:
		var player_speed = player.linear_velocity.length() * 3.6
		target_speed = max(player_speed * speed_multiplier, 20.0)
	
	# --- 3. ハンドル操作 ---
	var local_target = to_local(saved_target_global_pos)
	var angle_to_target = atan2(-local_target.x, -local_target.z)
	steering = clamp(angle_to_target, -max_steering_angle, max_steering_angle)
	
	# --- 4. 速度コントロール ---
	var current_speed = linear_velocity.length() * 3.6
	
	if current_speed < target_speed:
		engine_force = max_engine_force
		brake = 0.0
	else:
		engine_force = 0.0
		brake = 0.5 if current_speed > target_speed + 2.0 else 0.0

	# 【重要デバッグ】1秒に1回、現在の状態を出力
	if Engine.get_physics_frames() % 60 == 0:
		print("CPU Car Status: Speed=%.1f / Target=%.1f / Steering=%.2f / Force=%.1f" % [current_speed, target_speed, steering, engine_force])

func _on_body_entered(body: Node) -> void:
	if "floor" in body.name.to_lower() or "ground" in body.name.to_lower():
		return

	print("CPU Car: CRASHED with ", body.name)
	is_crashed = true
	engine_force = 0.0
	brake = 1.0
	
	get_tree().create_timer(5.0).timeout.connect(
		func():
			if is_instance_valid(self):
				queue_free()
	)
