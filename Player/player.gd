class_name Player
extends CharacterBody2D

const RunSpd := 120.0
const RunAccel := 1400.0
const RunDecel := 1100.0
const RunReduce := 500.0
const AirAccelMult := 0.65
const Grav := 1200.0
const FallSpd := 200.0
const FastFallSpd := 280.0
const JumpSpd := -120.0
const JumpHoldTime := 0.2
const WallJumpSpd := 150.0
const ApexGravMult := 0.65
const CoyoteTime := 0.1
const JumpBuffTime := 0.1
const DashSpd := 300.0
const DashTime := 0.15
const DashFreeze := 0.05
const DashEndSpd := 200.0
const SuperSpd := 320.0
const HyperSpd := 400.0
const HyperJumpSpd := -100.0

var able_dash := true
var is_dash := false
var dash_freeze := 0.0
var dash_timer := 0.0
var dash_aim := Vector2.RIGHT
var dash_dir := Vector2.ZERO
var coyote := 0.0
var jump_buff := 0.0
var jump_hold := 0.0
var facing := 1
var dead := false
var spawn_position := Vector2.ZERO

func _ready() -> void:
	spawn_position = global_position

func _physics_process(delta: float) -> void:
	if dead:
		return

	var input_x := Input.get_axis("left", "right")
	if input_x != 0:
		facing = int(sign(input_x))

	# timers (run during a dash too, so hyper/super can read the buffer)
	if is_on_floor():
		coyote = CoyoteTime
		if not is_dash:
			able_dash = true
	else:
		coyote -= delta

	if Input.is_action_just_pressed("jump"):
		jump_buff = JumpBuffTime
	else:
		jump_buff -= delta

	# dash state
	if is_dash:
		# freeze: stand still and keep reading the direction
		if dash_freeze > 0:
			dash_freeze -= delta
			velocity = Vector2.ZERO
			var aim := Input.get_vector("left", "right", "up", "down")
			if aim != Vector2.ZERO:
				dash_aim = aim
			if dash_freeze > 0:
				return
			# freeze over: lock the direction and go
			dash_dir = dash_aim.normalized()
			dash_timer = DashTime
			if dash_dir.x != 0:
				facing = int(sign(dash_dir.x))

		dash_timer -= delta

		# jumping off the ground mid-dash
		if jump_buff > 0 and is_on_floor():
			var dir_x := int(sign(dash_dir.x)) if dash_dir.x != 0 else facing
			facing = dir_x
			if dash_dir.y > 0 and dash_dir.x != 0:
				velocity = Vector2(HyperSpd * dir_x, HyperJumpSpd)  # hyper
			else:
				velocity = Vector2(SuperSpd * dir_x, JumpSpd)       # super
				jump_hold = JumpHoldTime
			is_dash = false
			jump_buff = 0
			coyote = 0
			able_dash = true
			move_and_slide()
			return

		velocity = dash_dir * DashSpd
		if dash_timer <= 0:
			is_dash = false
			velocity = dash_dir * DashEndSpd
			if dash_dir.y < 0:
				velocity *= 0.75
		move_and_slide()
		return

	# start a dash
	if Input.is_action_just_pressed("dash") and able_dash:
		var aim := Input.get_vector("left", "right", "up", "down")
		dash_aim = aim if aim != Vector2.ZERO else Vector2(facing, 0)
		is_dash = true
		dash_freeze = DashFreeze
		jump_hold = 0.0
		able_dash = false
		velocity = Vector2.ZERO
		return

	# horizontal movement
	var mult := 1.0 if is_on_floor() else AirAccelMult
	if absf(velocity.x) > RunSpd and signf(velocity.x) == signf(input_x):
		velocity.x = move_toward(velocity.x, input_x * RunSpd, RunReduce * mult * delta)
	elif input_x != 0:
		velocity.x = move_toward(velocity.x, input_x * RunSpd, RunAccel * mult * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, RunDecel * delta)

	# gravity (less gravity near the top of a held jump) with fast fall
	var g := Grav
	if Input.is_action_pressed("jump") and absf(velocity.y) < 40.0:
		g *= ApexGravMult
	var max_fall := FastFallSpd if Input.is_action_pressed("down") else FallSpd
	velocity.y = minf(velocity.y + g * delta, max_fall)

	# wall slide
	if is_on_wall_only() and input_x != 0 and sign(input_x) == -sign(get_wall_normal().x) and velocity.y > 0:
		velocity.y = minf(velocity.y, 30.0)

	# wall jump
	if is_on_wall_only() and jump_buff > 0:
		velocity = Vector2(get_wall_normal().x * WallJumpSpd, JumpSpd)
		jump_hold = JumpHoldTime
		jump_buff = 0

	# normal jump
	elif jump_buff > 0 and coyote > 0:
		velocity.y = JumpSpd
		jump_hold = JumpHoldTime
		jump_buff = 0
		coyote = 0

	# hold jump to keep rising at full speed for a moment
	if jump_hold > 0:
		if Input.is_action_pressed("jump"):
			velocity.y = JumpSpd
		else:
			jump_hold = 0
		jump_hold -= delta

	move_and_slide()

func die() -> void:
	if dead:
		return
	dead = true
	visible = false
	velocity = Vector2.ZERO
	await get_tree().create_timer(0.4).timeout
	global_position = spawn_position
	able_dash = true
	is_dash = false
	dash_freeze = 0.0
	jump_hold = 0.0
	visible = true
	dead = false