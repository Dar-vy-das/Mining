class_name Player
extends CharacterBody2D
## Mining car. Drives left/right, digs the block it pushes against,
## and digs straight down while "dig_down" is held.

const NO_TARGET := Vector2i(1 << 30, 1 << 30)

@export var move_speed := 360.0
@export var acceleration := 2400.0
@export var gravity := 2400.0
@export var max_fall_speed := 1600.0
## Dig speed multiplier (hook for drill upgrades).
@export var drill_power := 1.0

var terrain: Terrain
var facing := 1

var _is_digging := false
var _dig_cell := NO_TARGET
var _dig_elapsed := 0.0

@onready var _visual: CarVisual = $Visual
@onready var _half_width: float = ($CollisionShape2D.shape as RectangleShape2D).size.x / 2.0


func is_digging() -> bool:
	return _is_digging


func _physics_process(delta: float) -> void:
	var dir := int(signf(Input.get_axis(&"move_left", &"move_right")))
	var dig_down := Input.is_action_pressed(&"dig_down")
	if dir != 0:
		facing = dir

	var target := _find_dig_target(dir, dig_down)
	if target != NO_TARGET:
		_dig(target, delta)
	else:
		_stop_digging()

	var digging_down := _is_digging and _dig_cell.y > _current_cell().y
	if digging_down or (dig_down and is_on_floor() and terrain):
		velocity.x = _pull_to_column_center()
	elif _is_digging:
		velocity.x = 0.0
	else:
		velocity.x = move_toward(velocity.x, dir * move_speed, acceleration * delta)
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()

	_visual.facing = facing
	_visual.drilling = _is_digging
	_visual.drill_down = digging_down


func _current_cell() -> Vector2i:
	return terrain.cell_at(global_position) if terrain else Vector2i.ZERO


func _find_dig_target(dir: int, dig_down: bool) -> Vector2i:
	if terrain == null or not is_on_floor():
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
	var car_edge := global_position.x + dir * _half_width
	return absf(cell_edge - car_edge) < 4.0


func _dig(cell: Vector2i, delta: float) -> void:
	if not _is_digging or cell != _dig_cell:
		_is_digging = true
		_dig_cell = cell
		_dig_elapsed = 0.0
	_dig_elapsed += delta * drill_power
	var duration := terrain.dig_time(cell)
	terrain.set_dig_progress(cell, _dig_elapsed / duration)
	if _dig_elapsed >= duration:
		terrain.remove_block(cell)
		_is_digging = false
		_dig_cell = NO_TARGET


func _stop_digging() -> void:
	if _is_digging:
		terrain.clear_dig_progress()
	_is_digging = false
	_dig_cell = NO_TARGET


func _pull_to_column_center() -> float:
	var center_x := terrain.cell_center(_current_cell()).x
	return clampf((center_x - global_position.x) * 12.0, -move_speed, move_speed)
