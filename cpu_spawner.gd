extends Node3D

@export var car_scene: PackedScene 
@export var path_node: Path3D      

@onready var raycast: RayCast3D = $RayCast3D
@onready var spawn_point: Marker3D = $SpawnPoint

var has_spawned: bool = false 

func _physics_process(_delta: float) -> void:
	if has_spawned:
		return

	# デバッグ: RayCastが何かに当たっているか常に監視（うるさい場合はコメントアウトしてください）
	if raycast.is_colliding():
		var collider = raycast.get_collider()
		print("RayCast hit: ", collider.name) # 何に当たったか表示

		if collider.is_in_group("player"):
			print("Player detected! Spawning car...") # プレイヤー認識した瞬間
			spawn_cpu_car()
			has_spawned = true 

func spawn_cpu_car() -> void:
	print("Attempting to spawn...")
	if not car_scene:
		print("ERROR: car_scene is empty!")
		return

	var car = car_scene.instantiate() # 'as VehicleBody3D' を一旦消す
	if not car:
		print("ERROR: instantiate failed!")
		return

	get_tree().current_scene.add_child(car)
	
	if car is Node3D:
		car.global_transform = spawn_point.global_transform
	
	# 型をチェックしてパスを渡す
	if car is VehicleBody3D:
		car.path_node = path_node
		print("Spawned as VehicleBody3D")
	else:
		print("Spawned, but it's NOT a VehicleBody3D. It is: ", car.get_class())

	print("Car should now be at: ", car.global_position)
