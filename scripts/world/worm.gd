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
const BODY_LENGTH := 24
## How fast the drawn worm slides along its path, in cells per second.
const GLIDE_SPEED := 10.0
## Drawn lag (cells) beyond which the animation catches up faster.
const MAX_LAG := 6.0
## Sun-bleached, leathery sandworm hide (dusty ochre-grey, darker than the
## dirt's orange), lit from the upper left: base, groove shadow, ridge
## highlight, outline; the maw's gums and needle teeth.
const SKIN := Color(0.5, 0.43, 0.36)
const SKIN_DARK := Color(0.27, 0.21, 0.17)
const SKIN_LIGHT := Color(0.78, 0.69, 0.56)
const OUTLINE := Color(0.08, 0.06, 0.05)
const MOUTH := Color(0.16, 0.04, 0.04)
const GUM := Color(0.45, 0.16, 0.14)
const TOOTH := Color(0.93, 0.9, 0.82)
## The light comes from here (ridges catch it on this side).
const LIGHT := Vector2(-0.3, -1.0)
## Back armour: bone spikes and bolted, cracked scrap plates.
const SPIKE := Color(0.9, 0.85, 0.72)
const PLATE := Color(0.36, 0.31, 0.28)
const RUST := Color(0.5, 0.25, 0.12)
## Body samples per cell along the path (a smooth tube).
const SAMPLES_PER_CELL := 4
## Cells over which the neck eases from the head's centre onto the path.
const NECK_CELLS := 3
## The drawn head's size against its 5-cell bite.
const HEAD_SCALE := 0.85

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
	var smooth: Array[Vector2] = []
	for k in count:
		var sum := Vector2.ZERO
		var n := 0
		for j in range(maxi(0, k - 8), mini(count, k + 9)):
			sum += raw[j]
			n += 1
		smooth.append(raw[k].lerp(sum / n, minf(1.0, k / 4.0)))
	# The neck leaves the head from its centre, straight toward where the
	# body goes, and eases onto the path over NECK_CELLS (so the head never
	# sits off the body when it has just turned).
	var neck := mini(count - 1, NECK_CELLS * SAMPLES_PER_CELL)
	var centers: Array[Vector2] = []
	var radii: Array[float] = []
	for k in count:
		if k < neck:
			var f := float(k) / neck
			centers.append(raw[0].lerp(smooth[neck], f).lerp(smooth[k], f * f))
		else:
			centers.append(smooth[k])
		var along := float(k) / (count - 1)
		var pulse := 1.0 + 0.06 * sin(along * 14.0 - _time * 5.0)
		radii.append(radius * HEAD_SCALE * lerpf(0.92, 0.45, along * along) * pulse)  # thick most of the way, slim near the tail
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
	# Hide: at every joint a deep groove with a lit ridge in front of it;
	# on the back of each segment a bolted, cracked scrap plate with a hooked
	# bone spike; cracks and sand grit over the hide.
	for seg in range(BODY_LENGTH + 1, 0, -1):
		var k := mini(count - 1, seg * SAMPLES_PER_CELL)
		var c := centers[k]
		var r := radii[k]
		var n := normals[k]
		var t := tangents[k]
		var bow := -t * r * 0.2
		draw_polyline(PackedVector2Array([c + n * r * 0.98, c + bow, c - n * r * 0.98]), SKIN_DARK.darkened(0.3), 8.0)
		var lip := t * 8.0
		draw_polyline(PackedVector2Array([c + n * r * 0.96 + lip, c + bow + lip, c - n * r * 0.96 + lip]), Color(SKIN_LIGHT, 0.55), 4.0)
		# Cracks across the hide between joints.
		for w in 3:
			var kw := mini(count - 1, k - 1 - w)
			var cw := centers[kw]
			var rw := radii[kw]
			var nw := normals[kw]
			var tw := tangents[kw]
			var off := 0.2 + 0.15 * ((w * 7 + seg) % 4)
			var jag := tw * rw * 0.05 * (1.0 if (seg + w) % 2 == 0 else -1.0)
			draw_polyline(PackedVector2Array([cw - nw * rw * 0.95, cw - nw * rw * (0.95 - off) + jag, cw - nw * rw * (0.95 - off * 1.6)]), Color(SKIN_DARK, 0.55), 2.5)
		for g in 6:
			var kg := mini(count - 1, k - (g % SAMPLES_PER_CELL))
			var side := float((seg * 13 + g * 7) % 17) / 8.5 - 1.0
			draw_circle(centers[kg] + normals[kg] * radii[kg] * side * 0.85, 2.5 + (g % 2), Color(SKIN_LIGHT if g % 2 == 0 else SKIN_DARK, 0.5))
		if seg > BODY_LENGTH:
			continue
		var mid := mini(count - 1, k + (SAMPLES_PER_CELL >> 1))
		var pc := centers[mid]
		var pr := radii[mid]
		var pn := normals[mid]
		var pt := tangents[mid]
		# Spikes first, so the plate's edge covers their roots: a big hooked
		# one on the back, a smaller one at the joint, and one under the belly.
		_spike(pc + pn * pr * 0.85, pn, -pt, pr * 0.55, pr * 0.15)
		_spike(c + n * r * 0.9, n.rotated(0.35 * (1.0 if n.dot(t.orthogonal()) > 0.0 else -1.0)), -t, r * 0.32, r * 0.09)
		_spike(pc - pn * pr * 0.9, -pn, -pt, pr * 0.3, pr * 0.1)
		# A few random little spikes poking out of the hide (each segment its own).
		for x in 1 + (seg * 7) % 3:
			var hash_x := (seg * 31 + x * 57) % 100
			var ks := mini(count - 1, k + (seg + x * 3) % SAMPLES_PER_CELL)
			var across := float(hash_x) / 100.0 * 1.3 - 0.75
			var out := normals[ks] if across >= 0.0 else -normals[ks]
			var at := centers[ks] + normals[ks] * radii[ks] * across
			_spike(at, out.rotated((float((hash_x * 3) % 7) - 3.0) * 0.12), -tangents[ks], radii[ks] * (0.12 + 0.02 * (hash_x % 4)), radii[ks] * 0.045)
		var plate := PackedVector2Array([pc + pn * pr * 0.42 + pt * pr * 0.3, pc + pn * pr * 0.42 - pt * pr * 0.3,
				pc + pn * pr * 1.0 - pt * pr * 0.24, pc + pn * pr * 1.0 + pt * pr * 0.24])
		draw_colored_polygon(plate, PLATE if seg % 3 != 0 else RUST)
		draw_polyline(PackedVector2Array([plate[0], plate[1], plate[2], plate[3], plate[0]]), OUTLINE, 3.0)
		draw_line(plate[3], plate[0], Color(1, 1, 1, 0.18), 2.0)
		draw_line(plate[0].lerp(plate[3], 0.4), plate[1].lerp(plate[2], 0.6), Color(OUTLINE, 0.6), 2.0)
		for corner in 4:
			draw_circle(plate[corner].lerp(pc + pn * pr * 0.71, 0.22), 3.2, PLATE.lightened(0.45))
	# A blunt, wrinkled tail end.
	var tail := centers[count - 1]
	draw_circle(tail - tangents[count - 1] * radii[count - 1] * 0.5, radii[count - 1] * 0.62, SKIN.darkened(0.1))
	_draw_head(centers[0], tangents[0], normals[0], radius * HEAD_SCALE)


## A hooked bone spike rooted at `root`, pointing along `out`, its tip
## swept toward `back`, `length` long and `half_width` wide at the root.
func _spike(root: Vector2, out: Vector2, back: Vector2, length: float, half_width: float) -> void:
	var side := out.orthogonal() * half_width
	var spike := PackedVector2Array([root + side, root - side, root + out * length + back * length * 0.6])
	draw_colored_polygon(spike, SPIKE)
	draw_polyline(PackedVector2Array([spike[0], spike[2], spike[1]]), OUTLINE, 3.0)
	draw_line(spike[2], spike[2].lerp(root, 0.3), SPIKE.darkened(0.6), 4.0)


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


## The head: no eyes, all maw. A thick, cracked lip ring; inside, circular
## mouths one inside the next, each a ring of gum bristling with needle
## teeth pointing in toward the black throat, turning against each other
## and squeezing in a wave down the throat. It spits out dirt.
func _draw_head(at: Vector2, forward: Vector2, light: Vector2, radius: float) -> void:
	# Small spikes all round the rim, roots hidden under the head.
	for k in 22:
		var dir := Vector2.from_angle(TAU * k / 22.0 + 0.07)
		var long := 0.16 + 0.06 * float((k * 5) % 3)
		_spike(at + dir * radius * 0.92, dir, Vector2.ZERO, radius * long, radius * 0.05)
	draw_circle(at, radius + 7.0, OUTLINE)
	draw_circle(at, radius, SKIN.lerp(SKIN_DARK, 0.4))
	draw_circle(at + light * radius * 0.06, radius * 0.93, SKIN)
	# The lip: radial ridges all round the rim.
	for k in 40:
		var dir := Vector2.from_angle(TAU * k / 40.0)
		var lit := 0.5 + 0.5 * dir.dot(light.normalized())
		draw_line(at + dir * radius * 0.8, at + dir * radius * 0.97, SKIN_DARK.lerp(SKIN_LIGHT, lit * 0.6), 5.0)
	# The throat, then the mouths, outermost first.
	var throat := radius * 0.78
	draw_circle(at, throat + 5.0, OUTLINE)
	draw_circle(at, throat, MOUTH)
	var rings := 5
	for ring in rings:
		var depth := float(ring) / rings
		var squeeze := 1.0 + 0.06 * sin(_time * 4.0 - ring * 1.1)
		var rr := throat * (1.0 - depth * 0.82) * squeeze
		var gum := GUM.darkened(depth * 0.55)
		draw_arc(at, rr, 0.0, TAU, 48, OUTLINE, maxf(5.0, 13.0 - ring * 2.0))
		draw_arc(at, rr, 0.0, TAU, 48, gum, maxf(3.0, 10.0 - ring * 1.8))
		var teeth := 44 - ring * 6
		var spin := _time * (0.25 + ring * 0.1) * (1.0 if ring % 2 == 0 else -1.0)
		var reach := rr * (0.5 - depth * 0.12)
		for k in teeth:
			var dir := Vector2.from_angle(TAU * k / teeth + spin)
			var root := at + dir * rr
			var side := dir.orthogonal() * maxf(1.5, 3.5 - ring * 0.4)
			var tip := root - dir * reach * (0.85 + 0.15 * (k % 3)) + dir.orthogonal() * reach * 0.12
			draw_colored_polygon(PackedVector2Array([root + side, root - side, tip]), TOOTH.darkened(depth * 0.65))
	draw_circle(at, throat * 0.1, Color(0, 0, 0))
	# The dirt it spits out.
	for k in 7:
		var life := fposmod(_time * 1.3 + k / 7.0, 1.0)
		var spread := forward.rotated((k - 3) * 0.35) * (radius * 0.9 + life * 90.0)
		var chunk := at + spread + Vector2(0, life * life * 160.0)
		var bit := 6.0 + (k % 3) * 3.0
		draw_rect(Rect2(chunk - Vector2(bit, bit) / 2.0, Vector2(bit, bit)), Color(0.45, 0.3, 0.18, 1.0 - life))
