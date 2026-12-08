class_name Worm
extends Node2D
## A giant worm chasing the player through the rock. It is turn-based: for
## every cell the player moves (left, right or down) the worm takes one turn
## toward the player, moving either horizontally or vertically, never both:
## every Y_EVERY-th turn 1 row along y, every other turn X_STEP cells along x
## (just 1 if the x gap is 1, none in the player's column). Its head is HEAD_SIZE cells wide
## and eats every block it passes through (except the side walls). It starts
## off-screen to the left of the spawn cave; driving left reveals it.
## Touching its head (player cell inside the head square) kills the player.
## The drawn worm slides along its path one cell at a time (never diagonally).

const HEAD_SIZE := 5
const HEAD_RADIUS := 2  # cells from the head's centre to its edge
## Cells along x on a horizontal turn (capped by the x gap). Every Y_EVERY-th
## turn is a vertical one: 1 row along y and nothing along x.
const X_STEP := 2
const Y_EVERY := 2
## Body segments (past head cells) drawn behind the head.
const BODY_LENGTH := 14
## How fast the drawn worm slides along its path, in cells per second.
const GLIDE_SPEED := 10.0
## Drawn lag (cells) beyond which the animation catches up faster.
const MAX_LAG := 6.0
const SKIN := Color(0.62, 0.5, 0.36)
const SKIN_DARK := Color(0.42, 0.32, 0.22)
const MOUTH := Color(0.22, 0.05, 0.05)
const TOOTH := Color(0.95, 0.92, 0.8)
## Wasteland armour: bolted-on spikes and rusty scrap plates.
const SPIKE := Color(0.55, 0.56, 0.58)
const PLATE := Color(0.5, 0.24, 0.1)

## When false the worm ignores player moves (tests, cutscenes).
var active := true
## Skips every Nth turn (0 = never); set from the car's worm_stall stat.
var stall_every := 0
## Below SPEEDUP_ROW the worm gets faster: turns per player move double every
## SPEEDUP_ROWS rows (exponential), so digging down stops outrunning it and it
## eventually catches up (straight down: about 0.5 rows a turn at first, more
## than 1 below ~180 m).
const SPEEDUP_ROW := 30
const SPEEDUP_ROWS := 150.0
var _pending := 0.0  # turns owed (fractions carry over)
var _heard := 0  # turns asked for, stalled ones included

## A turn was skipped (stall_every).
signal stalled
## Columns between the spawn column and the head's centre at the start.
@export var start_gap := 18

## Logical cell of the head's centre.
var head := Vector2i.ZERO
## Turns taken; the worm moves along y on every Y_EVERY-th one.
var turns := 0
## Past head cells, newest first (body segments).
var body: Array[Vector2i] = []
## Every cell the head has passed through, newest first, each next to the
## one before (no diagonal hops). The drawn worm follows it.
var path: Array[Vector2i] = []

var _terrain: Terrain
var _target_cell := Vector2i.ZERO
var _lag := 0.0  # cells the drawn head is behind `head`, along `path`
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
	head = Vector2i(target_cell.x - start_gap, target_cell.y - HEAD_RADIUS)
	turns = 0
	_heard = 0
	_pending = 0.0
	body.clear()
	for i in BODY_LENGTH:
		body.append(head + Vector2i(-(i + 1), 0))
	for x in range(head.x, target_cell.x - Terrain.SPAWN_CAVE_HALF_WIDTH + 1):
		_terrain.carve(Vector2i(x, head.y), HEAD_RADIUS)
	path = [head]
	path.append_array(body)
	_lag = 0.0
	_direction = Vector2.RIGHT
	queue_redraw()


## Called whenever the player's cell changes. The worm takes one step per cell
## the player moved (a fall of 3 rows = 3 steps).
func on_player_moved(from: Vector2i, to: Vector2i) -> void:
	var steps := absi(to.x - from.x) + absi(to.y - from.y)
	_target_cell = to
	_pending += steps * speed_at(to.y)
	while _pending >= 1.0:
		_pending -= 1.0
		step_toward(to)


## Turns the worm takes per cell the player moves at `row`.
static func speed_at(row: int) -> float:
	return pow(2.0, maxi(0, row - SPEEDUP_ROW) / SPEEDUP_ROWS)


## One turn toward `cell`, either vertical or horizontal: every Y_EVERY-th
## turn 1 row toward the player's row, otherwise up to X_STEP cells along x
## (never past the player's column).
func step_toward(cell: Vector2i) -> void:
	# A stalled turn doesn't count, so the x / y rhythm carries on after it.
	_heard += 1
	if stall_every > 0 and _heard % stall_every == 0:
		stalled.emit()
		return
	turns += 1
	if turns % Y_EVERY == 0:
		var dy := cell.y - head.y
		if dy != 0:
			_move_to(Vector2i(head.x, head.y + signi(dy)))
			_direction = Vector2(0, signi(dy))
		return
	var dx := cell.x - head.x
	for i in mini(absi(dx), X_STEP):
		_move_to(Vector2i(head.x + signi(dx), head.y))
	if dx != 0:
		_direction = Vector2(signi(dx), 0)


func _move_to(next: Vector2i) -> void:
	if next == head:
		return
	body.push_front(head)
	if body.size() > BODY_LENGTH:
		body.pop_back()
	head = next
	_terrain.carve(head, HEAD_RADIUS)
	_record_path(next)


## Adds the new head cell to `path`, filling any jump (e.g. the head set
## directly) with straight x-then-y cells so the path never goes diagonal.
func _record_path(cell: Vector2i) -> void:
	var last := path[0] if path else cell
	var steps: Array[Vector2i] = []
	while last.x != cell.x:
		last.x += signi(cell.x - last.x)
		steps.append(last)
	while last.y != cell.y:
		last.y += signi(cell.y - last.y)
		steps.append(last)
	if steps.is_empty():
		steps.append(cell)
	for step in steps:
		path.push_front(step)
	_lag += steps.size()
	var keep := BODY_LENGTH + 2 + ceili(_lag)
	if path.size() > keep:
		path.resize(keep)


## Cells of free space between the head's edge and `cell` (0 = touching).
func gap_to(cell: Vector2i) -> int:
	var d := cell - head
	return maxi(0, maxi(absi(d.x), absi(d.y)) - HEAD_RADIUS - 1)


## Spits the car out (Ejector Seat): the head backs up along the way it came
## until `cell` is at least `gap` free cells away from it (or the remembered
## path runs out).
func recoil(cell: Vector2i, gap := 4) -> void:
	while path.size() > 1 and gap_to(cell) < gap:
		path.pop_front()
		head = path[0]
		_lag = maxf(0.0, _lag - 1.0)
	body.clear()
	for i in range(1, mini(path.size(), BODY_LENGTH + 1)):
		body.append(path[i])
	queue_redraw()


func has_caught(cell: Vector2i) -> bool:
	var d := cell - head
	return absi(d.x) <= HEAD_RADIUS and absi(d.y) <= HEAD_RADIUS


## Drawn position `at` cells back along the path (0 = head's cell),
## interpolating between neighbouring path cells.
func _path_pos(at: float) -> Vector2:
	if path.is_empty():
		return _cell_pos(head)
	var i := clampi(floori(at), 0, path.size() - 1)
	var j := mini(i + 1, path.size() - 1)
	return _cell_pos(path[i]).lerp(_cell_pos(path[j]), clampf(at - i, 0.0, 1.0))


func _cell_pos(cell: Vector2i) -> Vector2:
	return to_local(_terrain.cell_center(cell))


func _process(delta: float) -> void:
	if _terrain == null:
		return
	_time += delta
	if path.is_empty() or path[0] != head:
		_record_path(head)
	var speed := GLIDE_SPEED * maxf(1.0, _lag / MAX_LAG)
	_lag = maxf(0.0, _lag - speed * delta)
	# Mouth faces the way the drawn head is sliding along the path.
	var i := clampi(floori(_lag), 0, path.size() - 2)
	if path.size() > 1 and path[i] != path[i + 1]:
		_direction = Vector2(path[i] - path[i + 1])
	queue_redraw()


func _draw() -> void:
	if _terrain == null:
		return
	var block := float(Terrain.BLOCK_SIZE)
	var radius := HEAD_SIZE * block / 2.0
	# Body: tail first so nearer segments overlap it, tapering toward the tail.
	for i in range(BODY_LENGTH - 1, -1, -1):
		var t := float(i + 1) / (BODY_LENGTH + 1)
		var r := radius * lerpf(0.95, 0.55, t)
		var p := _path_pos(_lag + i + 1)
		# Spikes bolted round the segment, then the segment itself.
		for k in 5:
			var a := TAU * k / 5.0 + i * 0.7
			var dir := Vector2.from_angle(a)
			draw_colored_polygon(PackedVector2Array([p + dir.rotated(0.18) * r * 0.9,
					p + dir.rotated(-0.18) * r * 0.9, p + dir * r * 1.28]), SPIKE)
		draw_circle(p, r, SKIN_DARK)
		draw_circle(p, r * 0.88, SKIN.darkened(0.12 * t))
		# Ring ridges; every other segment wears a band of rusty scrap plate.
		draw_arc(p, r * 0.7, 0.0, TAU, 24, SKIN_DARK, 4.0)
		if i % 2 == 0:
			draw_arc(p, r * 0.8, 0.0, TAU, 28, PLATE, r * 0.16)
			for k in 6:
				var bolt := p + Vector2.from_angle(TAU * k / 6.0 + i) * r * 0.8
				draw_circle(bolt, 3.5, PLATE.lightened(0.35))
	# Head, crowned with long spikes.
	var head_pos := _path_pos(_lag)
	for k in 12:
		var dir := Vector2.from_angle(TAU * k / 12.0 + 0.13)
		draw_colored_polygon(PackedVector2Array([head_pos + dir.rotated(0.13) * radius * 0.92,
				head_pos + dir.rotated(-0.13) * radius * 0.92, head_pos + dir * radius * (1.3 + 0.08 * (k % 2))]), SPIKE)
	draw_circle(head_pos, radius, SKIN_DARK)
	draw_circle(head_pos, radius * 0.92, SKIN)
	# Open, pulsing mouth facing the direction of travel, ringed with teeth.
	var chew := 0.5 + 0.5 * sin(_time * 7.0)
	var mouth_center := head_pos + _direction * radius * 0.25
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
