extends Control

const GAME_SCENE := "res://KeyFiles/level.tscn"

@onready var start_button: Button = $CenterContainer/VBoxContainer/StartButton
@onready var quit_button: Button = $CenterContainer/VBoxContainer/QuitButton

func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	quit_button.pressed.connect(get_tree().quit)
	start_button.grab_focus()

func _on_start_pressed() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
