class_name Collapse
extends Node2D
## The mine caving in from above. Its front descends ever faster and never
## falls more than `max_gap_rows` behind the target, so the player must keep
## digging. Anything above the front is buried (and pruned from the terrain).

const ROCK_COLOR := Color(0.24, 0.2, 0.18)

@export var start_rows_above_surface := 6
@export var grace_time := 5.0
## Speed in blocks per second.
@export var base_speed := 0.45
@export var acceleration := 0.008
@export var max_speed := 3.0
@export var max_gap_rows := 14

## Multiplier from difficulty and skills.
var speed_multiplier := 1.0
## World y of the front (bottom edge) of the collapse.
var front_y := 0.0
## Seconds the collapse stays frozen (e.g. from a skill).
var frozen_time := 0.0

var _terrain: Terrain
var _target: Node2D
var _elapsed := 0.0


func start(terrain: Terrain, target: Node2D) -> void:
	_terrain = terrain
	_target = target
	_elapsed = 0.0
	front_y = terrain.cell_center(Vector2i(0, -start_rows_above_surface)).y - Terrain.BLOCK_SIZE / 2.0
	position = Vector2(terrain.global_position.x, front_y)
	queue_redraw()


func current_speed() -> float:
	if _elapsed < grace_time or frozen_time > 0.0:
		return 0.0
	return minf(base_speed + acceleration * (_elapsed - grace_time), max_speed) * speed_multiplier


## Distance in blocks from the front down to a world y (negative = buried).
func rows_above(world_y: float) -> float:
	return (world_y - front_y) / Terrain.BLOCK_SIZE


func _physics_process(delta: float) -> void:
	if _terrain == null:
		return
	_elapsed += delta
	if frozen_time > 0.0:
		frozen_time -= delta
		return
	front_y += current_speed() * Terrain.BLOCK_SIZE * delta
	if _elapsed >= grace_time:
		front_y = maxf(front_y, _target.global_position.y - max_gap_rows * Terrain.BLOCK_SIZE)
	position.y = front_y
	_terrain.prune_above(_terrain.cell_at(Vector2(0, front_y)).y - 2)


func _draw() -> void:
	var w := _terrain.world_width() if _terrain else 4000.0
	draw_rect(Rect2(0, -8000, w, 8000), ROCK_COLOR)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Jagged front edge.
	var points := PackedVector2Array([Vector2(0, 0)])
	var x := 0.0
	while x < w:
		x = minf(x + rng.randf_range(20, 50), w)
		points.append(Vector2(x, rng.randf_range(4, 34)))
	points.append(Vector2(w, 0))
	draw_colored_polygon(points, ROCK_COLOR)
	# Boulders.
	for i in 60:
		var p := Vector2(rng.randf_range(0, w), rng.randf_range(-900, 10))
		draw_circle(p, rng.randf_range(8, 26), ROCK_COLOR.lightened(rng.randf_range(0.05, 0.2)))
	draw_line(Vector2(0, 2), Vector2(w, 2), Color(0.9, 0.3, 0.1, 0.6), 4.0)
