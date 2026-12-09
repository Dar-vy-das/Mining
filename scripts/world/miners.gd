class_name Miners
extends Node2D
## Draws the old miner in every miner camp (Terrain.miner_cell): a grizzled,
## bearded digger in a dented hard hat sitting on a crate in his one tile,
## holding up a sack under a bobbing "!". Around him his small cave is a dig
## camp: a campfire, a mine cart of ore, a pick and shovel stuck in a rock, a
## lantern on a wire, a bedroll, a sack of tools (Terrain.miner_cave; each
## camp picks its own props). Once you have taken his gift (mark_used) he
## waves; when you leave his tile (leave) he and his camp vanish in a puff of
## dust. The worm can eat a camp, and digging out his floor scares him off.
## Sits behind the car. Placeholder art drawn in code.

const W := preload("res://scripts/ui/wasteland.gd")
const SKIN := Color(0.86, 0.62, 0.45)
const BEARD := Color(0.88, 0.86, 0.82)
const COAT := Color(0.38, 0.3, 0.2)
const HAT := Color(0.95, 0.7, 0.12)
const CRATE := Color(0.5, 0.33, 0.17)

## Props a camp can have, one per cave column besides the miner's.
enum Prop { CAMPFIRE, CART, PICKS, LANTERN, BEDROLL, TOOL_SACK }

var _terrain: Terrain
## Miner tile -> true: the gift was taken.
var _used: Dictionary = {}
## Miner tile -> true: gone (left after the gift, eaten or scared off).
var _gone: Dictionary = {}
var _time := 0.0


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	terrain.block_broken.connect(_on_block_broken)


## Whether the miner at `cell` is there with a gift.
func has_gift(cell: Vector2i) -> bool:
	return cell != Terrain.NO_CELL and not _used.has(cell) and not _gone.has(cell)


func is_used(cell: Vector2i) -> bool:
	return _used.has(cell)


func is_gone(cell: Vector2i) -> bool:
	return _gone.has(cell)


func mark_used(cell: Vector2i) -> void:
	_used[cell] = true


## The miner and his camp vanish in a puff of dust.
func leave(cell: Vector2i) -> void:
	if cell == Terrain.NO_CELL or _gone.has(cell):
		return
	_gone[cell] = true
	var center := _terrain.cell_center(cell)
	Fx.burst(self, center, Terrain.BLOCK_SIZE * 1.4, Color(0.6, 0.52, 0.42), 0.6)
	Fx.burst(self, center + Vector2(0, -20), Terrain.BLOCK_SIZE * 0.6, HAT, 0.4)


func _on_block_broken(cell: Vector2i, _block: int, source: StringName, _direction: Vector2i) -> void:
	# His floor dug out from under him (any source), or the worm biting into the camp.
	var above := _terrain.miner_cell(Terrain.chunk_of(cell + Vector2i.UP))
	if above == cell + Vector2i.UP:
		leave(above)
	if source == &"worm":
		var chunk := Terrain.chunk_of(cell)
		var miner := _terrain.miner_cell(chunk)
		if miner != Terrain.NO_CELL and absi(cell.x - miner.x) <= Terrain.CAVE_MAX_SIDE + 1 and absi(cell.y - miner.y) <= 3:
			leave(miner)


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
			var miner := _terrain.miner_cell(chunk)
			if miner != Terrain.NO_CELL and not _gone.has(miner):
				_draw_camp(miner, _terrain.miner_cave(chunk))


func _draw_camp(miner: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(miner))
	var floor_y := center.y + b / 2.0
	var t := _time + float(miner.x * 7 + miner.y * 13) * 0.37
	var props: Array = Prop.values()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(miner)
	for i in range(props.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = props[i]
		props[i] = props[j]
		props[j] = swap
	# The campfire is always next to him.
	props.erase(Prop.CAMPFIRE)
	props.push_front(Prop.CAMPFIRE)
	var columns := Terrain.cave_columns(cave)
	columns.sort_custom(func(a: int, c: int) -> bool: return absi(a - miner.x) < absi(c - miner.x))
	var k := 0
	for x in columns:
		if x == miner.x:
			continue
		var height := cave.filter(func(c: Vector2i) -> bool: return c.x == x).size()
		_draw_prop(props[k % props.size()], Vector2(center.x + (x - miner.x) * b, floor_y), height, t + k * 1.3)
		k += 1
	# His crate seat.
	var seat := Vector2(center.x, floor_y)
	draw_rect(Rect2(seat + Vector2(-22, -30), Vector2(44, 30)), CRATE)
	draw_rect(Rect2(seat + Vector2(-22, -30), Vector2(44, 30)), CRATE.darkened(0.45), false, 2.0)
	draw_line(seat + Vector2(-22, -30), seat + Vector2(22, 0), CRATE.darkened(0.3), 2.0)
	_draw_miner(seat + Vector2(0, -30), t, _used.has(miner))


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.CAMPFIRE:
			var glow := 0.8 + 0.2 * sin(t * 15.0) * sin(t * 4.0)
			for i in 4:
				draw_circle(base + Vector2(0, -24), b * (1.3 - i * 0.26) * glow, Color(W.FIRE, 0.05 + i * 0.02))
			for i in 5:
				draw_circle(base + Vector2(-16 + i * 8, -4), 5, W.SCRAP.lightened(0.1 * (i % 2)))
			draw_line(base + Vector2(-14, -8), base + Vector2(12, -14), CRATE.darkened(0.3), 5)
			draw_line(base + Vector2(-12, -14), base + Vector2(14, -8), CRATE.darkened(0.2), 5)
			W.flame(self, base + Vector2(0, -10), 22, 30, t)
			# A pot on a stick over the fire.
			draw_line(base + Vector2(-22, -2), base + Vector2(-22, -46), CRATE.darkened(0.2), 3)
			draw_line(base + Vector2(-22, -46), base + Vector2(8, -46), CRATE.darkened(0.2), 3)
			draw_rect(Rect2(base + Vector2(-4, -44), Vector2(14, 12)), W.SCRAP)
		Prop.CART:
			var cart := Rect2(base.x - 30, base.y - 34, 60, 24)
			draw_line(base + Vector2(-38, -2), base + Vector2(38, -2), W.CHROME.darkened(0.45), 3)  # rail
			# Ore heaped in it.
			var ores: Array[Color] = [Items.color(&"copper"), Items.color(&"gold"), Items.color(&"iron"), Items.color(&"silver")]
			for i in ores.size():
				draw_circle(Vector2(cart.position.x + 10 + i * 13, cart.position.y - 2 + (i % 2) * 3), 8, ores[i])
			draw_colored_polygon(PackedVector2Array([cart.position, Vector2(cart.end.x, cart.position.y),
					Vector2(cart.end.x - 6, cart.end.y), Vector2(cart.position.x + 6, cart.end.y)]), W.RUST)
			draw_line(cart.position + Vector2(4, 8), Vector2(cart.end.x - 4, cart.position.y + 8), W.RUST_DARK, 3)
			for wx: float in [cart.position.x + 14, cart.end.x - 14]:
				draw_circle(Vector2(wx, base.y - 8), 7, Color(0.15, 0.13, 0.12))
				draw_circle(Vector2(wx, base.y - 8), 3, W.CHROME.darkened(0.3))
		Prop.PICKS:
			var rock := PackedVector2Array([base + Vector2(-26, 0), base + Vector2(-18, -20), base + Vector2(6, -26),
					base + Vector2(24, -12), base + Vector2(28, 0)])
			draw_colored_polygon(rock, Color(0.42, 0.4, 0.38))
			# A pick and a shovel stuck in it.
			draw_line(base + Vector2(-6, -20), base + Vector2(-20, -72), CRATE.darkened(0.1), 5)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-40, -66), base + Vector2(-20, -78), base + Vector2(2, -70),
					base + Vector2(-20, -72)]), W.CHROME.darkened(0.25))
			draw_line(base + Vector2(10, -22), base + Vector2(20, -70), CRATE.darkened(0.25), 4)
			draw_line(base + Vector2(14, -72), base + Vector2(26, -70), CRATE.darkened(0.25), 4)
			draw_colored_polygon(PackedVector2Array([base + Vector2(2, -24), base + Vector2(16, -20), base + Vector2(14, -6),
					base + Vector2(6, -4)]), W.CHROME.darkened(0.35))
		Prop.LANTERN:
			var hook := Vector2(base.x, base.y - b * height)
			var lamp := hook + Vector2.from_angle(PI / 2.0 + sin(t * 1.3) * 0.15) * minf(36.0 * height, 64.0)
			draw_line(hook, lamp, Color(0.15, 0.12, 0.1), 2.0)
			draw_circle(lamp + Vector2(0, 8), 20, Color(W.BLAZE, 0.14))
			draw_rect(Rect2(lamp + Vector2(-6, 0), Vector2(12, 16)), Color(1, 0.85, 0.4))
			draw_rect(Rect2(lamp + Vector2(-6, 0), Vector2(12, 16)), Color(0.15, 0.12, 0.1), false, 2.0)
			# A water barrel under it.
			draw_rect(Rect2(base.x - 14, base.y - 30, 28, 30), CRATE.darkened(0.15))
			for y: float in [base.y - 24, base.y - 8]:
				draw_rect(Rect2(base.x - 15, y, 30, 3), W.SCRAP)
		Prop.BEDROLL:
			draw_rect(Rect2(base.x - 34, base.y - 12, 60, 12), Color(0.35, 0.42, 0.3))
			draw_circle(Vector2(base.x + 26, base.y - 10), 10, Color(0.42, 0.5, 0.36))
			draw_rect(Rect2(base.x - 40, base.y - 18, 16, 12), Color(0.85, 0.8, 0.7))  # pillow
			for i in 3:
				draw_line(Vector2(base.x - 20 + i * 14, base.y - 12), Vector2(base.x - 20 + i * 14, base.y), Color(0.25, 0.3, 0.2), 2)
		Prop.TOOL_SACK:
			draw_circle(base + Vector2(0, -16), 18, Color(0.72, 0.6, 0.4))
			draw_rect(Rect2(base + Vector2(-6, -40), Vector2(12, 10)), Color(0.6, 0.48, 0.3))
			draw_line(base + Vector2(-6, -32), base + Vector2(-16, -58), W.CHROME.darkened(0.2), 3)  # hammer
			draw_rect(Rect2(base + Vector2(-24, -64), Vector2(16, 8)), W.SCRAP)
			draw_line(base + Vector2(4, -32), base + Vector2(14, -52), CRATE, 3)  # a candle on top
			draw_circle(base + Vector2(14, -55), 3 + sin(t * 9.0), W.BLAZE)


## The miner on his crate: holding up a sack under a "!" while he has a
## gift; waving goodbye once it is taken (`done`).
func _draw_miner(seat: Vector2, t: float, done: bool) -> void:
	var breathe := sin(t * 2.4) * 1.5
	var nod := sin(t * 1.1) * 0.06
	# Legs and boots.
	for side: float in [-1.0, 1.0]:
		draw_line(seat + Vector2(side * 8, 0), seat + Vector2(side * 14, 30), COAT.darkened(0.35), 8)
		draw_rect(Rect2(seat + Vector2(side * 14 - 7, 26), Vector2(14, 8)), Color(0.15, 0.1, 0.07))
	# Coat (body).
	var chest := seat + Vector2(0, -24 + breathe)
	draw_colored_polygon(PackedVector2Array([seat + Vector2(-17, 2), seat + Vector2(17, 2), chest + Vector2(14, -6),
			chest + Vector2(-14, -6)]), COAT)
	draw_line(chest + Vector2(0, -6), seat + Vector2(0, 2), COAT.darkened(0.3), 2.0)
	draw_line(chest + Vector2(13, -2), seat + Vector2(12, 4), COAT.darkened(0.1), 7)
	var shoulder := chest + Vector2(-13, -2)
	if done:
		# Waving goodbye.
		var hand := shoulder + Vector2.from_angle(-2.0 + sin(t * 8.0) * 0.45) * 24.0
		draw_line(shoulder, hand, COAT.darkened(0.1), 7)
		draw_circle(hand, 5, SKIN)
	else:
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
		draw_circle(Vector2(side, -2), 2.0, Color(0.1, 0.07, 0.05))
	draw_line(Vector2(-9, -6), Vector2(-2, -5), BEARD, 2.5)  # bushy brows
	draw_line(Vector2(2, -5), Vector2(9, -6), BEARD, 2.5)
	draw_colored_polygon(PackedVector2Array([Vector2(-18, -8), Vector2(18, -8), Vector2(13, -20), Vector2(0, -24), Vector2(-13, -20)]), HAT)
	draw_line(Vector2(-18, -8), Vector2(18, -8), HAT.darkened(0.3), 3.0)
	draw_rect(Rect2(-5, -22, 10, 8), W.SCRAP)
	draw_circle(Vector2(0, -18), 3.5, Color(1, 0.95, 0.6))
	draw_set_transform(Vector2.ZERO)
	if not done:
		# A "!" bobbing over his head: he has something for you.
		var at := chest + Vector2(0, -56 + sin(t * 4.0) * 4.0)
		draw_circle(at, 13, W.OIL)
		draw_circle(at, 11, W.HAZARD)
		draw_rect(Rect2(at + Vector2(-2, -7), Vector2(4, 9)), W.OIL)
		draw_rect(Rect2(at + Vector2(-2, 4), Vector2(4, 3)), W.OIL)
