extends Control

@onready var menu_button: Button = %MenuButton

func _ready() -> void:
	menu_button.pressed.connect(_on_menu_pressed)
	menu_button.grab_focus()

func _on_menu_pressed() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	get_tree().change_scene_to_file(path)