class_name Worm
extends Node2D
## A giant worm chasing the player through the rock. It is turn-based: for
## every cell the player moves (left, right or down) the worm moves toward the
## player X_STEP cells along x (just 1 if the x gap is 1) and Y_STEP cells
## along y (half cells add up). Its head is HEAD_SIZE cells wide
## and eats every block it passes through (except the side walls). It starts
## off-screen to the left of the spawn cave; driving left reveals it.
## Touching its head (player cell inside the head square) kills the player.

const HEAD_SIZE := 5
const HEAD_RADIUS := 2  # cells from the head's centre to its edge
## Per player move: cells along x (capped by the x gap) and along y.
const X_STEP := 2
const Y_STEP := 0.5
## Body segments (past head cells) drawn behind the head.
const BODY_LENGTH := 14
## How fast the drawn head glides to its logical cell, in cells per second.
const GLIDE_SPEED := 10.0
const SKIN := Color(0.62, 0.5, 0.36)
const SKIN_DARK := Color(0.42, 0.32, 0.22)
const MOUTH := Color(0.22, 0.05, 0.05)
const TOOTH := Color(0.95, 0.92, 0.8)

## When false the worm ignores player moves (tests, cutscenes).
var active := true
## Columns between the spawn column and the head's centre at the start.
@export var start_gap := 18

## Logical cell of the head's centre (its y is head_y rounded).
var head := Vector2i.ZERO
## Exact head row; moves in Y_STEP increments.
var head_y := 0.0
## Past head cells, newest first (body segments).
var body: Array[Vector2i] = []

var _terrain: Terrain
var _target_cell := Vector2i.ZERO
var _head_pos := Vector2.ZERO  # drawn head position (glides toward head)
var _body_pos: Array[Vector2] = []
var _direction := Vector2.RIGHT
var _time := 0.0


func _ready() -> void:
	# Keep animating (gliding and chewing) after the run ends and pauses.
	process_mode = Node.PROCESS_MODE_ALWAYS


## Places the worm to the left of `target_cell` (the spawn), with its body
## trailing off further left, and carves the tunnel it came through: straight
## from its head into the spawn cave, its floor level with the cave floor.
func start(terrain: Terrain, target_cell: Vector2i) -> void:
	_terrain = terrain
	_target_cell = target_cell
	# Head centre HEAD_RADIUS rows up: the tunnel's bottom row is the
	# player's row, so the tunnel floor is the cave floor.
	head = Vector2i(_clamp_x(target_cell.x - start_gap), target_cell.y - HEAD_RADIUS)
	head_y = head.y
	body.clear()
	for i in BODY_LENGTH:
		body.append(head + Vector2i(-(i + 1), 0))
	for x in range(head.x, target_cell.x - Terrain.SPAWN_CAVE_HALF_WIDTH + 1):
		_terrain.carve(Vector2i(x, head.y), HEAD_RADIUS)
	_head_pos = _head_target()
	_body_pos.clear()
	for cell in body:
		_body_pos.append(_cell_pos(cell))
	_direction = Vector2.RIGHT
	queue_redraw()


## Called whenever the player's cell changes. The worm takes one step per cell
## the player moved (a fall of 3 rows = 3 steps).
func on_player_moved(from: Vector2i, to: Vector2i) -> void:
	var steps := absi(to.x - from.x) + absi(to.y - from.y)
	_target_cell = to
	for i in steps:
		step_toward(to)


## One step toward `cell`: up to X_STEP cells along x (never past the
## player's column) and Y_STEP along y (never past the player's row).
func step_toward(cell: Vector2i) -> void:
	var dx := cell.x - head.x
	var dir := Vector2(signi(dx), 0)
	for i in mini(absi(dx), X_STEP):
		_move_to(Vector2i(_clamp_x(head.x + signi(dx)), head.y))
	var dy := cell.y - head_y
	if not is_zero_approx(dy):
		head_y += signf(dy) * minf(absf(dy), Y_STEP)
		_move_to(Vector2i(head.x, floori(head_y + 0.5)))
		dir.y = signf(dy) * 0.5
	if dir != Vector2.ZERO:
		_direction = dir.normalized()


func _move_to(next: Vector2i) -> void:
	if next == head:
		return
	body.push_front(head)
	if body.size() > BODY_LENGTH:
		body.pop_back()
	head = next
	_terrain.carve(head, HEAD_RADIUS)


## Cells of free space between the head's edge and `cell` (0 = touching).
func gap_to(cell: Vector2i) -> int:
	var d := cell - head
	return maxi(0, maxi(absi(d.x), absi(d.y)) - HEAD_RADIUS - 1)


func has_caught(cell: Vector2i) -> bool:
	var d := cell - head
	return absi(d.x) <= HEAD_RADIUS and absi(d.y) <= HEAD_RADIUS


func _clamp_x(x: int) -> int:
	return clampi(x, 1 + HEAD_RADIUS, _terrain.width - 2 - HEAD_RADIUS)


## Drawn head position, including the half-cell part of head_y.
func _head_target() -> Vector2:
	return _cell_pos(head) + Vector2(0, (head_y - head.y) * Terrain.BLOCK_SIZE)


func _cell_pos(cell: Vector2i) -> Vector2:
	return to_local(_terrain.cell_center(cell))


func _process(delta: float) -> void:
	if _terrain == null:
		return
	_time += delta
	var glide := GLIDE_SPEED * Terrain.BLOCK_SIZE * delta
	_head_pos = _head_pos.move_toward(_head_target(), glide)
	while _body_pos.size() < body.size():
		_body_pos.append(_body_pos.back() if _body_pos else _head_pos)
	_body_pos.resize(body.size())
	for i in body.size():
		_body_pos[i] = _body_pos[i].move_toward(_cell_pos(body[i]), glide)
	queue_redraw()


func _draw() -> void:
	if _terrain == null:
		return
	var block := float(Terrain.BLOCK_SIZE)
	var radius := HEAD_SIZE * block / 2.0
	# Body: tail first so nearer segments overlap it, tapering toward the tail.
	for i in range(_body_pos.size() - 1, -1, -1):
		var t := float(i + 1) / (BODY_LENGTH + 1)
		var r := radius * lerpf(0.95, 0.55, t)
		var p := _body_pos[i]
		draw_circle(p, r, SKIN_DARK)
		draw_circle(p, r * 0.88, SKIN.darkened(0.12 * t))
		# Ring ridges.
		draw_arc(p, r * 0.7, 0.0, TAU, 24, SKIN_DARK, 4.0)
	# Head.
	draw_circle(_head_pos, radius, SKIN_DARK)
	draw_circle(_head_pos, radius * 0.92, SKIN)
	# Open, pulsing mouth facing the direction of travel, ringed with teeth.
	var chew := 0.5 + 0.5 * sin(_time * 7.0)
	var mouth_center := _head_pos + _direction * radius * 0.25
	var mouth_r := radius * lerpf(0.55, 0.68, chew)
	draw_circle(mouth_center, mouth_r + 6.0, SKIN_DARK)
	draw_circle(mouth_center, mouth_r, MOUTH)
	for ring in 2:
		var ring_r := mouth_r * (0.95 - ring * 0.35)
		var teeth := 16 - ring * 6
		for k in teeth:
			var a := TAU * k / teeth + _time * (0.6 if ring == 0 else -0.9)
			var dir := Vector2.from_angle(a)
			var base := mouth_center + dir * ring_r
			var side := dir.orthogonal() * 9.0
			var tip := base - dir * (22.0 - ring * 6.0)
			draw_colored_polygon(PackedVector2Array([base + side, base - side, tip]), TOOTH)
	draw_circle(mouth_center, mouth_r * 0.25, Color(0, 0, 0))
