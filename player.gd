class_name Player
extends CharacterBody2D

const RunSpd := 90.0
const RunAccel := 1000.0
const RunDecel := 800.0
const AirAccelMult := 0.65
const Grav := 900.0
const FallSpd := 160.0
const JumpSpd := -105.0
const CoyoteTime := 0.3
const JumpBuffTime := 0.2

var coyote := 0.0
var jump_buff := 0.0
var facing = 1
var dead := false
var spawn_position := Vector2.ZERO

func _ready() -> void:
	spawn_position = global_position

func _physics_process(delta):
	if dead:
		return
	var input_x = Input.get_axis("left", "right")
	if input_x != 0:
		facing = int(sign(input_x))


	
	
