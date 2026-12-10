extends Camera3D

@export var camera_height: float = 50.0
var player_node: Node3D

func _ready() -> void:
	# ❌ ここでは探さない（まだ車が生まれていない可能性があるため消去）
	pass

func _physics_process(_delta: float) -> void:
	# 💡 もしプレイヤーをまだ見つけていなければ、毎回探しにいく
	if not player_node or not is_instance_valid(player_node):
		player_node = get_tree().current_scene.find_child("Player", true, false) as Node3D
	
	# 💡 それでもまだ車が生まれていなければ、次のフレームまで何もしない
	if not player_node:
		return
		
	# 💡 位置の追従（高さだけ固定）
	global_position = Vector3(
		player_node.global_position.x,
		player_node.global_position.y + camera_height,
		player_node.global_position.z
	)
	
	# 💡 プレイヤーの回転をそのまま代入
	global_rotation.y = player_node.global_rotation.y
