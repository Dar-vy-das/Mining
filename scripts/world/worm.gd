class_name Worm
extends Node2D
## A giant worm chasing the player through the rock. It is tick-based: the
## car's moves and drill hits spend ticks (see Ticks), and for every
## TICKS_PER_TURN ticks the worm takes one turn toward the player (add_ticks),
## moving either horizontally or vertically, never both:
## every Y_EVERY-th turn 1 row along y, every other turn X_STEP cells along x
## (just 1 if the x gap is 1, none in the player's column). Its head is HEAD_SIZE cells wide
## and eats every block it passes through (except the side walls). It starts
## off-screen to the left of the spawn cave; driving left reveals it.
## Touching its head (player cell inside the head square) kills the player.
## The drawn worm slides along its path one cell at a time (never diagonally);
## WormArt (a child) draws it.

const HEAD_SIZE := 5
const HEAD_RADIUS := 2  # cells from the head's centre to its edge
## Cells along x on a horizontal turn (capped by the x gap). Every Y_EVERY-th
## turn is a vertical one: 1 row along y and nothing along x.
const X_STEP := 2
const Y_EVERY := 2
## Ticks spent by the player per worm turn (7: about the pace it had when
## a move cost 8 ticks and a turn 10, with digging still the dearest).
const TICKS_PER_TURN := 7
## Body segments (past head cells) drawn behind the head.
const BODY_LENGTH := 24
## How fast the drawn worm slides along its path, in cells per second.
const GLIDE_SPEED := 10.0
## Drawn lag (cells) beyond which the animation catches up faster.
const MAX_LAG := 6.0

## When false the worm ignores player moves (tests, cutscenes).
var active := true
## Columns between the spawn column and the head's centre at the start.
@export var start_gap := 18

## Logical cell of the head's centre.
var head := Vector2i.ZERO
## Turns taken; the worm moves along y on every Y_EVERY-th one.
var turns := 0
## Ticks spent toward the next turn (0 .. TICKS_PER_TURN - 1).
var ticks := 0
## Past head cells, newest first (body segments).
var body: Array[Vector2i] = []
## Every cell the head has passed through, newest first, each next to the
## one before (no diagonal hops). The drawn worm follows it.
var path: Array[Vector2i] = []

## The worm took a turn (add_ticks).
signal turned

var _terrain: Terrain
var _target_cell := Vector2i.ZERO
var _lag := 0.0  # cells the drawn head is behind `head`, along `path`
var _direction := Vector2.RIGHT
var _art := WormArt.new()


func _ready() -> void:
	# Keep animating (gliding and chewing) after the run ends and pauses.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_art.name = "Art"
	_art.bite_radius = HEAD_SIZE * Terrain.BLOCK_SIZE / 2.0
	_art.segments = BODY_LENGTH
	add_child(_art)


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
	ticks = 0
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


## The player spent `amount` ticks (now at `target`): one turn toward it
## for every TICKS_PER_TURN collected.
func add_ticks(amount: int, target: Vector2i) -> void:
	_target_cell = target
	ticks += amount
	while ticks >= TICKS_PER_TURN:
		ticks -= TICKS_PER_TURN
		step_toward(target)
		turned.emit()


## How far along the next turn is (0..1).
func turn_progress() -> float:
	return ticks / float(TICKS_PER_TURN)


## One turn toward `cell`, either vertical or horizontal: every Y_EVERY-th
## turn 1 row toward the player's row, otherwise up to X_STEP cells along x
## (never past the player's column).
func step_toward(cell: Vector2i) -> void:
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


func has_caught(cell: Vector2i) -> bool:
	var d := cell - head
	return absi(d.x) <= HEAD_RADIUS and absi(d.y) <= HEAD_RADIUS


## Drawn position `at` cells back along the path (0 = head's cell),
## interpolating between neighbouring path cells.
## World position of the drawn head (its maw).
func head_position() -> Vector2:
	return to_global(_path_pos(_lag))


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
	if path.is_empty() or path[0] != head:
		_record_path(head)
	var speed := GLIDE_SPEED * maxf(1.0, _lag / MAX_LAG)
	_lag = maxf(0.0, _lag - speed * delta)
	# Mouth faces the way the drawn head is sliding along the path.
	var i := clampi(floori(_lag), 0, path.size() - 2)
	if path.size() > 1 and path[i] != path[i + 1]:
		_direction = Vector2(path[i] - path[i + 1])
	# Feed the drawing its centre line: samples back along the path.
	var raw: Array[Vector2] = []
	for k in WormArt.points_for(BODY_LENGTH):
		raw.append(_path_pos(_lag + float(k) / WormArt.SAMPLES_PER_CELL))
	_art.raw = raw
	_art.direction = _direction
