extends Node3D

# 💡 車のシーンを複数登録できる配列（リスト）に変更
@export var npc_car_scenes: Array[PackedScene] = []

@onready var spawn_point: Marker3D = $SpawnPoint
@onready var spawn_timer: Timer = $Timer

func _ready() -> void:
		# 1. 選択された車のファイルをロードして実体化（インスタンス化）する
	var car_scene = load(Global.selected_car_path)
	var player_car = car_scene.instantiate()
	
	# 2. 車の名前を「Player」に固定する（ミニマップや他スクリプトのエラー防止）
	player_car.name = "Player"
	
# 3. ステージに追加する
	add_child(player_car)
	
	# 4. スタート位置に配置する
	if has_node("SpawnPoint"):
		player_car.global_transform = $SpawnPoint.global_transform
		
		# 👇 【追加】無理やり車を真っ直ぐ（水平）に起き上がらせる処理
		# （もし車が変な傾きでスポーンしても、これで強制的に地面に立たせられる）
		var current_pos = player_car.global_position
		player_car.global_transform = Transform3D.IDENTITY # 一回向きをリセット
		player_car.global_position = current_pos           # 位置だけ戻す
