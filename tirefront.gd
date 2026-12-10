extends Node3D

@export var rest_length: float = 0.5         # サスペンションの自然長（地面から浮かせたい高さ）
@export var spring_stiffness: float = 15000.0 # バネの強さ
@export var spring_damper: float = 1200.0     # ダンパーの強さ

@onready var car_body: RigidBody3D = get_parent() as RigidBody3D
@onready var ray_cast: RayCast3D = $RayCast3D
@onready var tire_mesh: MeshInstance3D = $MeshInstance3D

var previous_length: float = 0.0

func _ready() -> void:
	if ray_cast:
		ray_cast.target_position = Vector3(0, 0, -rest_length - 0.2) # 下向きに少し長めにレイを飛ばす
		ray_cast.enabled = true

func _physics_process(delta: float) -> void:
	if not car_body or not ray_cast:
		return

	# レイが地面に当たっているかチェック
	if ray_cast.is_colliding():
		var hit_point = ray_cast.get_collision_point()
		var current_length = global_position.distance_to(hit_point)
		
		# バネの縮み具合（変位）
		var displacement = rest_length - current_length
		
		# ダンパー（伸縮の速度）
		var spring_velocity = (current_length - previous_length) / delta
		previous_length = current_length
		
		# フックの法則 ＋ ダンパー減衰
		var force = (displacement * spring_stiffness) - (spring_velocity * spring_damper)
		
		# 下向きのレイの方向を基準に、車体を押し上げる力を加える
		var force_dir = ray_cast.global_transform.basis.z # もし上向きなら -z などに調整
		car_body.apply_force(force_dir * force, global_position)
		
		# 見た目のタイヤを、地面とのヒット位置（またはサスペンションの伸び縮みに合わせて）に移動させる
		if tire_mesh:
			# 例として、タイヤの見た目を現在のサスペンションの長さに合わせて配置
			tire_mesh.global_position = hit_point
	else:
		# 地面から離れているときはタイヤを一番下まで下げる
		previous_length = rest_length
		if tire_mesh:
			tire_mesh.global_position = global_position - (global_transform.basis.z * rest_length)
