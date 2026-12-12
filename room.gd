class_name Room
extends Node2D

const SIZE := Vector2(320, 184)
const COLS := 40
const ROWS := 23
const WALL_DEPTH := 2          # where ledges start inside the room
const CARVE_DEPTH := 4         # outer columns cleared at an opening
const LEDGE_LEN := 4           # tiles of ledge painted inside the room
const MAX_FLOOR := 3           # thickest floor we expect, in tiles
const SOLO_MARGIN_SIDE := 16.0
const SOLO_MARGIN_BOTTOM := 32.0

enum Height { LOW, MID, HIGH }

@export var has_entry := true  # off for the start room
@export var entry_height: Height = Height.LOW
@export var has_exit := true   # off for finish rooms
@export var exit_height: Height = Height.LOW
@export var auto_carve := true
@export var entry_floor_col := 5          # column sampled to find the entry floor
@export var exit_floor_col := COLS - 6    # column sampled to find the exit floor

@onready var spawn: Marker2D = $Spawn
@onready var tiles: TileMapLayer = get_node_or_null("TileMapLayer")

var solo_player: Player = null   # only set when this room is run alone (F6)
var wall_src := -1
var wall_atlas := Vector2i.ZERO
var entry_floor := ROWS - 1      # row of the floor surface near the entry
var exit_floor := ROWS - 1       # row of the floor surface near the exit

func _ready() -> void:
	if tiles != null:
		_check_painting()
		_find_wall_tile()
		entry_floor = _floor_top(entry_floor_col)
		exit_floor = _floor_top(exit_floor_col)

	# spawn sits just inside the entry opening, standing on the ledge or floor
	var feet_row := _surface_row(entry_height, entry_floor)
	spawn.position = Vector2(20, feet_row * 8 - 4)

	set_process(false)
	if get_tree().current_scene == self:
		# running this room by itself: keep the test player and respawn it on fall
		var p := find_child("Player", true, false)
		if p is Player:
			solo_player = p
			solo_player.global_position = spawn.global_position
			solo_player.spawn_position = spawn.global_position
			set_process(true)
	else:
		# loaded inside the Level: remove any leftover test players
		for n in find_children("*", "", true, false):
			if n is Player:
				n.queue_free()

	if not auto_carve:
		print("[Room %s] auto_carve is OFF" % name)
		return
	if tiles == null:
		push_warning("[Room %s] no child named exactly 'TileMapLayer', so nothing is carved" % name)
		return

	var erased_entry := 0
	var erased_exit := 0
	var left_entry := 0
	var left_exit := 0
	if has_entry:
		var rows := _opening_rows(entry_height, entry_floor)
		erased_entry = _carve_side(false, rows)
		left_entry = _count_blocking(false, rows)
		_paint_ledge(WALL_DEPTH, entry_height)
	if has_exit:
		var rows := _opening_rows(exit_height, exit_floor)
		erased_exit = _carve_side(true, rows)
		left_exit = _count_blocking(true, rows)
		_paint_ledge(COLS - WALL_DEPTH - LEDGE_LEN, exit_height)

	print("[Room %s] used=%s entry_floor=%d exit_floor=%d erased entry=%d exit=%d | still blocking entry=%d exit=%d" % [
		name, tiles.get_used_rect(), entry_floor, exit_floor,
		erased_entry, erased_exit, left_entry, left_exit])

func _process(_delta: float) -> void:
	if solo_player == null or solo_player.dead:
		return
	var box := Rect2(Vector2.ZERO, SIZE).grow_individual(
		SOLO_MARGIN_SIDE, SOLO_MARGIN_SIDE, SOLO_MARGIN_SIDE, SOLO_MARGIN_BOTTOM)
	if not box.has_point(solo_player.global_position):
		solo_player.die()

func get_rect() -> Rect2:
	return Rect2(global_position, SIZE)

# the room must be painted from tile (0,0) to (39,22); warn if it isn't
func _check_painting() -> void:
	var used := tiles.get_used_rect()
	if used.position != Vector2i.ZERO or used.end != Vector2i(COLS, ROWS):
		push_warning("[Room %s] painted area is %s but should be (0,0) to (40,23). Tiles outside it, or a TileMapLayer not at position (0,0), will break the room." % [name, used])
	if tiles.position != Vector2.ZERO:
		push_warning("[Room %s] TileMapLayer position is %s, it should be (0, 0)" % [name, tiles.position])

# remember a wall tile to copy for ledges
func _find_wall_tile() -> void:
	for y in range(ROWS):
		var cell := Vector2i(COLS - 1, y)
		var src := tiles.get_cell_source_id(cell)
		if src != -1:
			wall_src = src
			wall_atlas = tiles.get_cell_atlas_coords(cell)
			return

# row of the top of the floor at a given column
func _floor_top(col: int) -> int:
	var row := ROWS - 1
	if tiles.get_cell_source_id(Vector2i(col, row)) == -1:
		return ROWS - 1   # no floor at this column, fall back to the default
	while row > ROWS - 1 - MAX_FLOOR and tiles.get_cell_source_id(Vector2i(col, row - 1)) != -1:
		row -= 1
	return row

# first and last row of the opening
func _opening_rows(h: Height, floor_top: int) -> Vector2i:
	match h:
		Height.HIGH: return Vector2i(3, 9)
		Height.MID: return Vector2i(9, 15)
		_: return Vector2i(floor_top - 7, floor_top - 1)   # sits right above the floor

# the row you stand on at an opening
func _surface_row(h: Height, floor_top: int) -> int:
	match h:
		Height.HIGH: return 10
		Height.MID: return 16
		_: return floor_top

# columns to clear on one side, including any wall painted outside 0..39
func _carve_cols(from_right: bool) -> Vector2i:
	var used := tiles.get_used_rect()
	if from_right:
		return Vector2i(COLS - CARVE_DEPTH, maxi(used.end.x - 1, COLS - 1))
	return Vector2i(mini(used.position.x, 0), CARVE_DEPTH - 1)

# erases every tile in the opening rows on one side, no wall-finding needed
func _carve_side(from_right: bool, rows: Vector2i) -> int:
	var cols := _carve_cols(from_right)
	var count := 0
	for x in range(cols.x, cols.y + 1):
		for y in range(rows.x, rows.y + 1):
			var cell := Vector2i(x, y)
			if tiles.get_cell_source_id(cell) != -1:
				tiles.erase_cell(cell)
				count += 1
	return count

# debug: tiles still sitting in the opening after the carve (should be 0)
func _count_blocking(from_right: bool, rows: Vector2i) -> int:
	var cols := _carve_cols(from_right)
	var count := 0
	for x in range(cols.x, cols.y + 1):
		for y in range(rows.x, rows.y + 1):
			if tiles.get_cell_source_id(Vector2i(x, y)) != -1:
				count += 1
	return count

# copies the wall tile to make a small platform at the opening's height
func _paint_ledge(first_col: int, h: Height) -> void:
	if h == Height.LOW or wall_src == -1:
		return  # the floor is already there
	var row := _surface_row(h, ROWS - 1)
	for x in range(first_col, first_col + LEDGE_LEN):
		tiles.set_cell(Vector2i(x, row), wall_src, wall_atlas)