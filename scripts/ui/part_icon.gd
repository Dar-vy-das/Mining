class_name PartIcon
extends Control
## A car part's picture for its shop row (placeholder art drawn in code): a
## scrap plate framed in the part's rarity colour with the part drawn on it,
## gently animated (drills turn, rotors spin, flames flicker). Each part id has
## its own drawing in _draw_part; an unknown id gets a plain gear.

const W := preload("res://scripts/ui/wasteland.gd")
const SIZE := 84.0
const OUTLINE := Color(0.06, 0.04, 0.03)
const STEEL := Color(0.62, 0.64, 0.68)
const DRILL := Color(0.78, 0.8, 0.84)
const GOLD := Color(1.0, 0.8, 0.2)
const STONE := Color(0.46, 0.45, 0.46)
const TYRE := Color(0.12, 0.11, 0.11)

var data: UpgradeData
var _time := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))
	var frame := data.rarity_color() if data and data.is_rare() else (data.color.darkened(0.2) if data else STEEL)
	draw_rect(rect, Color(0.09, 0.07, 0.06))
	draw_rect(rect.grow(-3), Color(0.14, 0.11, 0.09))
	draw_rect(rect, frame, false, 4.0 if data and data.is_legendary() else 3.0)
	for corner: Vector2 in [Vector2(8, 8), Vector2(SIZE - 8, 8), Vector2(8, SIZE - 8), Vector2(SIZE - 8, SIZE - 8)]:
		W.rivet(self, corner, 2.2)
	draw_set_transform(rect.get_center())
	_draw_part(data.id if data else &"")
	draw_set_transform(Vector2.ZERO)


func _draw_part(id: StringName) -> void:
	var spin := fmod(_time * 2.0, 1.0)
	match id:
		&"drill_power":
			_drill(Vector2(-22, 0), 0.0, 40.0, 26.0, spin)
			_plus(Vector2(18, -18), W.FIRE)
		&"hull":
			var shield := [Vector2(-22, -24), Vector2(22, -24), Vector2(22, 4), Vector2(0, 26), Vector2(-22, 4)]
			_poly(shield, STEEL.darkened(0.15))
			_poly([Vector2(-14, -16), Vector2(14, -16), Vector2(14, 2), Vector2(0, 16), Vector2(-14, 2)], STEEL.darkened(0.35))
			for p: Vector2 in [Vector2(-16, -18), Vector2(16, -18), Vector2(-16, 0), Vector2(16, 0)]:
				W.rivet(self, p, 2.5)
		&"magnet":
			_magnet(Vector2(-6, -4), 1.0)
			_nugget(Vector2(18, 18 - absf(sin(_time * 3.0)) * 6.0), 6.0, Color(0.85, 0.5, 0.3))
		&"cargo_rack":
			_crate(Rect2(-24, 2, 24, 22))
			_crate(Rect2(2, 2, 24, 22))
			_crate(Rect2(-12, -22, 24, 22))
		&"gold_sniffer":
			draw_circle(Vector2(-6, 0), 16, Color(0.75, 0.55, 0.45))
			draw_circle(Vector2(-6, 0), 16, OUTLINE, false, 2.0)
			draw_circle(Vector2(-11, -2), 3.5, OUTLINE)
			draw_circle(Vector2(-1, -2), 3.5, OUTLINE)
			_sniff_lines(Vector2(14, -2))
			_nugget(Vector2(22, 16), 6.0, GOLD)
		&"gas_radar":
			draw_arc(Vector2(-4, 4), 20, PI * 1.1, PI * 1.9, 12, STEEL, 6)
			draw_line(Vector2(-4, 4), Vector2(-4, 26), STEEL.darkened(0.3), 4)
			for i in 3:
				var r := 8.0 + fmod(_time * 20.0 + i * 8.0, 24.0)
				draw_arc(Vector2(-4, 4), r, -PI * 0.35, -PI * 0.05, 8, Color(W.FIRE, 1.0 - r / 32.0), 2.5)
			_arrow(Vector2(16, -14), Vector2(1, -1), W.FIRE)
		&"shop_compass":
			draw_circle(Vector2.ZERO, 24, Color(0.72, 0.55, 0.25))
			draw_circle(Vector2.ZERO, 19, Color(0.92, 0.88, 0.76))
			var needle := Vector2.from_angle(-PI * 0.3 + sin(_time * 2.0) * 0.25)
			_poly([needle * 16, needle.orthogonal() * 4, -needle * 10, -needle.orthogonal() * 4], Color(1, 0.3, 0.65))
			draw_circle(Vector2.ZERO, 3, OUTLINE)
		&"gold_pick":
			# A pick swinging into a gold nugget, which cracks and sparks.
			var swing := absf(sin(_time * 3.0))
			var hit := swing > 0.9
			_nugget(Vector2(12, 14), 11, GOLD)
			if hit:
				_crack(Vector2(8, 6), [Vector2(13, 13), Vector2(10, 19), Vector2(15, 24)])
				for i in 4:
					draw_line(Vector2(6, 4), Vector2(6, 4) + Vector2.from_angle(-PI * 0.2 - i * 0.5) * 12, W.BLAZE, 2)
			draw_set_transform(Vector2(SIZE, SIZE) / 2.0 + Vector2(-14, 6), -0.9 + swing * 0.9)
			draw_line(Vector2.ZERO, Vector2(0, -30), OUTLINE, 7)
			draw_line(Vector2.ZERO, Vector2(0, -30), Color(0.5, 0.33, 0.18), 4)
			_poly([Vector2(-6, -34), Vector2(24, -30), Vector2(26, -26), Vector2(-2, -26), Vector2(-20, -24), Vector2(-24, -30)], GOLD)
			draw_set_transform(Vector2(SIZE, SIZE) / 2.0)
		&"long_drill":
			_drill(Vector2(-28, 0), 0.0, 58.0, 22.0, spin)
		&"wide_drill":
			for y: float in [-20.0, 0.0, 20.0]:
				_drill(Vector2(-20, y), 0.0, 38.0, 16.0, spin)
		&"bedrock_breaker":
			draw_rect(Rect2(8, -26, 22, 52), Color(0.12, 0.12, 0.15))
			_drill(Vector2(-28, 0), 0.0, 38.0, 22.0, spin)
			draw_circle(Vector2(10, 0), 6 + absf(sin(_time * 8.0)) * 3, Color(0.5, 0.9, 1.0, 0.8))
		&"fault_line":
			draw_rect(Rect2(-26, -26, 52, 52), Color(0.55, 0.38, 0.22))
			_crack(Vector2(-4, -26), [Vector2(4, -12), Vector2(-6, 0), Vector2(6, 12), Vector2(-2, 26)])
			_crack(Vector2(-6, 0), [Vector2(-18, 6), Vector2(-26, 2)])
			_crack(Vector2(6, 12), [Vector2(18, 8), Vector2(26, 14)])
		&"rebound_hammer":
			var swing := sin(_time * 4.0) * 0.4
			draw_set_transform(Vector2(SIZE, SIZE) / 2.0 + Vector2(0, 12), swing)
			draw_line(Vector2.ZERO, Vector2(0, -26), Color(0.5, 0.35, 0.2), 5)
			draw_rect(Rect2(-14, -36, 28, 12), STEEL)
			draw_set_transform(Vector2(SIZE, SIZE) / 2.0)
			for i in 4:
				draw_circle(Vector2(-15 + i * 10, 26), 3.5, W.FIRE if i == 3 else STEEL.darkened(0.3))
		&"deep_bore":
			_drill(Vector2(0, -26), PI / 2.0, 38.0, 22.0, spin)
			for i in 3:
				var y := 14.0 + i * 6.0
				draw_polyline(PackedVector2Array([Vector2(-20, y - 4), Vector2(-14, y), Vector2(-20, y + 4)]), Color(0.5, 0.85, 1), 2.5)
		&"gold_rush":
			_nugget(Vector2(-6, 6), 16.0, GOLD)
			_bolt([Vector2(16, -26), Vector2(8, -8), Vector2(18, -8), Vector2(6, 14)], W.BLAZE)
		&"ore_bit":
			draw_rect(Rect2(6, -20, 24, 40), STONE)
			for p: Vector2 in [Vector2(12, -12), Vector2(20, 2), Vector2(11, 8)]:
				draw_rect(Rect2(p, Vector2(7, 7)), Color(0.85, 0.5, 0.3))
			_drill(Vector2(-28, 0), 0.0, 36.0, 20.0, spin)
		&"rock_teeth":
			draw_rect(Rect2(-26, -6, 52, 30), STONE)
			var teeth := PackedVector2Array([Vector2(-26, -6)])
			for i in 7:
				teeth.append(Vector2(-22 + i * 7.5, -20))
				teeth.append(Vector2(-18 + i * 7.5, -6))
			_poly(Array(teeth), DRILL)
		&"gold_burner":
			W.flame(self, Vector2(0, 8), 30.0, 34.0, _time, 1.0)
			_nugget(Vector2(0, 14), 11.0, GOLD)
		&"helicopter_wings":
			_rotor(Vector2(0, -10), 30.0)
			draw_line(Vector2(0, -10), Vector2(0, 18), STEEL.darkened(0.3), 5)
			draw_rect(Rect2(-16, 14, 32, 10), W.RUST)
		&"rotor_saw":
			_rotor(Vector2(0, 0), 20.0)
			for side: float in [-1.0, 1.0]:
				_saw(Vector2(side * 22, 0), 9.0)
		&"pogo_stomp":
			draw_rect(Rect2(-18, -28, 36, 8), STEEL)
			_spring(Vector2(0, -20), Vector2(0, 10 + sin(_time * 6.0) * 4.0), 5)
			draw_rect(Rect2(-22, 12 + sin(_time * 6.0) * 4.0, 44, 8), W.HAZARD)
			for x: float in [-26.0, 26.0]:
				_arrow(Vector2(x, 22), Vector2.DOWN, W.FIRE)
		&"lookout_rotor":
			_rotor(Vector2(0, -20), 24.0)
			draw_circle(Vector2(-10, 8), 11, OUTLINE)
			draw_circle(Vector2(10, 8), 11, OUTLINE)
			draw_circle(Vector2(-10, 8), 7, Color(0.4, 0.75, 1.0))
			draw_circle(Vector2(10, 8), 7, Color(0.4, 0.75, 1.0))
		&"skyhook_magnet":
			_rotor(Vector2(0, -24), 24.0)
			draw_line(Vector2(0, -24), Vector2(0, -6), STEEL, 2)
			_magnet(Vector2(0, 8), 0.7)
		&"long_blades":
			_rotor(Vector2(0, 0), 36.0)
		&"spring_coil":
			_spring(Vector2(0, -26), Vector2(0, 26), 7)
		&"saw_teeth":
			_saw(Vector2.ZERO, 22.0)
		&"gold_lift":
			_rotor(Vector2(0, -22), 22.0)
			_nugget(Vector2(-6, 14), 10.0, GOLD)
			_arrow(Vector2(18, 6), Vector2.UP, W.FIRE)
		&"lean_mixture":
			_poly([Vector2(0, -26), Vector2(16, 6), Vector2(0, 22), Vector2(-16, 6)], W.FIRE)
			draw_circle(Vector2(0, 8), 14, W.FIRE)
			draw_line(Vector2(-8, 8), Vector2(8, 8), OUTLINE, 4)
		&"spiked_wheels":
			_wheel(Vector2.ZERO, 20.0, true)
		&"battering_ram":
			draw_rect(Rect2(-28, -6, 30, 12), W.RUST)
			_poly([Vector2(2, -24), Vector2(14, -24), Vector2(14, 24), Vector2(2, 24)], STEEL)
			for y: float in [-16.0, 0.0, 16.0]:
				_poly([Vector2(14, y - 5), Vector2(26, y), Vector2(14, y + 5)], DRILL)
		&"wide_plough":
			_poly([Vector2(-28, 20), Vector2(28, 20), Vector2(20, -6), Vector2(-20, -6)], STEEL.darkened(0.1))
			for x in range(-24, 26, 8):
				_poly([Vector2(x - 3, 20), Vector2(x + 3, 20), Vector2(x, 28)], DRILL)
			draw_rect(Rect2(-4, -24, 8, 18), W.RUST)
		&"scrap_trailer":
			draw_rect(Rect2(-24, -14, 40, 22), W.RUST)
			draw_rect(Rect2(-24, -14, 40, 22), W.RUST_DARK, false, 2)
			draw_line(Vector2(16, 0), Vector2(28, 0), STEEL, 3)
			_wheel(Vector2(-14, 14), 8.0, false)
			_wheel(Vector2(6, 14), 8.0, false)
			_nugget(Vector2(-8, -18), 5.0, GOLD)
		&"gold_grinder":
			_wheel(Vector2(-6, -4), 18.0, true)
			_nugget(Vector2(14, 18), 8.0, GOLD)
			for i in 4:
				var a := -PI * 0.2 + i * 0.3 + sin(_time * 9.0 + i) * 0.1
				draw_line(Vector2(10, 10) + Vector2.from_angle(a) * 6, Vector2(10, 10) + Vector2.from_angle(a) * 16, W.BLAZE, 2)
		&"road_fury":
			_wheel(Vector2(8, 4), 18.0, true)
			for i in 3:
				var y := -10.0 + i * 10.0
				draw_line(Vector2(-28, y), Vector2(-14 - i * 2, y), W.FIRE, 3)
			W.flame(self, Vector2(8, -14), 16.0, 18.0, _time, 2.0)
		&"gold_odometer":
			draw_circle(Vector2(0, -4), 22, OUTLINE)
			draw_circle(Vector2(0, -4), 19, Color(0.92, 0.88, 0.76))
			draw_line(Vector2(0, -4), Vector2(0, -4) + Vector2.from_angle(PI + fmod(_time, 2.0) / 2.0 * PI) * 15, W.BLOOD, 3)
			_nugget(Vector2(18, 20), 7.0, GOLD)
		&"side_bit":
			_drill(Vector2(-10, 0), 0.0, 36.0, 20.0, spin)
			_arrow(Vector2(-22, -16), Vector2.LEFT, W.FIRE)
			_arrow(Vector2(22, -16), Vector2.RIGHT, W.FIRE)
		&"gold_tread":
			_wheel(Vector2(-4, 0), 22.0, false)
			for i in 8:
				var a := TAU * i / 8.0 + _time
				draw_circle(Vector2(-4, 0) + Vector2.from_angle(a) * 20.0, 3.5, GOLD)
			draw_string(W.title_font(), Vector2(10, 30), "10", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
		&"gold_ballast":
			_poly([Vector2(-18, -14), Vector2(18, -14), Vector2(24, 22), Vector2(-24, 22)], STONE.darkened(0.3))
			draw_rect(Rect2(-6, -24, 12, 10), STONE.darkened(0.3), false, 3)
			_nugget(Vector2(0, 6), 10.0, GOLD)
		_:
			_gear(Vector2.ZERO, 22.0)


# --- Pieces ---

func _poly(points: Array, color: Color) -> void:
	var packed := PackedVector2Array(points)
	draw_colored_polygon(packed, color)
	packed.append(packed[0])
	draw_polyline(packed, OUTLINE, 2.0)


## A drill cone from `base` along `angle`, `length` long and `width` at the
## base, with stripes running to the tip as it turns.
func _drill(base: Vector2, angle: float, length: float, width: float, spin: float) -> void:
	var dir := Vector2.from_angle(angle)
	var side := dir.orthogonal() * width / 2.0
	var tip := base + dir * length
	draw_circle(base - dir * 3.0, width * 0.32, W.RUST)  # housing
	_poly([base + side, tip, base - side], DRILL)
	for i in 3:
		var t := (i + spin) / 3.0
		draw_line((base + side).lerp(tip, t), (base - side).lerp(tip, t), DRILL.darkened(0.45), 2.0)


func _nugget(at: Vector2, r: float, color: Color) -> void:
	_poly([at + Vector2(-r, -r * 0.2), at + Vector2(-r * 0.4, -r), at + Vector2(r * 0.6, -r * 0.7), at + Vector2(r, r * 0.2),
			at + Vector2(r * 0.3, r * 0.9), at + Vector2(-r * 0.7, r * 0.7)], color)
	draw_circle(at + Vector2(-r * 0.25, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.6))


func _plus(at: Vector2, color: Color) -> void:
	draw_rect(Rect2(at - Vector2(9, 3), Vector2(18, 6)), color)
	draw_rect(Rect2(at - Vector2(3, 9), Vector2(6, 18)), color)


func _arrow(at: Vector2, dir: Vector2, color: Color) -> void:
	var d := dir.normalized()
	var s := d.orthogonal()
	_poly([at + d * 8.0, at + s * 6.0, at + s * 2.5, at - d * 7.0 + s * 2.5, at - d * 7.0 - s * 2.5, at - s * 2.5, at - s * 6.0], color)


func _magnet(at: Vector2, s: float) -> void:
	draw_arc(at, 16 * s, PI, TAU, 12, OUTLINE, 14 * s)
	draw_arc(at, 16 * s, PI, TAU, 12, W.BLOOD, 10 * s)
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(at + Vector2(side * 16 * s - 5 * s, 0), Vector2(10 * s, 14 * s)), W.BLOOD)
		draw_rect(Rect2(at + Vector2(side * 16 * s - 5 * s, 10 * s), Vector2(10 * s, 6 * s)), STEEL)


func _crate(r: Rect2) -> void:
	draw_rect(r, Color(0.55, 0.38, 0.2))
	draw_rect(r, OUTLINE, false, 2)
	draw_line(r.position, r.end, Color(0.4, 0.26, 0.12), 2)


func _sniff_lines(at: Vector2) -> void:
	for i in 3:
		var phase := fmod(_time * 1.5 + i / 3.0, 1.0)
		draw_arc(at + Vector2(phase * 6.0, 0), 4.0 + i * 3.0, -0.8, 0.8, 6, Color(0.9, 0.85, 0.7, 1.0 - phase), 2)


func _crack(from: Vector2, points: Array) -> void:
	var line := PackedVector2Array([from])
	for p: Vector2 in points:
		line.append(p)
	draw_polyline(line, OUTLINE, 3.0)


func _bolt(points: Array, color: Color) -> void:
	draw_polyline(PackedVector2Array(points), OUTLINE, 6.0)
	draw_polyline(PackedVector2Array(points), color, 3.0)


## Two rotor blades seen from the side (they shrink and grow as they turn).
func _rotor(hub: Vector2, reach: float) -> void:
	var blade := cos(_time * 12.0) * reach
	draw_line(hub + Vector2(-blade, 0), hub + Vector2(blade, 0), OUTLINE, 6)
	draw_line(hub + Vector2(-blade, 0), hub + Vector2(blade, 0), STEEL, 3.5)
	draw_circle(hub, 4, W.RUST)


func _saw(at: Vector2, r: float) -> void:
	var teeth := []
	for i in 16:
		var a := _time * 6.0 + TAU * i / 16.0
		teeth.append(at + Vector2.from_angle(a) * (r + (r * 0.25 if i % 2 == 0 else 0.0)))
	_poly(teeth, DRILL)
	draw_circle(at, r * 0.35, OUTLINE)


func _spring(top: Vector2, bottom: Vector2, coils: int) -> void:
	var line := PackedVector2Array()
	for i in coils * 2 + 1:
		var t := float(i) / (coils * 2)
		line.append(top.lerp(bottom, t) + Vector2(12.0 if i % 2 == 0 else -12.0, 0) * (0.0 if i == 0 or i == coils * 2 else 1.0))
	draw_polyline(line, OUTLINE, 6)
	draw_polyline(line, STEEL, 3.5)


func _wheel(at: Vector2, r: float, spiked: bool) -> void:
	if spiked:
		for i in 10:
			var a := _time * 3.0 + TAU * i / 10.0
			var out := Vector2.from_angle(a)
			_poly([at + out.rotated(0.18) * r, at + out * (r + 8.0), at + out.rotated(-0.18) * r], DRILL)
	draw_circle(at, r, OUTLINE)
	draw_circle(at, r - 2, TYRE)
	draw_circle(at, r * 0.45, STEEL.darkened(0.2))
	draw_circle(at, r * 0.15, OUTLINE)


func _gear(at: Vector2, r: float) -> void:
	var points := []
	for i in 24:
		var a := _time + TAU * i / 24.0
		points.append(at + Vector2.from_angle(a) * (r if (i / 2) % 2 == 0 else r * 0.78))
	_poly(points, STEEL)
	draw_circle(at, r * 0.3, OUTLINE)
