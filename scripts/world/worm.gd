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
## The drawn worm slides along its path one cell at a time (never diagonally).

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
const BODY_LENGTH := 14
## How fast the drawn worm slides along its path, in cells per second.
const GLIDE_SPEED := 10.0
## Drawn lag (cells) beyond which the animation catches up faster.
const MAX_LAG := 6.0
## Sickly mauve flesh (stands out from the orange dirt), lit from the upper
## left: base, shadow, highlight, outline.
const SKIN := Color(0.56, 0.36, 0.4)
const SKIN_DARK := Color(0.3, 0.16, 0.2)
const SKIN_LIGHT := Color(0.84, 0.62, 0.6)
const OUTLINE := Color(0.09, 0.04, 0.05)
const MOUTH := Color(0.2, 0.02, 0.04)
const TOOTH := Color(0.95, 0.92, 0.8)
## Wasteland armour: bone spikes and bolted scrap plates down its back.
const SPIKE := Color(0.92, 0.86, 0.72)
const PLATE := Color(0.36, 0.3, 0.28)
const RUST := Color(0.55, 0.25, 0.1)
const EYE := Color(1.0, 0.2, 0.12)
## The light comes from here (the plates and spikes sit on this side).
const LIGHT := Vector2(-0.3, -1.0)
## Body samples per cell along the path (a smooth tube).
const SAMPLES_PER_CELL := 4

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
	# Centre line: samples back along the path, smoothed so the grid turns
	# become bends (the head end stays put), each with a radius (tapering,
	# with a crawling pulse) and a normal toward the light.
	var count := (BODY_LENGTH + 1) * SAMPLES_PER_CELL + 1
	var raw: Array[Vector2] = []
	for k in count:
		raw.append(_path_pos(_lag + float(k) / SAMPLES_PER_CELL))
	var centers: Array[Vector2] = []
	var radii: Array[float] = []
	for k in count:
		var sum := Vector2.ZERO
		var n := 0
		for j in range(maxi(0, k - 6), mini(count, k + 7)):
			sum += raw[j]
			n += 1
		centers.append(raw[k].lerp(sum / n, minf(1.0, k / 6.0)))
		var along := float(k) / (count - 1)
		var pulse := 1.0 + 0.06 * sin(along * 14.0 - _time * 5.0)
		radii.append(radius * lerpf(0.86, 0.34, along) * pulse)
	var normals: Array[Vector2] = []
	var tangents: Array[Vector2] = []
	for k in count:
		var ahead := centers[maxi(0, k - 1)]
		var behind := centers[mini(count - 1, k + 1)]
		var tangent := (ahead - behind).normalized() if ahead.distance_to(behind) > 0.01 else _direction
		if tangents.size() > 0 and tangent == Vector2.ZERO:
			tangent = tangents[-1]
		tangents.append(tangent)
		var normal := tangent.orthogonal()
		normals.append(normal if normal.dot(LIGHT) >= 0.0 else -normal)
	# Belly feelers wriggling (under everything).
	for k in range(SAMPLES_PER_CELL, count, 2):
		var c := centers[k]
		var r := radii[k]
		var wag := sin(_time * 9.0 + k * 1.3) * 0.5
		var root := c - normals[k] * r * 0.85
		var tip := root - normals[k].rotated(wag) * r * 0.32 - tangents[k] * r * 0.1
		draw_line(root, tip, SKIN_DARK, 5.0)
		draw_circle(tip, 3.0, SKIN_LIGHT.darkened(0.2))
	# The tube: an outline, then the flesh (tail first).
	for k in range(count - 1, -1, -1):
		draw_circle(centers[k], radii[k] + 5.0, OUTLINE)
	for k in range(count - 1, -1, -1):
		draw_circle(centers[k], radii[k], SKIN)
	# Shading strips along the tube: a shadow on the belly side, a highlight
	# and a wet glint on the lit side.
	_strip(centers, radii, normals, -0.98, -0.45, Color(SKIN_DARK, 0.75))
	_strip(centers, radii, normals, -0.45, -0.2, Color(SKIN_DARK, 0.3))
	_strip(centers, radii, normals, 0.25, 0.62, Color(SKIN_LIGHT, 0.45))
	_strip(centers, radii, normals, 0.4, 0.48, Color(1, 0.95, 0.95, 0.35))
	# Segments: a rib across the body at every joint, a bolted plate and a
	# bone spike on the back of each, a spiked stinger at the tail.
	for seg in range(BODY_LENGTH, 0, -1):
		var k := seg * SAMPLES_PER_CELL
		var c := centers[k]
		var r := radii[k]
		var n := normals[k]
		var t := tangents[k]
		var rib := PackedVector2Array([c + n * r * 0.97, c - t * r * 0.18, c - n * r * 0.97])
		draw_polyline(rib, OUTLINE.lerp(SKIN_DARK, 0.4), 6.0)
		draw_polyline(PackedVector2Array([rib[0] + t * 5.0, rib[1] + t * 5.0, rib[2] + t * 5.0]), Color(SKIN_LIGHT, 0.35), 2.0)
		var mid := mini(count - 1, k + SAMPLES_PER_CELL / 2)
		var pc := centers[mid]
		var pr := radii[mid]
		var pn := normals[mid]
		var pt := tangents[mid]
		# Spike first, so the plate's edge covers its root.
		var base := pc + pn * pr * 0.85
		var hook := -pt * pr * 0.35
		var spike := PackedVector2Array([base + pt * pr * 0.16, base - pt * pr * 0.16, base + pn * pr * 0.62 + hook])
		draw_colored_polygon(spike, SPIKE)
		draw_polyline(PackedVector2Array([spike[0], spike[2], spike[1]]), OUTLINE, 3.0)
		draw_line(spike[2], spike[2].lerp(base, 0.3), SPIKE.darkened(0.6), 4.0)
		var plate := PackedVector2Array([pc + pn * pr * 0.42 + pt * pr * 0.3, pc + pn * pr * 0.42 - pt * pr * 0.3,
				pc + pn * pr * 1.0 - pt * pr * 0.24, pc + pn * pr * 1.0 + pt * pr * 0.24])
		draw_colored_polygon(plate, PLATE if seg % 3 != 0 else RUST)
		draw_polyline(PackedVector2Array([plate[0], plate[1], plate[2], plate[3], plate[0]]), OUTLINE, 3.0)
		draw_line(plate[3], plate[0], Color(1, 1, 1, 0.18), 2.0)
		for corner in 4:
			draw_circle(plate[corner].lerp(pc + pn * pr * 0.71, 0.22), 3.2, PLATE.lightened(0.45))
	var tail := centers[count - 1]
	var tail_dir := -tangents[count - 1]
	var tail_r := radii[count - 1]
	for side: float in [-1.0, 0.0, 1.0]:
		var dir := tail_dir.rotated(side * 0.6)
		var spike := PackedVector2Array([tail + dir.orthogonal() * tail_r * 0.4, tail - dir.orthogonal() * tail_r * 0.4,
				tail + dir * tail_r * (1.9 if side == 0.0 else 1.3)])
		draw_colored_polygon(spike, SPIKE)
		draw_polyline(PackedVector2Array([spike[0], spike[2], spike[1]]), OUTLINE, 3.0)
	_draw_head(centers[0], tangents[0], normals[0], radius)


## A shading band along the body between `from` and `to` (shares of the
## radius toward the light side; negative: the belly side).
func _strip(centers: Array[Vector2], radii: Array[float], normals: Array[Vector2], from: float, to: float, color: Color) -> void:
	var colors := PackedColorArray([color, color, color, color])
	for k in range(centers.size() - 2, SAMPLES_PER_CELL - 1, -1):
		var a := centers[k + 1]
		var b := centers[k]
		var na := normals[k + 1] * radii[k + 1]
		var nb := normals[k] * radii[k]
		draw_primitive(PackedVector2Array([a + na * from, a + na * to, b + nb * to, b + nb * from]), colors, PackedVector2Array())


## The head: a spiked collar, a shaded dome, a cluster of glowing eyes, and
## the round maw facing forward - rings of teeth turning inside, ringed by
## four hooked jaws that snap open and shut - drooling, spitting dirt.
func _draw_head(at: Vector2, forward: Vector2, light: Vector2, radius: float) -> void:
	var chew := 0.5 + 0.5 * sin(_time * 7.0)
	# Collar: long spikes fanning out backward round the neck.
	for k in 11:
		var a := lerpf(-2.3, 2.3, k / 10.0)
		var dir := (-forward).rotated(a)
		var spike := PackedVector2Array([at + dir.rotated(0.12) * radius * 0.88, at + dir.rotated(-0.12) * radius * 0.88,
				at + dir * radius * (1.28 + 0.1 * (k % 2))])
		draw_colored_polygon(spike, SPIKE.darkened(0.15 * (k % 2)))
		draw_polyline(PackedVector2Array([spike[0], spike[2], spike[1]]), OUTLINE, 3.0)
	draw_circle(at, radius + 6.0, OUTLINE)
	draw_circle(at, radius, SKIN)
	# Dome shading: belly shadow, lit cap and a glint.
	draw_circle(at - light * radius * 0.16, radius * 0.9, SKIN.lerp(SKIN_DARK, 0.25))
	draw_circle(at + light * radius * 0.1, radius * 0.78, SKIN)
	draw_circle(at + light * radius * 0.42, radius * 0.32, Color(SKIN_LIGHT, 0.55))
	draw_circle(at + light * radius * 0.55 - forward * radius * 0.1, radius * 0.1, Color(1, 1, 1, 0.35))
	# Eyes: a cluster of beady red eyes on the lit side, behind the maw.
	var eyes := at + light * radius * 0.62 - forward * radius * 0.28
	var blink := 0.0 if fposmod(_time, 3.7) < 0.12 else 1.0
	for e in 4:
		var spot := eyes + forward.rotated(e * 1.57 + 0.4) * radius * (0.13 + 0.05 * (e % 2))
		var size := radius * (0.075 + 0.025 * (e % 2))
		draw_circle(spot, size + 3.0, OUTLINE)
		draw_circle(spot, size * 1.8, Color(EYE, 0.18 * blink))
		draw_circle(spot, size, EYE.darkened(0.6 - 0.6 * blink))
		draw_circle(spot - light * size * 0.35, size * 0.3, Color(1, 0.9, 0.7, blink))
	# The maw, facing forward.
	var mouth_center := at + forward * radius * 0.28
	var mouth_r := radius * lerpf(0.5, 0.62, chew)
	draw_circle(mouth_center, mouth_r + 8.0, OUTLINE)
	draw_circle(mouth_center, mouth_r + 3.0, SKIN_DARK)
	draw_circle(mouth_center, mouth_r, MOUTH)
	draw_circle(mouth_center, mouth_r * 0.6, MOUTH.darkened(0.5))
	for ring in 3:
		var ring_r := mouth_r * (0.95 - ring * 0.28)
		var teeth := 16 - ring * 5
		for k in teeth:
			var a := TAU * k / teeth + _time * (0.6 if ring % 2 == 0 else -0.9)
			var dir := Vector2.from_angle(a)
			var base := mouth_center + dir * ring_r
			var side := dir.orthogonal() * (9.0 - ring * 2.0)
			var tip := base - dir * (22.0 - ring * 6.0)
			draw_colored_polygon(PackedVector2Array([base + side, base - side, tip]), TOOTH.darkened(ring * 0.15))
	draw_circle(mouth_center, mouth_r * 0.2, Color(0, 0, 0))
	# Four hooked jaws round the maw, splaying open and curling shut.
	for j in 4:
		var dir := forward.rotated(PI / 4.0 + j * PI / 2.0)
		var side := dir.orthogonal()
		var root := mouth_center + dir * mouth_r * 0.92
		var reach := mouth_r * lerpf(0.55, 0.95, chew)
		var curl := -dir * mouth_r * lerpf(0.55, 0.05, chew)
		var jaw := PackedVector2Array([root + side * mouth_r * 0.3, root + dir * reach * 0.55 + side * mouth_r * 0.22,
				root + dir * reach + curl + side * mouth_r * 0.05, root + dir * reach * 0.5 - side * mouth_r * 0.12,
				root - side * mouth_r * 0.3])
		draw_colored_polygon(jaw, SPIKE.darkened(0.25))
		draw_polyline(PackedVector2Array([jaw[0], jaw[1], jaw[2], jaw[3], jaw[4]]), OUTLINE, 3.0)
	# Drool hanging off the bottom of the maw, and dirt it spits out.
	var low := mouth_center + Vector2(0, mouth_r * 0.9)
	for d in 2:
		var drip := 0.5 + 0.5 * sin(_time * (1.7 + d) + d * 2.0)
		var end := low + Vector2(-18.0 + d * 30.0, 30.0 + drip * 50.0)
		draw_line(low + Vector2(-12.0 + d * 26.0, 0), end, Color(0.85, 0.9, 0.7, 0.55), 4.0)
		draw_circle(end, 5.0, Color(0.85, 0.9, 0.7, 0.6))
	for k in 7:
		var life := fposmod(_time * 1.3 + k / 7.0, 1.0)
		var spread := forward.rotated((k - 3) * 0.35) * (radius * 0.6 + life * 90.0)
		var chunk := mouth_center + spread + Vector2(0, life * life * 160.0)
		var bit := 6.0 + (k % 3) * 3.0
		draw_rect(Rect2(chunk - Vector2(bit, bit) / 2.0, Vector2(bit, bit)), Color(0.45, 0.3, 0.18, 1.0 - life))
