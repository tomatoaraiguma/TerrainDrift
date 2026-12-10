extends TextureButton

func _ready() -> void:
	# マウスが出入りしたときのイベント（シグナル）を接続
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func _on_mouse_entered() -> void:
	# ボタンのRGB値を1.5倍にして「光る」表現にする
	self_modulate = Color(3, 3, 3)

func _on_mouse_exited() -> void:
	# マウスが離れたら元の明るさ（1.0）に戻す
	self_modulate = Color(1, 1, 1)
