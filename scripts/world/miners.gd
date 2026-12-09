class_name Miners
extends Node2D
## Draws the old miner in every miner camp (Terrain.miner_rect): a grizzled,
## bearded digger in a dented hard hat sitting on a crate by a small fire,
## his pick leaning on the wall and a lantern swinging above. While he still
## has a gift he holds up a sack and a "!" bobs over his head; once you have
## taken one (mark_used) he dozes off. The worm can eat a camp (it vanishes in
## a burst). Sits behind the car. Placeholder art drawn in code.

const W := preload("res://scripts/ui/wasteland.gd")
const SKIN := Color(0.86, 0.62, 0.45)
const BEARD := Color(0.88, 0.86, 0.82)
const COAT := Color(0.38, 0.3, 0.2)
const HAT := Color(0.95, 0.7, 0.12)
const CRATE := Color(0.5, 0.33, 0.17)

var _terrain: Terrain
## Camp rect -> true: the gift was taken.
var _used: Dictionary = {}
## Camp rect -> true: the worm ate it.
var _eaten: Dictionary = {}
var _time := 0.0


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	terrain.block_broken.connect(_on_block_broken)


## Whether the camp still has a miner with a gift.
func has_gift(camp: Rect2i) -> bool:
	return camp.has_area() and not _used.has(camp) and not _eaten.has(camp)


func is_eaten(camp: Rect2i) -> bool:
	return _eaten.has(camp)


func mark_used(camp: Rect2i) -> void:
	_used[camp] = true


func _on_block_broken(cell: Vector2i, _block: int, source: StringName, _direction: Vector2i) -> void:
	if source != &"worm":
		return
	# The camp's walls and floor are in the cell's chunk or the one below.
	for chunk in [Terrain.chunk_of(cell), Terrain.chunk_of(cell + Vector2i.DOWN)]:
		var camp := _terrain.miner_rect(chunk)
		if camp.has_area() and not _eaten.has(camp) and camp.grow(1).has_point(cell):
			_eaten[camp] = true
			var center := _terrain.cell_center(camp.position + Vector2i(1, 1))
			Fx.burst(self, center, Terrain.BLOCK_SIZE * 1.4, COAT, 0.5)
			Fx.burst(self, center, Terrain.BLOCK_SIZE * 0.8, HAT, 0.4)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _terrain == null:
		return
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var b := float(Terrain.BLOCK_SIZE)
	var from := Terrain.chunk_of(_terrain.cell_at(view.position - Vector2.ONE * b))
	var to := Terrain.chunk_of(_terrain.cell_at(view.end + Vector2.ONE * b))
	for cy in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			var chunk := Vector2i(cx, cy)
			if not _terrain.is_chunk_generated(chunk):
				continue
			var camp := _terrain.miner_rect(chunk)
			if camp.has_area() and not _eaten.has(camp):
				_draw_camp(camp)


func _draw_camp(camp: Rect2i) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var tl := to_local(_terrain.cell_center(camp.position)) - Vector2.ONE * b / 2.0
	var size := Vector2(camp.size) * b
	var floor_y := tl.y + size.y
	var cx := tl.x + size.x / 2.0
	var t := _time + float(camp.position.x * 7 + camp.position.y * 13) * 0.37
	var asleep := _used.has(camp)

	# Fire glow, then the lantern on a wire from the ceiling.
	var fire := Vector2(tl.x + 40, floor_y)
	var glow := 0.8 + 0.2 * sin(t * 15.0) * sin(t * 4.0)
	for i in 4:
		draw_circle(fire + Vector2(0, -24), b * (1.4 - i * 0.28) * glow, Color(W.FIRE, 0.05 + i * 0.02))
	var hook := Vector2(cx + 50, tl.y)
	var lamp := hook + Vector2.from_angle(PI / 2.0 + sin(t * 1.3) * 0.15) * 36.0
	draw_line(hook, lamp, Color(0.15, 0.12, 0.1), 2.0)
	draw_circle(lamp + Vector2(0, 8), 18, Color(W.BLAZE, 0.12))
	draw_rect(Rect2(lamp + Vector2(-6, 0), Vector2(12, 16)), Color(1, 0.85, 0.4))
	draw_rect(Rect2(lamp + Vector2(-6, 0), Vector2(12, 16)), Color(0.15, 0.12, 0.1), false, 2.0)

	# Campfire: stones, logs and a flame.
	for k in 5:
		draw_circle(fire + Vector2(-16 + k * 8, -4), 5, W.SCRAP.lightened(0.1 * (k % 2)))
	draw_line(fire + Vector2(-14, -8), fire + Vector2(12, -14), CRATE.darkened(0.3), 5)
	draw_line(fire + Vector2(-12, -14), fire + Vector2(14, -8), CRATE.darkened(0.2), 5)
	W.flame(self, fire + Vector2(0, -10), 22, 30, t)

	# Pick leaning on the right wall.
	var pick := Vector2(tl.x + size.x - 22, floor_y)
	draw_line(pick, pick + Vector2(-14, -70), CRATE.darkened(0.1), 5)
	draw_colored_polygon(PackedVector2Array([pick + Vector2(-34, -66), pick + Vector2(-14, -76), pick + Vector2(8, -70),
			pick + Vector2(-14, -70)]), W.CHROME.darkened(0.25))

	# Crate seat.
	var seat := Vector2(cx + 6, floor_y)
	draw_rect(Rect2(seat + Vector2(-24, -34), Vector2(48, 34)), CRATE)
	draw_rect(Rect2(seat + Vector2(-24, -34), Vector2(48, 34)), CRATE.darkened(0.45), false, 2.0)
	draw_line(seat + Vector2(-24, -34), seat + Vector2(24, 0), CRATE.darkened(0.3), 2.0)

	_draw_miner(seat + Vector2(0, -34), t, asleep)


func _draw_miner(seat: Vector2, t: float, asleep: bool) -> void:
	var breathe := sin(t * (1.6 if asleep else 2.4)) * 1.5
	var nod := 0.35 if asleep else sin(t * 1.1) * 0.06
	# Legs and boots.
	for side: float in [-1.0, 1.0]:
		draw_line(seat + Vector2(side * 8, 0), seat + Vector2(side * 14, 30), COAT.darkened(0.35), 8)
		draw_rect(Rect2(seat + Vector2(side * 14 - 7, 26), Vector2(14, 8)), Color(0.15, 0.1, 0.07))
	# Coat (body), with a patched elbow.
	var chest := seat + Vector2(0, -24 + breathe)
	draw_colored_polygon(PackedVector2Array([seat + Vector2(-17, 2), seat + Vector2(17, 2), chest + Vector2(14, -6),
			chest + Vector2(-14, -6)]), COAT)
	draw_line(chest + Vector2(0, -6), seat + Vector2(0, 2), COAT.darkened(0.3), 2.0)
	# Arms: asleep they rest on his knees; awake one holds up a sack.
	var shoulder := chest + Vector2(-13, -2)
	if asleep:
		draw_line(shoulder, seat + Vector2(-12, 4), COAT.darkened(0.1), 7)
		draw_line(chest + Vector2(13, -2), seat + Vector2(12, 4), COAT.darkened(0.1), 7)
	else:
		draw_line(chest + Vector2(13, -2), seat + Vector2(12, 4), COAT.darkened(0.1), 7)
		var lift := absf(sin(t * 3.0)) * 6.0
		var hand := shoulder + Vector2(-16, -18 - lift)
		draw_line(shoulder, hand, COAT.darkened(0.1), 7)
		draw_circle(hand, 4.5, SKIN)
		var sack := hand + Vector2(-4, -14)
		draw_circle(sack + Vector2(0, 4), 11, Color(0.72, 0.6, 0.4))
		draw_rect(Rect2(sack + Vector2(-4, -10), Vector2(8, 6)), Color(0.6, 0.48, 0.3))
		draw_line(sack + Vector2(-5, -5), sack + Vector2(5, -5), W.BLOOD, 2.0)
		var spark := fposmod(t * 1.5, 1.0)
		draw_circle(sack + Vector2(6, -14 - spark * 10.0), 2.5 * (1.0 - spark), Color(1, 0.85, 0.3, 1.0 - spark))
	# Head: face, long white beard, hard hat with a lamp.
	draw_set_transform(chest + Vector2(0, -16), nod)
	draw_circle(Vector2.ZERO, 13, SKIN)
	draw_colored_polygon(PackedVector2Array([Vector2(-13, 2), Vector2(13, 2), Vector2(8, 22 + breathe), Vector2(0, 28 + breathe),
			Vector2(-8, 22 + breathe)]), BEARD)
	draw_line(Vector2(-6, 6), Vector2(6, 6), BEARD.darkened(0.25), 3.0)  # moustache
	draw_circle(Vector2(0, 2), 3.5, SKIN.darkened(0.15))  # nose
	for side: float in [-5.0, 5.0]:
		if asleep:
			draw_line(Vector2(side - 3, -2), Vector2(side + 3, -2), Color(0.1, 0.07, 0.05), 2.0)
		else:
			draw_circle(Vector2(side, -2), 2.0, Color(0.1, 0.07, 0.05))
	draw_line(Vector2(-9, -6), Vector2(-2, -5), BEARD, 2.5)  # bushy brows
	draw_line(Vector2(2, -5), Vector2(9, -6), BEARD, 2.5)
	draw_colored_polygon(PackedVector2Array([Vector2(-18, -8), Vector2(18, -8), Vector2(13, -20), Vector2(0, -24), Vector2(-13, -20)]), HAT)
	draw_line(Vector2(-18, -8), Vector2(18, -8), HAT.darkened(0.3), 3.0)
	draw_rect(Rect2(-5, -22, 10, 8), W.SCRAP)
	draw_circle(Vector2(0, -18), 3.5, Color(1, 0.95, 0.6) if not asleep else Color(0.5, 0.45, 0.3))
	draw_set_transform(Vector2.ZERO)
	var top := chest + Vector2(0, -50)
	if asleep:
		# Z's drifting up.
		for i in 2:
			var z := fposmod(t * 0.5 + i * 0.5, 1.0)
			var at := top + Vector2(14 + z * 14, 6 - z * 30)
			var s := 6.0 + z * 4.0
			var c := Color(W.SAND, 1.0 - z)
			draw_polyline(PackedVector2Array([at, at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(s, s)]), c, 2.0)
	else:
		# A "!" bobbing over his head: he has something for you.
		var at := top + Vector2(0, -6 + sin(t * 4.0) * 4.0)
		draw_circle(at, 13, W.OIL)
		draw_circle(at, 11, W.HAZARD)
		draw_rect(Rect2(at + Vector2(-2, -7), Vector2(4, 9)), W.OIL)
		draw_rect(Rect2(at + Vector2(-2, 4), Vector2(4, 3)), W.OIL)
