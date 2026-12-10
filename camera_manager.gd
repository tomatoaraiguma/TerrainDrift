extends Node3D

var cameras: Array[Camera3D] = []
var current_index: int = 0

func _ready() -> void:
	# 子ノードから Camera3D をすべて自動で取得する
	for child in get_children():
		if child is Camera3D:
			cameras.append(child)
	
	if cameras.is_empty():
		printerr("カメラが見つかりません！Node3Dの子にCamera3Dを配置してください。")
		return
	
	# 初期化：最初のカメラを有効にし、他のカメラを無効にする
	for i in range(cameras.size()):
		if i == 0:
			cameras[i].make_current()
		else:
			# 必要であれば非アクティブ時の処理
			pass

func _unhandled_input(event: InputEvent) -> void:
	# Cキー（アクション名 "switch_camera"）が押されたら切り替え
	if event.is_action_pressed("switch_camera"):
		switch_next_camera()

func switch_next_camera() -> void:
	if cameras.is_empty():
		return
	
	# 次のインデックスへ（最後の次なら0に戻る）
	current_index = (current_index + 1) % cameras.size()
	
	# カメラを有効化
	cameras[current_index].make_current()
	print("カメラを切り替えました: ", cameras[current_index].name)
