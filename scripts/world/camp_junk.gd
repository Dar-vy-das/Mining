class_name CampJunk
extends RefCounted
## Crazy wasteland junk shared by the NPC camps and the shops, on top of each
## camp's own props: floor junk (ground: a burning car wreck, a thumping
## speaker stack, a flame totem of welded exhaust pipes, a skull pile with
## glowing eyes, a rusty rocket fizzing on its stand, a tattered skull flag,
## a stack of old TVs flickering static) and roof junk hanging from the cave
## roof (roof: a swinging chain and hook, a tyre on a rope, bunting, a caged
## bulb, a dangling skull, hubcap chimes). Each camp kind picks its floor
## junk (NpcCamps._junk); roof junk is picked per column.

const W := preload("res://scripts/ui/wasteland.gd")
enum Floor { WRECK, SPEAKERS, FLAME_TOTEM, SKULL_PILE, ROCKET, FLAG, TVS }
enum Roof { CHAIN, TYRE, BUNTING, CAGED_BULB, SKULL, HUBCAPS }
const BONE := Color(0.9, 0.86, 0.74)
const PAINT: Array[Color] = [Color(1, 0.3, 0.2), Color(1, 0.85, 0.2), Color(0.3, 1, 0.5), Color(0.3, 0.8, 1), Color(1, 0.35, 0.85)]


## Floor junk `kind` standing on `base` (a column's floor) in a column
## `height` cells tall.
static func ground(item: CanvasItem, kind: int, base: Vector2, height: int, t: float, accent: Color) -> void:
	match kind:
		Floor.WRECK:
			_wreck(item, base, t)
		Floor.SPEAKERS:
			_speakers(item, base, height, t, accent)
		Floor.FLAME_TOTEM:
			_flame_totem(item, base, height, t)
		Floor.SKULL_PILE:
			_skull_pile(item, base, t, accent)
		Floor.ROCKET:
			_rocket(item, base, height, t)
		Floor.FLAG:
			_flag(item, base, height, t, accent)
		Floor.TVS:
			_tvs(item, base, height, t, accent)


## Roof junk `kind` hanging from `top` (the roof over a column).
static func roof(item: CanvasItem, kind: int, top: Vector2, t: float, accent: Color) -> void:
	var swing := sin(t * 1.7) * 0.25
	match kind:
		Roof.CHAIN:
			var end := top + Vector2.from_angle(PI / 2.0 + swing) * 44.0
			for i in 7:
				item.draw_circle(top.lerp(end, i / 6.0), 2.6, W.CHROME.darkened(0.45))
			item.draw_arc(end + Vector2(0, 6), 7.0, -0.3, PI + 0.6, 8, W.CHROME.darkened(0.2), 3.0)
		Roof.TYRE:
			var end := top + Vector2.from_angle(PI / 2.0 + swing * 0.6) * 30.0
			item.draw_line(top, end, Color(0.35, 0.28, 0.18), 2.0)
			item.draw_circle(end + Vector2(0, 15), 16, Color(0.08, 0.08, 0.08))
			item.draw_circle(end + Vector2(0, 15), 7, Color(0.02, 0.02, 0.02))
			item.draw_arc(end + Vector2(0, 15), 12.0, t, t + 1.2, 6, Color(0.25, 0.25, 0.25), 2.0)
		Roof.BUNTING:
			var points := PackedVector2Array()
			for k in 7:
				var f := k / 6.0
				points.append(top + Vector2(-36 + f * 72, 6 + sin(f * PI) * 14.0))
			item.draw_polyline(points, Color(0.12, 0.1, 0.08), 1.5)
			for k in 6:
				var a := points[k]
				var c := points[k + 1]
				var flap := sin(t * 5.0 + k) * 2.0
				item.draw_colored_polygon(PackedVector2Array([a, c, (a + c) / 2.0 + Vector2(flap, 13)]), PAINT[k % PAINT.size()])
		Roof.CAGED_BULB:
			var end := top + Vector2.from_angle(PI / 2.0 + swing) * 34.0
			item.draw_line(top, end, Color(0.12, 0.1, 0.08), 1.5)
			var on := fposmod(t * 2.3, 2.9) > 0.18
			if on:
				item.draw_circle(end + Vector2(0, 10), 26, Color(accent, 0.12))
			item.draw_circle(end + Vector2(0, 10), 6, accent.lightened(0.4) if on else accent.darkened(0.7))
			for k in 4:
				var x := -8.0 + k * 5.33
				item.draw_line(end + Vector2(x * 0.6, 0), end + Vector2(x, 12), W.CHROME.darkened(0.3), 1.5)
			item.draw_arc(end + Vector2(0, 12), 8.0, 0.0, PI, 8, W.CHROME.darkened(0.3), 1.5)
		Roof.SKULL:
			var end := top + Vector2.from_angle(PI / 2.0 + swing) * 38.0
			for i in 6:
				item.draw_circle(top.lerp(end, i / 5.0), 2.0, W.CHROME.darkened(0.5))
			_skull(item, end + Vector2(0, 10), 1.0, accent, t)
		Roof.HUBCAPS:
			for k in 3:
				var reach := 18.0 + k * 10.0
				var at := top + Vector2(-20 + k * 20, 0)
				var end := at + Vector2.from_angle(PI / 2.0 + sin(t * 2.1 + k) * 0.3) * reach
				item.draw_line(at, end, Color(0.3, 0.25, 0.2), 1.2)
				var glint := absf(sin(t * 2.5 + k * 1.3))
				item.draw_circle(end + Vector2(0, 7), 7, W.CHROME.darkened(0.35))
				item.draw_circle(end + Vector2(0, 7), 4, W.CHROME.lightened(0.2 * glint))
				item.draw_circle(end + Vector2(-2, 5), 1.5, Color(1, 1, 1, glint))


## A skull, eyes glowing `glow` (flickering), `s` its scale.
static func _skull(item: CanvasItem, at: Vector2, s: float, glow: Color, t: float) -> void:
	item.draw_circle(at, 9 * s, BONE)
	item.draw_rect(Rect2(at + Vector2(-5, 5) * s, Vector2(10, 6) * s), BONE)
	var lit := 0.6 + 0.4 * sin(t * 6.0 + at.x)
	for side: float in [-1.0, 1.0]:
		item.draw_circle(at + Vector2(side * 3.5, 0) * s, 2.6 * s, Color(0.05, 0.03, 0.03))
		item.draw_circle(at + Vector2(side * 3.5, 0) * s, 1.6 * s, Color(glow.lightened(0.3), lit))
	for k in 3:
		item.draw_line(at + Vector2(-3 + k * 3, 7) * s, at + Vector2(-3 + k * 3, 11) * s, Color(0.3, 0.25, 0.2), 1.0)


## A wrecked car on its roof, half-buried, its engine still burning.
static func _wreck(item: CanvasItem, base: Vector2, t: float) -> void:
	var rust := W.RUST.darkened(0.2)
	item.draw_rect(Rect2(base + Vector2(-34, -26), Vector2(68, 20)), rust)
	item.draw_rect(Rect2(base + Vector2(-24, -8), Vector2(42, 8)), rust.darkened(0.3))  # the cab, crushed under it
	item.draw_rect(Rect2(base + Vector2(-20, -6), Vector2(14, 5)), Color(0.15, 0.3, 0.35))
	item.draw_rect(Rect2(base + Vector2(-34, -26), Vector2(68, 4)), rust.lightened(0.15))
	for x: float in [-24.0, 22.0]:
		item.draw_circle(base + Vector2(x, -30), 9, Color(0.08, 0.08, 0.08))  # wheels in the air, one still turning
		item.draw_line(base + Vector2(x, -30), base + Vector2(x, -30) + Vector2.from_angle(t * (2.0 if x > 0 else 0.0)) * 7.0, W.CHROME.darkened(0.3), 2.0)
	item.draw_line(base + Vector2(-30, -16), base + Vector2(-8, -20), Color(0.1, 0.05, 0.03), 2.0)
	W.flame(item, base + Vector2(24, -24), 20.0, 30.0, t, base.x)
	CampFx.embers(item, base + Vector2(24, -40), t, 5, 60.0)


## Two stacked speaker cabinets, cones thumping to a beat, notes floating up.
static func _speakers(item: CanvasItem, base: Vector2, height: int, t: float, accent: Color) -> void:
	var beat := maxf(0.0, 1.0 - fposmod(t * 2.2, 1.0) * 3.0)
	for i in mini(height, 2):
		var box := Rect2(base + Vector2(-20, -34 - i * 34), Vector2(40, 34))
		item.draw_rect(box, Color(0.08, 0.07, 0.07))
		item.draw_rect(box, W.SCRAP, false, 2.0)
		var cone := box.get_center() + Vector2(0, 3)
		item.draw_circle(cone, 12 + beat * 2.5, Color(0.2, 0.2, 0.2))
		item.draw_circle(cone, 5 + beat * 1.5, accent.darkened(0.2))
		item.draw_circle(box.position + Vector2(20, 6), 3, Color(0.25, 0.25, 0.25))
	for k in 3:
		var life := fposmod(t * 0.5 + k / 3.0, 1.0)
		var at := base + Vector2(16 + sin(t * 2.0 + k) * 10.0, -40 - mini(height, 2) * 30 - life * 50.0)
		var c := Color(PAINT[k % PAINT.size()], sin(life * PI))
		item.draw_circle(at, 3.5, c)
		item.draw_line(at + Vector2(3, 0), at + Vector2(3, -11), c, 1.5)
		item.draw_line(at + Vector2(3, -11), at + Vector2(8, -8), c, 1.5)


## A totem of welded exhaust pipes blasting a jet of fire every few seconds.
static func _flame_totem(item: CanvasItem, base: Vector2, height: int, t: float) -> void:
	var tall := 40.0 + 18.0 * mini(height - 1, 1)
	for k in 3:
		var x := -10.0 + k * 10.0
		var h := tall - absf(x) * 0.8
		item.draw_rect(Rect2(base + Vector2(x - 3, -h), Vector2(6, h)), W.CHROME.darkened(0.35 + k * 0.05))
		item.draw_rect(Rect2(base + Vector2(x - 4, -h), Vector2(8, 4)), W.RUST)
		var blast := fposmod(t * 0.7 + k * 0.13, 2.4)
		var size := 12.0 + (34.0 if blast < 0.35 else 0.0)
		W.flame(item, base + Vector2(x, -h), 8.0 + size * 0.2, size, t, k + base.x)
	item.draw_rect(Rect2(base + Vector2(-16, -10), Vector2(32, 10)), W.SCRAP)
	W.hazard_stripes(item, Rect2(base + Vector2(-16, -10), Vector2(32, 5)), 5.0)


## A heap of skulls, the eyes in each glowing.
static func _skull_pile(item: CanvasItem, base: Vector2, t: float, accent: Color) -> void:
	item.draw_colored_polygon(PackedVector2Array([base + Vector2(-30, 0), base + Vector2(-14, -18), base + Vector2(12, -20), base + Vector2(30, 0)]),
			Color(0.3, 0.26, 0.2))
	for p: Vector2 in [Vector2(-18, -8), Vector2(0, -10), Vector2(18, -8), Vector2(-8, -24), Vector2(10, -24), Vector2(1, -37)]:
		_skull(item, base + p, 0.85, accent, t + p.x)


## A rusty home-made rocket on a stand, its fuse fizzing and smoking.
static func _rocket(item: CanvasItem, base: Vector2, height: int, t: float) -> void:
	var tall := 44.0 if height < 2 else 64.0
	item.draw_line(base + Vector2(-14, 0), base + Vector2(0, -tall * 0.5), W.SCRAP, 3.0)
	item.draw_line(base + Vector2(14, 0), base + Vector2(0, -tall * 0.5), W.SCRAP, 3.0)
	var body := Rect2(base + Vector2(-7, -tall), Vector2(14, tall - 8))
	item.draw_rect(body, Color(0.75, 0.2, 0.12))
	item.draw_rect(Rect2(body.position + Vector2(0, 10), Vector2(14, 6)), W.HAZARD)
	item.draw_colored_polygon(PackedVector2Array([body.position, body.position + Vector2(14, 0), body.position + Vector2(7, -14)]), W.CHROME)
	for side: float in [-1.0, 1.0]:
		item.draw_colored_polygon(PackedVector2Array([Vector2(body.get_center().x + side * 7, body.end.y - 12),
				Vector2(body.get_center().x + side * 15, body.end.y + 2), Vector2(body.get_center().x + side * 7, body.end.y)]), W.RUST)
	var spark := base + Vector2(0, -6)
	for k in 5:
		var a := t * 14.0 + k * 1.3
		item.draw_line(spark, spark + Vector2.from_angle(a) * (4.0 + (k % 3) * 2.0), W.BLAZE, 1.5)
	for k in 3:
		var life := fposmod(t * 0.8 + k / 3.0, 1.0)
		item.draw_circle(spark + Vector2(-life * 16.0, -life * 26.0), 3.0 + life * 6.0, Color(0.5, 0.48, 0.45, 0.35 * (1.0 - life)))


## A tattered flag with a skull on a pole, flapping.
static func _flag(item: CanvasItem, base: Vector2, height: int, t: float, accent: Color) -> void:
	var tall := 56.0 if height < 2 else 110.0
	item.draw_line(base, base + Vector2(0, -tall), W.SCRAP.lightened(0.2), 3.0)
	item.draw_circle(base + Vector2(0, -tall), 3, W.CHROME)
	var top := base + Vector2(2, -tall + 4)
	var cloth := PackedVector2Array()
	var lower := PackedVector2Array()
	for k in 6:
		var f := k / 5.0
		var wave := sin(t * 6.0 - f * 4.0) * 4.0 * f
		cloth.append(top + Vector2(f * 38.0, wave))
		lower.append(top + Vector2(f * 38.0, 24.0 + wave + (3.0 if k % 2 == 1 else 0.0)))
	lower.reverse()
	var poly := cloth.duplicate()
	poly.append_array(lower)
	item.draw_colored_polygon(poly, Color(0.12, 0.1, 0.09))
	item.draw_polyline(cloth, accent.darkened(0.3), 2.0)
	_skull(item, top + Vector2(19, 11 + sin(t * 6.0 - 2.0) * 2.0), 0.6, accent, t)


## A stack of old TV sets, screens flickering static and a grinning face.
static func _tvs(item: CanvasItem, base: Vector2, height: int, t: float, accent: Color) -> void:
	var count := 2 if height < 2 else 3
	for i in count:
		var box := Rect2(base + Vector2(-20 + (i % 2) * 4, -26 - i * 26), Vector2(36, 26))
		item.draw_rect(box, Color(0.3, 0.24, 0.18))
		var screen := Rect2(box.position + Vector2(4, 4), Vector2(22, 18))
		var on := fposmod(t * 1.7 + i, 3.0) > 0.2
		item.draw_rect(screen, Color(0.06, 0.08, 0.07))
		if on:
			item.draw_rect(screen, Color(accent, 0.35))
			for k in 4:
				var y := screen.position.y + fposmod(t * 40.0 + k * 5.0 + i * 3.0, screen.size.y)
				item.draw_line(Vector2(screen.position.x, y), Vector2(screen.end.x, y), Color(1, 1, 1, 0.25), 1.0)
			if (int(t * 0.8) + i) % 3 == 0:
				var c := screen.get_center()
				item.draw_circle(c + Vector2(-4, -2), 1.5, Color.WHITE)
				item.draw_circle(c + Vector2(4, -2), 1.5, Color.WHITE)
				item.draw_arc(c + Vector2(0, 1), 5.0, 0.3, PI - 0.3, 6, Color.WHITE, 1.5)
		item.draw_circle(box.position + Vector2(31, 8), 2, W.CHROME.darkened(0.3))
		item.draw_circle(box.position + Vector2(31, 16), 2, W.CHROME.darkened(0.3))
	var top := base + Vector2(-2, -26 * count)
	item.draw_line(top, top + Vector2(-10, -14), W.CHROME, 1.5)
	item.draw_line(top, top + Vector2(10, -16), W.CHROME, 1.5)
