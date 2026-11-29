class_name EventDirector
extends Node2D
## Places event rooms into the terrain as it is generated, tracks which event
## the player is standing at, and triggers it on "interact".

signal interact_target_changed(event: GameEvent)

const EVENT_DIR := "res://data/events/"
## Rows between rooms.
const MIN_GAP := 16
const MAX_GAP := 26
const FIRST_ROW := 10
## A shop is guaranteed at least this often (rows).
const MAX_ROWS_WITHOUT_SHOP := 30

var pool: Array[EventData] = []
var nearby: GameEvent

var _rng := RandomNumberGenerator.new()
var _next_row := FIRST_ROW
var _last_shop_row := 0
var _player: Player
var _terrain: Terrain
var _skills: SkillManager
var _dialog: EventDialog
var _choices: LevelUpScreen
var _collapse: Collapse


func setup(player: Player, terrain: Terrain, skills: SkillManager, dialog: EventDialog,
		choices: LevelUpScreen, collapse: Collapse, run_seed: int) -> void:
	_player = player
	_terrain = terrain
	_skills = skills
	_dialog = dialog
	_choices = choices
	_collapse = collapse
	_rng.seed = run_seed + 1
	_load_pool()
	terrain.rows_generated.connect(_on_rows_generated)
	_on_rows_generated(terrain.generated_to())


func events() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n is GameEvent)


## Places a specific event with its room so the room's floor is at interior.end.y.
func spawn_event(data: EventData, interior: Rect2i) -> GameEvent:
	_terrain.stamp_room(interior)
	var event: GameEvent = data.effect.new()
	event.data = data
	event.cell = Vector2i(interior.position.x + (interior.size.x >> 1), interior.end.y - 1)
	event.player = _player
	event.terrain = _terrain
	event.skills = _skills
	event.dialog = _dialog
	event.choices = _choices
	event.name = "%s_%d" % [data.id, event.cell.y]
	add_child(event)
	event.global_position = _terrain.cell_center(event.cell)
	event.player_entered.connect(_on_player_entered)
	event.player_exited.connect(_on_player_exited)
	Events.publish(&"event_spawned", {"id": data.id, "cell": event.cell})
	return event


func _process(_delta: float) -> void:
	if Run.is_over or get_tree().paused:
		return
	if nearby and nearby.can_interact() and Input.is_action_just_pressed(&"interact"):
		nearby.interact()
	# Free events buried by the collapse.
	for event in events():
		if event.global_position.y < _collapse.front_y - Terrain.BLOCK_SIZE:
			if event == nearby:
				_on_player_exited(event)
			event.queue_free()


func _on_rows_generated(up_to_row: int) -> void:
	while _next_row + 6 < up_to_row:
		var data := _pick_event(_next_row)
		if data:
			var size := data.room_size
			var x := _rng.randi_range(2, _terrain.width - 3 - size.x)
			var interior := Rect2i(Vector2i(x, _next_row), size)
			spawn_event(data, interior)
			if data.id == &"vault":
				_place_key(interior)
			elif data.id == &"shop":
				_last_shop_row = _next_row
		_next_row += _rng.randi_range(MIN_GAP, MAX_GAP)


func _pick_event(row: int) -> EventData:
	if row - _last_shop_row >= MAX_ROWS_WITHOUT_SHOP:
		var shops := pool.filter(func(e: EventData) -> bool: return e.id == &"shop")
		if shops:
			_last_shop_row = row
			return shops[0]
	var candidates := pool.filter(func(e: EventData) -> bool: return e.fits_depth(row))
	var weights := candidates.map(func(e: EventData) -> float: return e.weight)
	var i := WeightedRandom.pick_index(weights, _rng)
	return candidates[i] if i != -1 else null


## Hides a vault key somewhere in the rows above the vault.
func _place_key(vault: Rect2i) -> void:
	var top := maxi(maxi(2, _terrain.pruned_to() + 2), vault.position.y - 18)
	var bottom := vault.position.y - 5
	if bottom <= top:
		return
	var cell := Vector2i(_rng.randi_range(1, _terrain.width - 2), _rng.randi_range(top, bottom))
	_terrain.set_block(cell, Terrain.Block.KEY)


func _on_player_entered(event: GameEvent) -> void:
	if event.can_interact():
		nearby = event
		interact_target_changed.emit(event)


func _on_player_exited(event: GameEvent) -> void:
	if nearby == event:
		nearby = null
		interact_target_changed.emit(null)


func _load_pool() -> void:
	pool.clear()
	for file in ResourceLoader.list_directory(EVENT_DIR):
		if file.ends_with(".tres") or file.ends_with(".res"):
			var data := load(EVENT_DIR + file) as EventData
			if data and data.effect:
				pool.append(data)
