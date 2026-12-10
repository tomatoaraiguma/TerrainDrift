# SelectMenu.gd
extends Control

func _on_car_4_pressed() -> void:
	Global.selected_car_path = "res://player.scn"
	start_game()


func start_game() -> void:
	# 💡 本編のステージシーン（world.tscn）へ画面遷移する
	get_tree().change_scene_to_file("res://world.scn")


func _on_nomal_car_pressed() -> void:
	Global.selected_car_path = "res://nomalplayer.scn"
	start_game()


func _on_drift_car_pressed() -> void:
	Global.selected_car_path = "res://player.scn"
	start_game()
