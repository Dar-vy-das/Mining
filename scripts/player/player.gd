class_name Player
extends CharacterBody2D
## Mining car. Drives left/right, digs the block it pushes against, digs
## straight down while "dig_down" is held, and (with a skill) thrusts upward.
## Has hull (HP) and fuel; all tunable numbers live in `stats` so skills,
## machines and difficulty can modify them.

signal hull_changed(hull: float, max_hull: float)
signal fuel_changed(fuel: float, max_fuel: float)
signal died(reason: String)

const NO_TARGET := Vector2i(1 << 30, 1 << 30)
## Landing faster than this (units/s) damages the hull.
const SAFE_LANDING_SPEED := 1000.0
const FALL_DAMAGE_PER_SPEED := 0.06

@export var acceleration := 2400.0
@export var gravity := 2400.0
@export var max_fall_speed := 1600.0
@export var thrust_acceleration := 5200.0
@export var thrust_speed := 480.0
@export_group("Fuel use per second")
@export var idle_fuel_use := 0.5
@export var drive_fuel_use := 1.0
@export var dig_fuel_use := 1.6
@export var thrust_fuel_use := 3.0

var stats := StatBlock.new({
	&"max_hull": 100.0,
	&"max_fuel": 100.0,
	&"move_speed": 360.0,
	&"drill_power": 1.0,   # dig speed multiplier (all blocks)
	&"dig_soil": 1.0,      # extra dig speed multiplier per material
	&"dig_rock": 1.0,
	&"dig_crystal": 1.0,
	&"dig_ore": 1.0,
	&"fuel_use": 1.0,      # fuel consumption multiplier
	&"fall_damage": 1.0,   # fall damage multiplier
	&"xp_gain": 1.0,       # all XP
	&"xp_soil": 1.0,       # XP multiplier per material
	&"xp_rock": 1.0,
	&"xp_crystal": 1.0,
	&"xp_ore": 1.0,
	&"fuel_per_soil": 0.0, # fuel gained per block of a material
	&"fuel_per_rock": 0.0,
	&"fuel_per_crystal": 0.0,
	&"fuel_per_ore": 0.0,
	&"sell_value": 1.0,    # all sell prices
	&"value_soil": 1.0,    # sell price multiplier per material
	&"value_rock": 1.0,
	&"value_crystal": 1.0,
	&"value_ore": 1.0,
	&"cargo_capacity": 50.0,
	&"thrust": 0.0,        # > 0 enables thrusters
	&"thrust_fuel_use": 1.0,
})
var hull := 0.0
var fuel := 0.0
## Cargo hold for mined resources (see Items).
var cargo := Inventory.new(50)
var terrain: Terrain
var facing := 1
var is_dead := false

var _is_digging := false
var _dig_cell := NO_TARGET
var _dig_elapsed := 0.0
var _fall_start_y := 0.0

@onready var _visual: CarVisual = $Visual
@onready var _half_size: Vector2 = ($CollisionShape2D.shape as RectangleShape2D).size / 2.0


func _ready() -> void:
	hull = max_hull()
	fuel = max_fuel()
	cargo.capacity = int(stats.get_value(&"cargo_capacity"))
	stats.changed.connect(_on_stat_changed)


func max_hull() -> float:
	return stats.get_value(&"max_hull")


func max_fuel() -> float:
	return stats.get_value(&"max_fuel")


func is_digging() -> bool:
	return _is_digging


## World y of the top of the car.
func top_y() -> float:
	return global_position.y - _half_size.y


func take_damage(amount: float, cause := "Hull destroyed") -> void:
	if is_dead or amount <= 0.0:
		return
	hull -= amount
	hull_changed.emit(hull, max_hull())
	# Listeners (e.g. skills) may react and heal before the death check.
	Events.publish(&"player_damaged", {"amount": amount, "hull": hull, "max_hull": max_hull()})
	if hull <= 0.0:
		hull = 0.0
		die(cause)


func heal(amount: float) -> void:
	if is_dead:
		return
	hull = minf(hull + amount, max_hull())
	hull_changed.emit(hull, max_hull())


func add_fuel(amount: float) -> void:
	if is_dead:
		return
	fuel = minf(fuel + amount, max_fuel())
	fuel_changed.emit(fuel, max_fuel())


func die(reason: String) -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	_stop_digging()
	_visual.modulate = Color(0.45, 0.45, 0.45)
	died.emit(reason)


func _physics_process(delta: float) -> void:
	if is_dead or terrain == null:
		return
	var dir := int(signf(Input.get_axis(&"move_left", &"move_right")))
	var dig_down := Input.is_action_pressed(&"dig_down")
	var thrusting := stats.get_value(&"thrust") > 0.0 and Input.is_action_pressed(&"thrust") and fuel > 0.0
	if dir != 0:
		facing = dir

	var target := NO_TARGET if thrusting else _find_dig_target(dir, dig_down)
	if target != NO_TARGET:
		_dig(target, delta)
	else:
		_stop_digging()

	var move_speed := stats.get_value(&"move_speed")
	var digging_down := _is_digging and _dig_cell.y > _current_cell().y
	if digging_down or (dig_down and is_on_floor()):
		velocity.x = _pull_to_column_center(move_speed)
	elif _is_digging:
		velocity.x = 0.0
	else:
		velocity.x = move_toward(velocity.x, dir * move_speed, acceleration * delta)
	if thrusting:
		velocity.y = maxf(velocity.y - thrust_acceleration * delta, -thrust_speed * stats.get_value(&"thrust"))
	else:
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

	var was_on_floor := is_on_floor()
	var impact_speed := velocity.y
	move_and_slide()
	if was_on_floor and not is_on_floor():
		_fall_start_y = global_position.y
	elif not is_on_floor():
		_fall_start_y = minf(_fall_start_y, global_position.y)
	elif not was_on_floor:
		_on_landed(impact_speed)

	_use_fuel(delta, dir, thrusting)
	_visual.facing = facing
	_visual.drilling = _is_digging
	_visual.drill_down = digging_down
	_visual.thrusting = thrusting


func _on_stat_changed(stat: StringName) -> void:
	match stat:
		&"max_hull":
			hull = minf(hull, max_hull())
			hull_changed.emit(hull, max_hull())
		&"max_fuel":
			fuel = minf(fuel, max_fuel())
			fuel_changed.emit(fuel, max_fuel())
		&"cargo_capacity":
			cargo.capacity = int(stats.get_value(&"cargo_capacity"))


func _on_landed(impact_speed: float) -> void:
	var fall_blocks := (global_position.y - _fall_start_y) / Terrain.BLOCK_SIZE
	Events.publish(&"player_landed", {
		"impact_speed": impact_speed,
		"fall_blocks": fall_blocks,
		"cell": _current_cell(),
	})
	var damage := maxf(0.0, impact_speed - SAFE_LANDING_SPEED) * FALL_DAMAGE_PER_SPEED
	take_damage(damage * stats.get_value(&"fall_damage"), "Fell too far")


func _use_fuel(delta: float, dir: int, thrusting: bool) -> void:
	var rate := idle_fuel_use
	if _is_digging:
		rate = dig_fuel_use
	elif dir != 0:
		rate = drive_fuel_use
	if thrusting:
		rate += thrust_fuel_use * stats.get_value(&"thrust_fuel_use")
	fuel -= rate * stats.get_value(&"fuel_use") * delta
	fuel_changed.emit(maxf(fuel, 0.0), max_fuel())
	if fuel <= 0.0:
		fuel = 0.0
		die("Out of fuel")


func _current_cell() -> Vector2i:
	return terrain.cell_at(global_position)


func _find_dig_target(dir: int, dig_down: bool) -> Vector2i:
	if not is_on_floor():
		return NO_TARGET
	var cell := _current_cell()
	if dig_down:
		var below := cell + Vector2i.DOWN
		return below if terrain.is_diggable(below) else NO_TARGET
	if dir != 0:
		var side := cell + Vector2i(dir, 0)
		if terrain.is_diggable(side) and _is_touching(side, dir):
			return side
	return NO_TARGET


## True when the car's side is pressed against the given neighbouring cell.
func _is_touching(side: Vector2i, dir: int) -> bool:
	var cell_edge := terrain.cell_center(side).x - dir * Terrain.BLOCK_SIZE / 2.0
	var car_edge := global_position.x + dir * _half_size.x
	return absf(cell_edge - car_edge) < 4.0


func _dig(cell: Vector2i, delta: float) -> void:
	if not _is_digging or cell != _dig_cell:
		_is_digging = true
		_dig_cell = cell
		_dig_elapsed = 0.0
	_dig_elapsed += delta * dig_speed(cell)
	var duration := terrain.dig_time(cell)
	terrain.set_dig_progress(cell, _dig_elapsed / duration)
	if _dig_elapsed >= duration:
		var direction := cell - _current_cell()
		_is_digging = false
		_dig_cell = NO_TARGET
		terrain.remove_block(cell, &"drill", direction)


## Dig speed multiplier for the block at cell (drill power x material bonus).
func dig_speed(cell: Vector2i) -> float:
	var material := terrain.material_of(cell)
	var bonus := stats.get_value(StringName("dig_" + material)) if material else 1.0
	return stats.get_value(&"drill_power") * bonus


func _stop_digging() -> void:
	if _is_digging and terrain:
		terrain.clear_dig_progress()
	_is_digging = false
	_dig_cell = NO_TARGET


func _pull_to_column_center(move_speed: float) -> float:
	var center_x := terrain.cell_center(_current_cell()).x
	return clampf((center_x - global_position.x) * 12.0, -move_speed, move_speed)
