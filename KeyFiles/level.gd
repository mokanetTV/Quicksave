extends Node2D

const TIME_LIMIT := 60.0
const MIN_ROOMS := 6
const MAX_ROOMS := 10
const MAX_ATTEMPTS := 50
const START_ON_INPUT := true
const KILL_MARGIN_SIDE := 16.0
const KILL_MARGIN_BOTTOM := 32.0
const WIN_POINT := 0.5
const WIN_SCENE := "res://KeyFiles/win_screen.tscn"
const LOSE_SCENE := "res://KeyFiles/lose_screen.tscn"

@export var start_rooms: Array[PackedScene] = []
@export var finish_rooms: Array[PackedScene] = []
@export var room_pool: Array[PackedScene] = []

@onready var player: Player = $Player
@onready var camera: Camera2D = $Camera2D
@onready var rooms_node: Node2D = $Rooms
@onready var time_label: Label = $HUD/TimeLabel
@onready var message_label: Label = $HUD/MessageLabel
@onready var room_label: Label = get_node_or_null("HUD/RoomLabel")

var time_left := TIME_LIMIT
var run_time := 0.0
var started := false
var finished := false
var current_room: Room
var kill_box := Rect2()

func _ready() -> void:
	message_label.text = ""
	time_label.text = "%.2f" % time_left
	if not _build_level():
		message_label.text = "Generation failed.\nCheck the Output panel.\nPress R"
		player.set_physics_process(false)
		finished = true
		return
	_update_room()

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		_go_to_menu()
		return
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if finished:
		return

	if not started:
		if not START_ON_INPUT or _any_input():
			started = true

	if started:
		run_time += delta
		time_left = maxf(time_left - delta, 0.0)
		time_label.text = "%.2f" % time_left
		time_label.modulate = Color.RED if time_left < 10.0 else Color.WHITE
		if time_left <= 0.0:
			end_game(false)
			return

	_update_room()
	_check_final_room()
	if finished:
		return
	_check_kill_box()

func _go_to_menu() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if path == "" or not ResourceLoader.exists(path):
		push_error("Level: set the main menu as Main Scene in Project Settings.")
		message_label.text = "No main menu found.\nSet Main Scene in Project Settings."
		return
	get_tree().change_scene_to_file(path)

func _any_input() -> bool:
	return Input.get_vector("left", "right", "up", "down") != Vector2.ZERO \
		or Input.is_action_just_pressed("jump") \
		or Input.is_action_just_pressed("dash")

func _update_room() -> void:
	var p := player.global_position + Vector2(0, -5)
	for room in rooms_node.get_children():
		if room.get_rect().has_point(p):
			if room != current_room:
				current_room = room
				camera.global_position = room.get_rect().get_center()
				player.spawn_position = room.spawn.global_position
				if room_label != null:
					room_label.text = "Room %d/%d" % [room.get_index() + 1, rooms_node.get_child_count()]
			return

func _check_final_room() -> void:
	if finished or player.dead or not started:
		return
	var count := rooms_node.get_child_count()
	if count < 2 or current_room == null:
		return
	if current_room.get_index() != count - 1:
		return
	var trigger_x := current_room.global_position.x + Room.SIZE.x * WIN_POINT
	if player.global_position.x >= trigger_x:
		end_game(true)

func _check_kill_box() -> void:
	if player.dead:
		return
	if not kill_box.has_point(player.global_position):
		player.die()

func _make_kill_box(room_count: int) -> void:
	var level_rect := Rect2(Vector2.ZERO, Vector2(room_count * Room.SIZE.x, Room.SIZE.y))
	kill_box = level_rect.grow_individual(
		KILL_MARGIN_SIDE, KILL_MARGIN_SIDE, KILL_MARGIN_SIDE, KILL_MARGIN_BOTTOM)

func end_game(won: bool) -> void:
	if finished:
		return
	if won and not started:
		return
	finished = true
	player.set_physics_process(false)
	var target := WIN_SCENE if won else LOSE_SCENE
	if won:
		Engine.set_meta("run_time", run_time)
	if not ResourceLoader.exists(target):
		push_error("Level: scene not found: " + target)
		message_label.text = "Missing scene:\n" + target + "\nPress R"
		return
	get_tree().change_scene_to_file(target)

func _catalog(scenes: Array) -> Array:
	var out := []
	for s in scenes:
		if s == null:
			push_warning("Level: an empty slot was found in a room array, skipping it.")
			continue
		var r: Room = s.instantiate()
		out.append({"scene": s, "entry": r.entry_height, "exit": r.exit_height, "name": r.name})
		r.free()
	return out

func _height_has_next(h: int, middles: Array, finishes: Array) -> bool:
	for f in finishes:
		if f.entry == h:
			return true
	for m in middles:
		if m.entry == h:
			return true
	return false

func _warn_dead_ends(starts: Array, middles: Array, finishes: Array) -> void:
	for s in starts:
		if not _height_has_next(s.exit, middles, finishes):
			push_warning("Level: start room '%s' exits at height %d but nothing enters at that height, so it can never be used." % [s.name, s.exit])
	for m in middles:
		if not _height_has_next(m.exit, middles, finishes):
			push_warning("Level: room '%s' exits at height %d but nothing enters at that height, so it can never be used." % [m.name, m.exit])

func _build_level() -> bool:
	if start_rooms.is_empty() or finish_rooms.is_empty() or room_pool.is_empty():
		push_error("Level: assign Start Rooms, Finish Rooms and Room Pool in the Inspector.")
		return false

	var starts := _catalog(start_rooms)
	var middles := _catalog(room_pool)
	var finishes := _catalog(finish_rooms)
	if starts.is_empty() or middles.is_empty() or finishes.is_empty():
		push_error("Level: one of the room arrays only has empty slots.")
		return false
	_warn_dead_ends(starts, middles, finishes)

	for attempt in MAX_ATTEMPTS:
		var plan := _try_generate(starts, middles, finishes)
		if plan.is_empty():
			continue
		for i in plan.size():
			var room: Room = plan[i].instantiate()
			room.position = Vector2(i * Room.SIZE.x, 0)
			rooms_node.add_child(room)
		_make_kill_box(plan.size())
		var first: Room = rooms_node.get_child(0)
		player.global_position = first.spawn.global_position
		player.spawn_position = first.spawn.global_position
		camera.global_position = first.get_rect().get_center()
		print("Level built in %d attempt(s), %d rooms." % [attempt + 1, plan.size()])
		return true

	push_error("Level: no valid layout after %d attempts. Add more room variety." % MAX_ATTEMPTS)
	return false

func _try_generate(starts: Array, middles: Array, finishes: Array) -> Array:
	var start_info: Dictionary = starts.pick_random()
	var plan: Array = [start_info.scene]
	var height: int = start_info.exit
	var last_scene: PackedScene = start_info.scene
	var total := randi_range(MIN_ROOMS, MAX_ROOMS)

	while plan.size() < total - 1:
		var options := []
		var fresh := []
		for m in middles:
			if m.entry != height:
				continue
			if not _height_has_next(m.exit, middles, finishes):
				continue
			options.append(m)
			if m.scene != last_scene:
				fresh.append(m)

		if options.is_empty():
			break
		var pool := fresh if not fresh.is_empty() else options
		var pick: Dictionary = pool.pick_random()

		plan.append(pick.scene)
		height = pick.exit
		last_scene = pick.scene

	var ends := []
	for f in finishes:
		if f.entry == height:
			ends.append(f)
	if ends.is_empty():
		return []
	plan.append(ends.pick_random().scene)
	return plan