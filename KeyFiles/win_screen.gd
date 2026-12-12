extends Control

@onready var time_label: Label = %TimeLabel
@onready var menu_button: Button = %MenuButton

func _ready() -> void:
	var t: float = Engine.get_meta("run_time", 0.0)
	time_label.text = "Time: " + _format(t)
	menu_button.pressed.connect(_on_menu_pressed)
	menu_button.grab_focus()

func _format(t: float) -> String:
	var minutes := int(t / 60.0)
	var seconds := fmod(t, 60.0)
	return "%d:%05.2f" % [minutes, seconds]

func _on_menu_pressed() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	get_tree().change_scene_to_file(path)