extends Camera3D

@export var target_node_path: NodePath # 注視するNode3Dのパス
@export var distance: float = 6.0      # ターゲットからの固定距離
@export var mouse_sensitivity: float = 0.003

var yaw: float = 0.0   # 左右の回転角（ラジアン）
var pitch: float = 0.0 # 上下の回転角（ラジアン）
var target: Node3D

func _ready() -> void:
	# VehicleBody3D階層の回転・移動の影響を受けないように独立させる
	top_level = true
	
	if not target_node_path.is_empty():
		target = get_node(target_node_path) as Node3D
	
	# マウスカーソルをキャプチャして視点操作したい場合はコメントアウトを解除
	# Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		yaw -= event.relative.x * mouse_sensitivity
		pitch += event.relative.y * mouse_sensitivity
		
		# 上下の角度制限（ラジアン：約-15度〜70度）
		pitch = clamp(pitch, -0.26, 1.22)

func _process(_delta: float) -> void:
	if not target:
		return
	
	# 球面座標系を使ってターゲットからのオフセット位置を計算
	var offset = Vector3(
		cos(pitch) * sin(yaw),
		sin(pitch),
		cos(pitch) * cos(yaw)
	) * distance
	
	# カメラのグローバル座標を更新し、ターゲットの方向を常に見つめる
	global_position = target.global_position + offset
	look_at(target.global_position, Vector3.UP)
