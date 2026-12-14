class_name LuckyWheels
extends NpcCamps
## Draws the lucky wheel in every wheel camp (Terrain.npc_cell &"wheel"): a
## lanky scav showman in a tin-can top hat and a striped vest, twirling a
## cane in his one tile, in front of a big prize wheel bolted to the cave
## wall (a tractor-tyre rim with painted wedges and a ring of bulbs, turning
## slowly). Around him a scrap carnival: bulbs strung from the roof, a heap of
## prize ore under a sign, patched balloons, a ticket booth, a star-painted
## drum (each camp picks its own). A free spin (LuckyWheelScreen) pays ores;
## after it the wheel stops and he tips his hat, and when you step out he and
## his camp vanish.

const SKIN := Color(0.8, 0.6, 0.45)
const VEST_A := Color(0.85, 0.15, 0.2)
const VEST_B := Color(0.95, 0.85, 0.6)
const HAT := Color(0.55, 0.57, 0.6)
## Wedge colours of the wall wheel (the real prizes are on the spin screen).
const WEDGES: Array[Color] = [Color(0.85, 0.15, 0.2), Color(0.98, 0.76, 0.08), Color(0.2, 0.6, 0.9),
		Color(0.3, 0.75, 0.3), Color(0.85, 0.15, 0.2), Color(0.98, 0.76, 0.08), Color(0.6, 0.3, 0.8), Color(1.0, 0.5, 0.1)]

enum Prop { BULBS, PRIZE_PILE, BALLOONS, BOOTH, DRUM }


func _init() -> void:
	kind = &"wheel"


func _junk() -> Array:
	return [CampJunk.Floor.SPEAKERS, CampJunk.Floor.ROCKET, CampJunk.Floor.FLAG]


func _accent() -> Color:
	return W.HAZARD


func _shouts() -> Array[String]:
	return ["SPIN IT! SPIN IT!", "EVERYBODY WINS!*", "ROUND AND ROUND!", "JACKPOT TODAY!"]


func _draw_flair(npc: Vector2i, feet: Vector2, _roof: float, t: float) -> void:
	if is_open(npc):
		CampFx.confetti(self, feet + Vector2(0, -90), t)


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 5 + npc.y * 11) * 0.41
	var done := _used.has(npc)
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.PRIZE_PILE), t, _draw_prop)
	# The wheel on the wall behind him, up in the cave's tall middle.
	var hub := Vector2(center.x, floor_y - b * 1.75)
	_draw_wheel(hub, 50.0, 0.0 if done else t * 0.6)
	# Its post.
	draw_rect(Rect2(hub.x - 5, hub.y, 10, floor_y - hub.y), W.SCRAP)
	_draw_showman(Vector2(center.x + 18, floor_y), t, done)


func _draw_wheel(hub: Vector2, r: float, turn: float) -> void:
	draw_circle(hub, r + 8, Color(0.12, 0.1, 0.09))
	var n := WEDGES.size()
	for i in n:
		var a0 := turn + TAU * i / n
		var pts := PackedVector2Array([hub])
		for k in 7:
			pts.append(hub + Vector2.from_angle(a0 + TAU / n * k / 6.0) * r)
		draw_colored_polygon(pts, WEDGES[i])
		draw_line(hub, hub + Vector2.from_angle(a0) * r, Color(0.12, 0.1, 0.09), 2.0)
	for i in 16:
		var on := int(_time * 6.0 + i) % 2 == 0
		draw_circle(hub + Vector2.from_angle(TAU * i / 16.0) * (r + 4), 3.0, Color(1, 0.9, 0.5) if on else Color(0.4, 0.3, 0.2))
	draw_circle(hub, 9, W.CHROME.darkened(0.2))
	draw_circle(hub, 4, W.RUST)
	# Pointer at the top.
	draw_colored_polygon(PackedVector2Array([hub + Vector2(-8, -r - 14), hub + Vector2(8, -r - 14), hub + Vector2(0, -r + 4)]), W.CHROME)


## The showman: cane twirling and a "!" while the spin is free; tipping his
## hat once it's used (`done`).
func _draw_showman(feet: Vector2, t: float, done: bool) -> void:
	var sway := sin(t * 2.0) * 2.0
	for side: float in [-1.0, 1.0]:
		draw_line(feet + Vector2(side * 5, -34), feet + Vector2(side * 8, -2), Color(0.15, 0.13, 0.15), 6)
		draw_rect(Rect2(feet + Vector2(side * 8 - 6, -4), Vector2(12, 5)), Color(0.1, 0.08, 0.06))
	var chest := feet + Vector2(sway, -60)
	# Striped vest.
	for i in 4:
		draw_rect(Rect2(chest + Vector2(-11 + i * 5.5, 0), Vector2(5.5, 28)), VEST_A if i % 2 == 0 else VEST_B)
	draw_rect(Rect2(chest + Vector2(-11, 0), Vector2(22, 28)), Color(0.1, 0.08, 0.06), false, 2.0)
	# Arms: cane in one hand.
	var shoulder := chest + Vector2(10, 4)
	var hand := shoulder + Vector2(14, 14)
	draw_line(shoulder, hand, VEST_B.darkened(0.3), 5)
	var cane := Vector2.from_angle(t * (1.0 if done else 6.0)) * 18.0
	draw_line(hand - cane, hand + cane, Color(0.15, 0.1, 0.08), 3)
	draw_circle(hand + cane, 3, W.HAZARD)
	var other := chest + Vector2(-10, 4)
	# Head.
	var head := chest + Vector2(0, -12)
	draw_circle(head, 11, SKIN)
	draw_line(head + Vector2(-6, 4), head + Vector2(6, 4), Color(0.25, 0.12, 0.08), 2)  # grin
	draw_circle(head + Vector2(-4, -2), 1.8, Color(0.1, 0.07, 0.05))
	draw_circle(head + Vector2(4, -2), 1.8, Color(0.1, 0.07, 0.05))
	draw_line(head + Vector2(-9, 1), head + Vector2(-2, 3), Color(0.25, 0.15, 0.1), 2)  # moustache
	draw_line(head + Vector2(2, 3), head + Vector2(9, 1), Color(0.25, 0.15, 0.1), 2)
	# Tin-can top hat (raised off his head when tipping it).
	var lift := absf(sin(t * 4.0)) * 10.0 if done else 0.0
	var brim := head + Vector2(0, -9 - lift)
	if done:
		draw_line(other, brim + Vector2(-8, -6), VEST_B.darkened(0.3), 5)
	else:
		draw_line(other, other + Vector2(-10, 14), VEST_B.darkened(0.3), 5)
	draw_rect(Rect2(brim + Vector2(-14, -3), Vector2(28, 4)), HAT.darkened(0.3))
	draw_rect(Rect2(brim + Vector2(-9, -24), Vector2(18, 22)), HAT)
	for i in 3:
		draw_line(brim + Vector2(-9, -20 + i * 6), brim + Vector2(9, -20 + i * 6), HAT.darkened(0.2), 1.5)
	draw_rect(Rect2(brim + Vector2(-9, -8), Vector2(18, 4)), VEST_A)
	if not done:
		var at := head + Vector2(0, -52 + sin(t * 4.0) * 4.0)
		draw_circle(at, 13, W.OIL)
		draw_circle(at, 11, W.HAZARD)
		draw_rect(Rect2(at + Vector2(-2, -7), Vector2(4, 9)), W.OIL)
		draw_rect(Rect2(at + Vector2(-2, 4), Vector2(4, 3)), W.OIL)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.BULBS:
			var top := base.y - b * height + 6
			var pts := PackedVector2Array()
			for i in 9:
				var x := base.x - b / 2.0 + b * i / 8.0
				pts.append(Vector2(x, top + sin(PI * i / 8.0) * 18.0))
			draw_polyline(pts, Color(0.12, 0.1, 0.08), 2.0)
			for i in range(1, 8):
				var on := int(t * 4.0 + i) % 3 != 0
				var c := WEDGES[i % WEDGES.size()]
				draw_circle(pts[i] + Vector2(0, 5), 4, c if on else c.darkened(0.6))
				if on:
					draw_circle(pts[i] + Vector2(0, 5), 9, Color(c, 0.15))
		Prop.PRIZE_PILE:
			var ores: Array[StringName] = [&"gold", &"copper", &"iron", &"silver", &"ruby", &"emerald"]
			for i in ores.size():
				var p := base + Vector2(-24 + (i % 4) * 16, -8 - (i / 4) * 12)
				draw_circle(p, 9, Items.color(ores[i]).darkened(0.4))
				draw_circle(p, 7, Items.color(ores[i]))
			var glint := fposmod(t, 1.0)
			draw_circle(base + Vector2(-8, -22 - glint * 8.0), 2.5 * (1.0 - glint), Color(1, 1, 0.8, 1.0 - glint))
			# A sign on a stick.
			draw_line(base + Vector2(26, 0), base + Vector2(26, -56), W.SCRAP, 3)
			draw_rect(Rect2(base + Vector2(10, -72), Vector2(34, 18)), W.HAZARD)
			draw_rect(Rect2(base + Vector2(10, -72), Vector2(34, 18)), W.OIL, false, 2.0)
			draw_string(W.title_font(), base + Vector2(13, -58), "WIN!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, W.OIL)
		Prop.BALLOONS:
			draw_circle(base + Vector2(0, -6), 8, Color(0.42, 0.4, 0.38))  # the rock they're tied to
			for i in 3:
				var sway := sin(t * 1.5 + i) * 6.0
				var at := base + Vector2(-14 + i * 14 + sway, -60 - i * 10 - minf(height - 1, 1) * 30.0)
				draw_line(base + Vector2(0, -12), at + Vector2(0, 14), Color(0.9, 0.9, 0.85, 0.6), 1.0)
				var c := WEDGES[(i * 3) % WEDGES.size()]
				draw_circle(at, 13, c)
				draw_circle(at + Vector2(-4, -4), 3, Color(1, 1, 1, 0.5))
				draw_line(at + Vector2(-5, 2), at + Vector2(4, 6), c.darkened(0.4), 2)  # patch
		Prop.BOOTH:
			draw_rect(Rect2(base + Vector2(-26, -46), Vector2(52, 46)), W.RUST_DARK)
			draw_rect(Rect2(base + Vector2(-20, -38), Vector2(40, 18)), Color(0.1, 0.08, 0.06))
			for i in 5:
				draw_rect(Rect2(base + Vector2(-30 + i * 12, -58), Vector2(12, 12)), VEST_A if i % 2 == 0 else VEST_B)
			draw_string(W.title_font(), base + Vector2(-18, -24), "SPIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, W.HAZARD)
		Prop.DRUM:
			draw_rect(Rect2(base + Vector2(-16, -40), Vector2(32, 40)), Color(0.2, 0.35, 0.6))
			for y: float in [-34.0, -8.0]:
				draw_rect(Rect2(base + Vector2(-17, y), Vector2(34, 3)), W.SCRAP)
			var star := PackedVector2Array()
			for i in 10:
				star.append(base + Vector2(0, -21) + Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * (9.0 if i % 2 == 0 else 4.0))
			draw_colored_polygon(star, W.HAZARD)
