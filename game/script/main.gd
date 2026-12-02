extends Control

## 主菜单：开始 / 退出


func _ready() -> void:
	$Center/Panel/Start.pressed.connect(_on_start_pressed)
	$Center/Panel/Quit.pressed.connect(_on_quit_pressed)
	$Center/Panel/Start.grab_focus()


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/game.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
