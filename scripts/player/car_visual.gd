class_name CarVisual
extends Node2D
## Placeholder drawing of the mining car as a wasteland war rig (replace with
## sprites later): riveted scrap armour with a stripe in the machine's colour,
## a slit-windowed cab behind a roll cage, twin exhaust stacks spitting fire,
## a spiked ram and spiked wheels, and a serrated drill.
## Fits the 64x56 collision box; the drill pokes out on the facing side.
## Rare shop parts show: a longer drill (drill_reach), side drills
## (drill_width), pogo springs on the wheels, speakers on the roof.

const W := preload("res://scripts/ui/wasteland.gd")
const ARMOR := Color(0.3, 0.27, 0.24)
const ARMOR_DARK := Color(0.17, 0.15, 0.13)
const GLASS := Color(0.95, 0.55, 0.15)
const TIRE := Color(0.09, 0.09, 0.09)
const DRILL := Color(0.72, 0.74, 0.78)

var facing := 1
var drill_down := false
var drilling := false
## Accent colour (set from the machine).
var body_color := Color(0.96, 0.72, 0.15)
## Rare parts fitted (set by the player each frame).
var drill_reach := 0
var drill_width := 0
var springs := false
var speakers := false
var ejector_seats := 0  # Ejector Seat: one rocket seat per ejection left
var flamethrower := false
var turbos := false
var rotor := false   # Helicopter Wings
var roof_drill := false
var drill_up := false  # the roof drill is drilling
var drone := false     # Repair Drone
var repair_flash := 0.0  # seconds left of the drone's repair beam
var flying := false
var _rotor_angle := 0.0

var _spin := 0.0
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	repair_flash = maxf(0.0, repair_flash - delta)
	if rotor:
		_rotor_angle = fmod(_rotor_angle + delta * (40.0 if flying else 6.0), TAU)
	if drilling:
		_spin = fmod(_spin + delta * 12.0, 1.0)
		position = Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	elif position != Vector2.ZERO:
		position = Vector2.ZERO
	queue_redraw()


## Mirrors x for the facing direction (drawn facing right).
func _p(x: float, y: float) -> Vector2:
	return Vector2(x * facing, y)


func _poly(points: Array, color: Color) -> void:
	var packed := PackedVector2Array()
	for p: Vector2 in points:
		packed.append(_p(p.x, p.y))
	draw_colored_polygon(packed, color)


func _draw() -> void:
	# Exhaust stacks behind the cab, spitting fire (more while drilling).
	for i in 2:
		var x := -26.0 + i * 7.0
		draw_rect(Rect2(_p(x + 2.5, 0).x - 2.5, -40, 5, 22), W.CHROME.darkened(0.4))
		var fire := 14.0 + (12.0 if drilling else 0.0)
		W.flame(self, _p(x + 2.5, -40), 7.0, fire, _time, i * 1.7)
	# Cab with a slit window and a roll cage.
	_poly([Vector2(-28, -14), Vector2(-28, -30), Vector2(-6, -30), Vector2(2, -14)], ARMOR_DARK)
	_poly([Vector2(-24, -24), Vector2(-6, -24), Vector2(-4, -20), Vector2(-24, -20)], GLASS)
	draw_line(_p(-30, -14), _p(-26, -34), W.CHROME.darkened(0.3), 3.0)
	draw_line(_p(-26, -34), _p(-4, -34), W.CHROME.darkened(0.3), 3.0)
	draw_line(_p(-4, -34), _p(6, -14), W.CHROME.darkened(0.3), 3.0)
	# Armoured hull: bevelled scrap plates, accent stripe, rivets.
	_poly([Vector2(-31, -14), Vector2(26, -14), Vector2(31, -6), Vector2(31, 10), Vector2(-31, 10)], ARMOR)
	_poly([Vector2(-31, 3), Vector2(31, 3), Vector2(31, 10), Vector2(-31, 10)], ARMOR_DARK)
	_poly([Vector2(-31, -9), Vector2(28, -9), Vector2(30, -4), Vector2(-31, -4)], body_color)
	_poly([Vector2(6, -14), Vector2(14, -14), Vector2(10, -9), Vector2(2, -9)], ARMOR_DARK)
	for x: float in [-26.0, -12.0, 2.0, 16.0]:
		W.rivet(self, _p(x, -11), 1.6)
		W.rivet(self, _p(x + 4, 6), 1.6)
	# Small skull on the bonnet.
	var skull := _p(20, -17)
	draw_circle(skull, 4, Color(0.9, 0.86, 0.74))
	draw_rect(Rect2(skull + Vector2(-2.5, 2), Vector2(5, 3)), Color(0.9, 0.86, 0.74))
	for side: float in [-1.6, 1.6]:
		draw_circle(skull + Vector2(side, 0), 1.2, ARMOR_DARK)
	# Spiked ram low at the front (behind the drill when it points sideways).
	if drill_down:
		for k in 3:
			_poly([Vector2(31, -2 + k * 5), Vector2(31, 2 + k * 5), Vector2(38, k * 5)], W.CHROME.darkened(0.2))
	# Wheels: fat tyres with spiked hubs.
	for wx: float in [-18.0, 18.0]:
		var c := Vector2(wx, 16)
		draw_circle(c, 12, TIRE)
		for k in 8:
			var a := TAU * k / 8.0 + (_time * 4.0 if drilling else 0.0)
			draw_line(c + Vector2.from_angle(a) * 9.0, c + Vector2.from_angle(a) * 12.0, Color(0.2, 0.2, 0.2), 2.0)
		draw_circle(c, 5, W.CHROME.darkened(0.3))
		for k in 4:
			var a := TAU * k / 4.0 + _time * 0.0
			draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a - 0.4) * 4.0,
					c + Vector2.from_angle(a + 0.4) * 4.0, c + Vector2.from_angle(a) * 8.0]), W.CHROME)
	if springs:
		_draw_springs()
	if speakers:
		_draw_speakers()
	if rotor:
		_draw_rotor()
	for i in mini(ejector_seats, 2):
		_draw_ejector_seat(-38.0 - i * 9.0)
	if turbos:
		_draw_turbos()
	_draw_drill()
	if flamethrower:
		_draw_flamethrower()
	if roof_drill:
		_draw_roof_drill()
	if drone:
		_draw_drone()


## Serrated drill cone with moving spiral stripes.
func _draw_drill() -> void:
	var f := float(facing)
	var tip: Vector2
	var base_a: Vector2
	var base_b: Vector2
	if drill_down:
		base_a = Vector2(-12, 22)
		base_b = Vector2(12, 22)
		tip = Vector2(0, 48 + 20 * drill_reach)
	else:
		base_a = Vector2(31 * f, -14)
		base_b = Vector2(31 * f, 10)
		tip = Vector2((52 + 20 * drill_reach) * f, -2)
	draw_rect(Rect2(Vector2(minf(base_a.x, base_b.x) - (2 if not drill_down else 0), minf(base_a.y, base_b.y) - 2),
			(base_b - base_a).abs() + Vector2(4, 4)), ARMOR_DARK)
	# Wide Drill: a smaller cone on each side of the main one.
	if drill_width > 0:
		var across := Vector2(1, 0) if drill_down else Vector2(0, 1)
		var mid := (base_a + base_b) / 2.0
		for side: float in [-1.0, 1.0]:
			var base := mid + across * side * 26.0
			var out := (tip - mid).normalized() * (tip - mid).length() * 0.7
			draw_line(mid + across * side * 8.0, base, ARMOR_DARK, 5.0)
			draw_colored_polygon(PackedVector2Array([base - across * 7.0, base + across * 7.0, base + out]), DRILL.darkened(0.1))
			var t := fmod(_spin, 1.0)
			draw_line(base.lerp(base + out, t) - across * 6.0 * (1.0 - t), base.lerp(base + out, t) + across * 6.0 * (1.0 - t), DRILL.darkened(0.45), 2.0)
	draw_colored_polygon(PackedVector2Array([base_a, base_b, tip]), DRILL)
	# Teeth along both edges.
	for edge: Vector2 in [base_a, base_b]:
		for k in 3:
			var t0 := (k + fmod(_spin, 1.0) * 0.5) / 3.5
			var p0 := edge.lerp(tip, t0)
			var p1 := edge.lerp(tip, t0 + 0.12)
			var out := (edge - (base_a + base_b) / 2.0).normalized() * 5.0
			draw_colored_polygon(PackedVector2Array([p0, p1, p0.lerp(p1, 0.5) + out]), DRILL.darkened(0.2))
	for i in 3:
		var t := (i + _spin) / 3.0
		draw_line(base_a.lerp(tip, t), base_b.lerp(tip, t), DRILL.darkened(0.45), 2.0)


## Pogo Springs: coils between the hull and each wheel, bouncing.
func _draw_springs() -> void:
	var bounce := sin(_time * 10.0) * 1.5
	for wx: float in [-18.0, 18.0]:
		var points := PackedVector2Array()
		for k in 7:
			points.append(Vector2(wx + (5.0 if k % 2 else -5.0), 4.0 + k * 1.8 + bounce * k / 6.0))
		draw_polyline(points, Color(0.3, 1, 0.95), 2.5)


## Ejector Seat: a red rocket seat strapped to the back at x, nozzle down.
func _draw_ejector_seat(x: float) -> void:
	_poly([Vector2(x, -36), Vector2(x + 6, -36), Vector2(x + 6, -12), Vector2(x, -12)], Color(0.75, 0.12, 0.1))
	_poly([Vector2(x - 2, -14), Vector2(x + 8, -14), Vector2(x + 8, -10), Vector2(x - 2, -10)], ARMOR_DARK)
	# Yellow-black pull handle above the headrest.
	draw_line(_p(x + 1, -36), _p(x + 1, -41), W.HAZARD, 2.0)
	draw_line(_p(x + 5, -36), _p(x + 5, -41), W.HAZARD, 2.0)
	draw_line(_p(x + 1, -41), _p(x + 5, -41), W.HAZARD, 2.0)
	# Rocket nozzle with a pilot flame.
	_poly([Vector2(x, -10), Vector2(x + 6, -10), Vector2(x + 5, -6), Vector2(x + 1, -6)], W.CHROME.darkened(0.3))
	var nozzle := _p(x + 3, -6)
	draw_circle(nozzle + Vector2(0, 2), 1.5 + 0.8 * absf(sin(_time * 17.0 + x)), W.BLAZE)


## Helicopter Wings: a mast on the cab roof with two spinning rotor blades
## (seen from the side, so they shrink and grow as they turn) and a stub wing.
func _draw_rotor() -> void:
	var hub := _p(-10, -58)
	draw_line(_p(-10, -34), hub, ARMOR_DARK, 4.0)
	var reach := 44.0
	for k in 2:
		var x := cos(_rotor_angle + PI * k) * reach
		var tip := hub + Vector2(x, sin(_rotor_angle + PI * k) * 2.0)
		draw_line(hub, tip, W.CHROME.darkened(0.25), 4.0)
		draw_circle(tip, 2.5, W.HAZARD)
	if flying:
		# Motion blur disc while it screams.
		draw_line(hub - Vector2(reach, 0), hub + Vector2(reach, 0), Color(W.CHROME, 0.25), 7.0)
	draw_circle(hub, 4.0, W.RUST)
	# Stub wing along the hull with a hazard tip.
	_poly([Vector2(-20, -4), Vector2(-46, 2), Vector2(-46, 6), Vector2(-20, 2)], ARMOR)
	_poly([Vector2(-46, 2), Vector2(-40, 0.7), Vector2(-40, 4.6), Vector2(-46, 6)], W.HAZARD)


## Roof Drill: a drill cone on the bonnet pointing up (longer with Long
## Drill), spinning while it drills the ceiling.
func _draw_roof_drill() -> void:
	var spin := _spin if drill_up else 0.0
	var base_a := _p(4, -14)
	var base_b := _p(18, -14)
	var tip := _p(11, -40 - 20 * drill_reach)
	draw_rect(Rect2(Vector2(minf(base_a.x, base_b.x) - 2, -17), Vector2(18, 4)), ARMOR_DARK)
	draw_colored_polygon(PackedVector2Array([base_a, base_b, tip]), DRILL)
	for i in 3:
		var t := (i + spin) / 3.0
		draw_line(base_a.lerp(tip, t), base_b.lerp(tip, t), DRILL.darkened(0.45), 2.0)


## Repair Drone: a little quadcopter circling the car with a blinking light;
## a green beam to the car while it repairs.
func _draw_drone() -> void:
	var a := _time * 2.4
	var at := Vector2(cos(a) * 50.0, -18.0 + sin(a) * 14.0 - 30.0)
	if repair_flash > 0.0:
		draw_line(at, Vector2(0, -4), Color(0.4, 1, 0.5, repair_flash * 4.0), 3.0)
		draw_circle(Vector2(0, -4), 10.0 * repair_flash * 4.0, Color(0.4, 1, 0.5, 0.35))
	for side: float in [-1.0, 1.0]:
		var arm := at + Vector2(side * 9.0, -3.0)
		draw_line(at, arm, ARMOR_DARK, 2.0)
		var blade := 6.0 * absf(sin(_time * 50.0 + side))
		draw_line(arm - Vector2(blade, 0), arm + Vector2(blade, 0), W.CHROME, 1.5)
	draw_circle(at, 5.0, W.RUST)
	draw_circle(at + Vector2(0, 1), 2.0, Color(0.4, 1, 0.5) if fmod(_time, 0.8) < 0.4 else ARMOR_DARK)


## Twin-Turbo Drill: two turbo snails on the drill housing, spinning.
func _draw_turbos() -> void:
	var centers: Array = [Vector2(-8, 26), Vector2(8, 26)] if drill_down else [Vector2(24, -19), Vector2(24, 15)]
	for c: Vector2 in centers:
		var p := _p(c.x, c.y)
		draw_circle(p, 6.5, W.CHROME.darkened(0.15))
		draw_arc(p, 6.5, 0, TAU, 16, ARMOR_DARK, 1.5)
		for k in 3:
			var a := TAU * k / 3.0 + _time * (30.0 if drilling else 6.0)
			draw_line(p, p + Vector2.from_angle(a) * 5.0, ARMOR_DARK, 1.5)
		draw_circle(p, 1.6, W.BLAZE)


## Flamethrower Drill: a nozzle beside the drill blasting fire along it.
func _draw_flamethrower() -> void:
	var length := 30.0 if drilling else 9.0
	if drill_down:
		var base := _p(-14, 22)
		draw_rect(Rect2(base - Vector2(3, 4), Vector2(6, 6)), ARMOR_DARK)
		draw_set_transform(base, PI, Vector2.ONE)
	else:
		var base := _p(31, 12)
		draw_rect(Rect2(base - Vector2(3, 3), Vector2(6, 6)), ARMOR_DARK)
		draw_set_transform(base, PI / 2.0 * facing, Vector2.ONE)
	W.flame(self, Vector2.ZERO, 8.0, length, _time, 2.3)
	draw_set_transform(Vector2.ZERO)


## Doom Speakers: a speaker stack on the roof blasting sound rings.
func _draw_speakers() -> void:
	var box := Rect2(_p(-2, 0).x - (14 if facing > 0 else 0), -50, 14, 16)
	draw_rect(box, ARMOR_DARK)
	var c := box.get_center()
	var thump := 1.0 + 0.15 * absf(sin(_time * 12.0))
	draw_circle(c, 5.0 * thump, W.CHROME.darkened(0.3))
	draw_circle(c, 2.0, ARMOR_DARK)
	for i in 3:
		var r := fposmod(_time * 40.0 + i * 10.0, 30.0)
		draw_arc(c, 8.0 + r, -PI * 0.75, -PI * 0.25, 10, Color(W.NEON, 1.0 - r / 30.0), 2.0)
