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
	if is_on_floor():
		coyote = CoyoteTime
	else:
		coyote -= delta
	if Input.is_action_just_pressed("jump"):
		jump_buff = JumpBuffTime
	else:
		jump_buff -= delta
	var accel := RunAccel if is_on_floor() else RunAccel * AirAccelMult
	if input_x != 0:
		velocity.x = move_toward(velocity.x, input_x * RunSpd, accel * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, RunDecel * delta)
	var g := Grav
	if Input.is_action_pressed("jump") and absf(velocity.y) < 40.0:
		g *= 0.5
	velocity.y = minf(velocity.y + g * delta, FallSpd)
	if jump_buff > 0 and coyote > 0:
		velocity.y = JumpSpd
		jump_buff = 0
		coyote = 0
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= 0.5

	move_and_slide()


	
	
