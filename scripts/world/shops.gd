class_name Shops
extends Node2D
## Draws every shop (Terrain.shops): a crazy mohawked mole seller standing
## in his one tile behind a hazard-striped scrap counter, waving a wrench,
## under a flickering neon CRAZY SHOP sign hung from the cave roof. The rest
## of his small cave is his junkyard: a burning oil barrel, crates of parts,
## a spiked tyre, a skull on a pole, a gear swinging from the roof, a scrap
## heap, and shared junk (CampJunk: a burning wreck, flickering TVs, a
## rocket, a skull flag, a speaker stack), with more hanging from the roof
## (Terrain.shop_cave; each shop picks its own props). Placeholder art
## drawn in code. A seller the worm eats (Terrain.shop_destroyed) goes in a
## burst of debris; one whose floor is dug out runs off in a puff of smoke
## (Terrain.shop_closed). Visiting doesn't end a shop: it opens every time.

const W := preload("res://scripts/ui/wasteland.gd")
const MOLE := Color(0.33, 0.25, 0.24)
const MOLE_NOSE := Color(0.95, 0.55, 0.6)
const SIGN_TEXT := "CRAZY SHOP"
const SHOUTS: Array[String] = ["CRAZY DEALS!!", "EVERYTHING MUST GO!", "SELL ME YOUR ROCKS!", "NO REFUNDS! EVER!"]

var _terrain: Terrain
var _time := 0.0


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	if not terrain.shop_placed.is_connected(_on_shops_changed):
		terrain.shop_placed.connect(_on_shops_changed)
		terrain.rows_pruned.connect(_on_shops_changed)
		terrain.shop_destroyed.connect(_on_shop_destroyed)
		terrain.shop_closed.connect(_on_shop_closed)
	queue_redraw()


func _on_shops_changed(_arg: Variant = null) -> void:
	queue_redraw()


func _on_shop_closed(rect: Rect2i) -> void:
	var center := _terrain.cell_center(rect.position)
	Fx.burst(self, center, Terrain.BLOCK_SIZE * 1.2, Color(0.55, 0.5, 0.45), 0.6)
	Fx.burst(self, center + Vector2(0, -30), Terrain.BLOCK_SIZE * 0.6, W.NEON, 0.4)
	queue_redraw()


func _on_shop_destroyed(rect: Rect2i) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := _terrain.cell_center(rect.position) + (Vector2(rect.size) - Vector2.ONE) * b / 2.0
	Fx.burst(self, center, b * 1.6, W.RUST, 0.5)
	Fx.burst(self, center + Vector2(-b * 0.6, 10), b * 0.8, W.FIRE, 0.4)
	Fx.burst(self, center + Vector2(b * 0.6, -10), b * 0.8, W.NEON, 0.4)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _terrain and not _terrain.shops.is_empty():
		queue_redraw()


func _draw() -> void:
	if _terrain == null:
		return
	# Only shops on screen (the world is endless, so the list keeps growing).
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var b := float(Terrain.BLOCK_SIZE)
	for rect in _terrain.shops:
		var center := _terrain.cell_center(rect.position)
		if view.grow(b * 4.0).has_point(center):
			_draw_shop(rect)


## Props a shop can have, one per cave column besides the seller's; shared
## junk (CampJunk.Floor) mixes in too.
enum Prop { BARREL, CRATES, TIRE, SKULL_POLE, GEAR, SCRAP_HEAP }
const JUNK: Array[int] = [CampJunk.Floor.WRECK, CampJunk.Floor.TVS, CampJunk.Floor.ROCKET, CampJunk.Floor.FLAG, CampJunk.Floor.SPEAKERS]


func _draw_shop(rect: Rect2i) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var anchor := rect.position
	var center := to_local(_terrain.cell_center(anchor))
	var floor_y := center.y + b / 2.0
	var t := _time + float(anchor.x * 7 + anchor.y * 13) * 0.37
	var cave := _terrain.shop_cave(rect)
	var columns := Terrain.cave_columns(cave)
	CampFx.glow(self, Vector2(center.x, floor_y - 40), W.NEON, t, 110.0)
	CampFx.motes(self, Vector2(center.x, floor_y - 40), W.BLAZE, t)
	CampFx.roof_junk(self, anchor, cave, center, t, W.NEON)
	# Props: shuffled per shop, one per column (the seller's column has none).
	var props: Array = Prop.values()
	for j in JUNK:
		props.append(-1 - j)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(anchor)
	for i in range(props.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = props[i]
		props[i] = props[j]
		props[j] = swap
	var k := 0
	for x in columns:
		if x == anchor.x:
			continue
		var height := cave.filter(func(c: Vector2i) -> bool: return c.x == x).size()
		var base := Vector2(center.x + (x - anchor.x) * b, floor_y)
		var prop: int = props[k % props.size()]
		if prop < 0:
			CampJunk.ground(self, -1 - prop, base, height, t + k, W.NEON)
		else:
			_draw_prop(prop, base, height, t + k)
		k += 1
	# Neon sign hung from the roof above the seller.
	var roof := floor_y - 3.0 * b
	var sign_at := Vector2(center.x, roof + b * 0.95)
	for dx: float in [-50.0, 50.0]:
		draw_line(Vector2(center.x + dx, roof), sign_at + Vector2(dx, -18), W.CHROME.darkened(0.4), 2.0)
	draw_set_transform(Vector2.ZERO)
	_draw_sign(sign_at, t, 0.62)
	# The seller behind his counter.
	var counter := Rect2(center.x - 30, floor_y - 30, 60, 30)
	_draw_mole(Vector2(center.x, counter.position.y - 12), t)
	W.hazard_stripes(self, counter, 9.0, t * 20.0)
	draw_rect(Rect2(counter.position - Vector2(3, 4), Vector2(counter.size.x + 6, 6)), W.SCRAP.lightened(0.15))
	for i in 3:
		draw_circle(Vector2(counter.position.x + 8 + i * 6, counter.position.y - 6 - (i % 2) * 4), 4, W.BLAZE)
	CampFx.disco(self, Vector2(center.x - 50, roof), b * 1.3, t)
	CampFx.arrow(self, Vector2(center.x, floor_y - 74), W.NEON, t)
	CampFx.shout(self, Vector2(center.x + 54, floor_y - 66), SHOUTS, t, W.NEON)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.BARREL:
			var glow := 0.8 + 0.2 * sin(t * 17.0) * sin(t * 5.0)
			for i in 4:
				draw_circle(base + Vector2(0, -50), b * (1.2 - i * 0.22) * glow, Color(W.FIRE, 0.05 + i * 0.02))
			var barrel := Rect2(base.x - 15, base.y - 38, 30, 38)
			draw_rect(barrel, W.RUST.darkened(0.15))
			for band_y: float in [barrel.position.y + 6, barrel.end.y - 9]:
				draw_rect(Rect2(barrel.position.x - 1, band_y, 32, 4), W.RUST_DARK)
			W.flame(self, Vector2(base.x, barrel.position.y + 2), 28.0, 36.0, t, base.x)
			for i in 5:
				var phase := fposmod(t * 0.7 + i / 5.0, 1.0)
				var ember := Vector2(base.x + sin(t * 2.0 + i * 1.7) * 12.0 * phase, barrel.position.y - phase * 70.0 * height)
				draw_circle(ember, 2.2 * (1.0 - phase) + 0.8, Color(W.BLAZE, 1.0 - phase))
		Prop.CRATES:
			for i in mini(height, 2):
				var crate := Rect2(base.x - 26 + i * 8, base.y - 32 - i * 32, 44, 32)
				draw_rect(crate, Color(0.5, 0.33, 0.17))
				draw_rect(crate, Color(0.25, 0.15, 0.08), false, 2.0)
				draw_line(crate.position, crate.end, Color(0.3, 0.19, 0.1), 2.0)
			# Parts sticking out of the top crate.
			draw_set_transform(base + Vector2(4, -32 * mini(height, 2) - 2), sin(t * 2.0) * 0.1, Vector2.ONE * 0.4)
			_draw_drill_bit(Vector2.ZERO, W.FIRE)
			draw_set_transform(base + Vector2(-12, -32 * mini(height, 2) - 2), 0.3, Vector2.ONE * 0.4)
			_draw_can(Vector2.ZERO, W.BLOOD)
			draw_set_transform(Vector2.ZERO)
		Prop.TIRE:
			var tire := base + Vector2(0, -22)
			for i in 10:
				var a := TAU * i / 10.0 + t * 0.3
				draw_colored_polygon(PackedVector2Array([tire + Vector2.from_angle(a - 0.15) * 15.0,
						tire + Vector2.from_angle(a + 0.15) * 15.0, tire + Vector2.from_angle(a) * 22.0]), W.CHROME.darkened(0.3))
			draw_circle(tire, 16, Color(0.1, 0.1, 0.1))
			draw_circle(tire, 7, W.SCRAP)
		Prop.SKULL_POLE:
			var top := base.y - b * minf(height, 2) * 0.8
			draw_rect(Rect2(base.x - 2, top, 4, base.y - top), W.SCRAP.lightened(0.1))
			_draw_skull(Vector2(base.x, top - 4), 0.8)
			for i in 3:
				var on := fposmod(t * 2.0 - i * 0.4, 1.6) < 1.0
				draw_circle(Vector2(base.x, top + 16 + i * 12), 3.5, W.NEON if on else W.NEON.darkened(0.7))
		Prop.GEAR:
			var pivot := Vector2(base.x, base.y - b * height)
			var swing := sin(t * 2.6) * 0.5
			var gear := pivot + Vector2.from_angle(PI / 2.0 + swing) * minf(40.0 * height, 60.0)
			for i in 6:
				draw_circle(pivot.lerp(gear, i / 6.0), 2.2, W.CHROME.darkened(0.4))
			_draw_gear(gear, 10.0, t * 3.0)
			draw_set_transform(base, 0.0, Vector2.ONE * 0.5)
			_draw_plate(Vector2.ZERO, Color(0.45, 0.9, 0.45))
			draw_set_transform(Vector2.ZERO)
		Prop.SCRAP_HEAP:
			var heap := PackedVector2Array([base + Vector2(-34, 0), base + Vector2(-20, -18), base + Vector2(-4, -26),
					base + Vector2(14, -16), base + Vector2(32, 0)])
			draw_colored_polygon(heap, W.RUST_DARK)
			draw_line(base + Vector2(-24, -10), base + Vector2(10, -24), W.CHROME.darkened(0.3), 4.0)
			draw_line(base + Vector2(-8, -20), base + Vector2(22, -6), W.RUST, 5.0)
			_draw_gear(base + Vector2(-16, -14), 7.0, 0.4)
			draw_set_transform(base + Vector2(14, -14), 0.0, Vector2.ONE * 0.35)
			_draw_drop(Vector2.ZERO, W.BLAZE)
			draw_set_transform(Vector2.ZERO)


func _draw_sign(center: Vector2, t: float, scale := 1.0) -> void:
	var jitter := Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)) if fposmod(t, 3.1) < 0.25 else Vector2.ZERO
	draw_set_transform(center + jitter, -0.09 + sin(t * 1.3) * 0.02, Vector2.ONE * scale)
	var board := Rect2(-112, -30, 224, 44)
	# Posts holding it up.
	for px: float in [-80.0, 80.0]:
		draw_rect(Rect2(px - 3, board.end.y - 2, 6, 26), W.SCRAP)
	draw_rect(board.grow(5), W.OIL)
	W.hazard_stripes(self, Rect2(board.position - Vector2(5, 5), Vector2(board.size.x + 10, 5)), 8.0)
	W.hazard_stripes(self, Rect2(Vector2(board.position.x - 5, board.end.y), Vector2(board.size.x + 10, 5)), 8.0)
	draw_rect(board, Color(0.12, 0.05, 0.08))
	for p: Vector2 in [board.position + Vector2(6, 6), Vector2(board.end.x - 6, board.position.y + 6),
			Vector2(board.position.x + 6, board.end.y - 6), board.end - Vector2(6, 6)]:
		W.rivet(self, p, 2.5)
	# Neon letters, each flickering on its own; the odd one dies now and then.
	var font := W.title_font()
	var size := 26
	var total := font.get_string_size(SIGN_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := -total / 2.0
	for i in SIGN_TEXT.length():
		var ch := SIGN_TEXT[i]
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var dead := fposmod(t * 1.7 + i * 0.83, 5.0) < 0.35 and (i == 2 or i == 7)
		var col := W.NEON if i < 5 else W.NEON_CYAN
		var pos := Vector2(x, 2 + sin(t * 8.0 + i) * 1.2)
		if not dead:
			draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, 0.35))
			draw_string_outline(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(col, 0.3))
			draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col.lightened(0.45))
		else:
			draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col.darkened(0.75))
		x += w
	draw_set_transform(Vector2.ZERO)


## The trader: a mole with a red mohawk and goggles, grinning, bobbing and
## twitching, waving a wrench.
func _draw_mole(at: Vector2, t: float) -> void:
	var bob := absf(sin(t * 6.0)) * -5.0
	var twitch := 0.25 * sin(t * 13.0) * signf(sin(t * 1.9))
	var head := at + Vector2(0, bob)
	# Waving arm with a wrench.
	var shoulder := head + Vector2(16, 14)
	var hand := shoulder + Vector2.from_angle(-1.2 + sin(t * 9.0) * 0.6) * 22.0
	draw_line(shoulder, hand, MOLE, 6.0)
	draw_set_transform(hand, -1.2 + sin(t * 9.0) * 0.6)
	draw_rect(Rect2(0, -2.5, 16, 5), W.CHROME.darkened(0.2))
	draw_circle(Vector2(18, 0), 5, W.CHROME.darkened(0.2))
	draw_circle(Vector2(20, 0), 2.5, Color(0.12, 0.05, 0.08))
	draw_set_transform(head, twitch)
	draw_circle(Vector2(0, 16), 20, MOLE.darkened(0.15))
	draw_circle(Vector2.ZERO, 16, MOLE)
	# Mohawk.
	for k in 5:
		var sx := -8.0 + k * 4.0
		var h := 12.0 + (2 - absi(k - 2)) * 4.0 + sin(t * 20.0 + k) * 1.5
		draw_colored_polygon(PackedVector2Array([Vector2(sx - 3, -13), Vector2(sx + 3, -13), Vector2(sx + 1, -13 - h)]),
				W.BLOOD if k % 2 == 0 else W.FIRE)
	# Goggles (one cracked) and a wild grin.
	draw_line(Vector2(-16, -4), Vector2(16, -4), Color(0.15, 0.12, 0.1), 3.0)
	for side: float in [-6.0, 6.0]:
		draw_circle(Vector2(side, -4), 6, W.SCRAP)
		draw_circle(Vector2(side, -4), 4, W.NEON_CYAN if side < 0 else Color(1, 0.9, 0.3))
	draw_line(Vector2(5, -8), Vector2(8, -1), Color(0.1, 0.1, 0.1), 1.0)
	draw_circle(Vector2(0, 5), 3.5, MOLE_NOSE)
	draw_rect(Rect2(-7, 9, 14, 5), Color(0.15, 0.03, 0.03))
	for k in 4:
		draw_rect(Rect2(-6 + k * 3.5, 9, 2.5, 2.5), Color(1, 0.95, 0.8))
	draw_set_transform(Vector2.ZERO)


func _draw_skull(at: Vector2, s: float) -> void:
	var bone := Color(0.9, 0.86, 0.74)
	draw_circle(at, 10 * s, bone)
	draw_rect(Rect2(at + Vector2(-6, 5) * s, Vector2(12, 7) * s), bone)
	for side: float in [-4.0, 4.0]:
		draw_circle(at + Vector2(side, 0) * s, 3 * s, Color(0.08, 0.05, 0.04))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-1.5, 4) * s, at + Vector2(1.5, 4) * s, at + Vector2(0, 1.5) * s]),
			Color(0.08, 0.05, 0.04))
	for k in 3:
		draw_line(at + Vector2(-3 + k * 3, 8) * s, at + Vector2(-3 + k * 3, 12) * s, Color(0.3, 0.25, 0.2), 1.0)


func _draw_gear(at: Vector2, r: float, angle: float) -> void:
	for k in 8:
		var a := angle + TAU * k / 8.0
		draw_set_transform(at + Vector2.from_angle(a) * r, a)
		draw_rect(Rect2(-2, -3, 6, 6), W.CHROME.darkened(0.25))
	draw_set_transform(Vector2.ZERO)
	draw_circle(at, r, W.CHROME.darkened(0.25))
	draw_circle(at, r * 0.4, W.OIL)


func _draw_drop(base: Vector2, color: Color) -> void:
	draw_circle(base + Vector2(0, -14), 13, color.darkened(0.35))
	draw_colored_polygon(PackedVector2Array([base + Vector2(-12, -18), base + Vector2(12, -18),
			base + Vector2(0, -44)]), color.darkened(0.35))
	draw_circle(base + Vector2(0, -14), 10, color)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-9, -18), base + Vector2(9, -18),
			base + Vector2(0, -39)]), color)
	draw_circle(base + Vector2(-4, -17), 3, Color(1, 1, 1, 0.8))


func _draw_drill_bit(base: Vector2, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([base + Vector2(-14, 0), base + Vector2(14, 0),
			base + Vector2(0, -44)]), color)
	for k in 3:
		draw_line(base + Vector2(-11 + k * 3, -8 - k * 11), base + Vector2(8 - k * 3, -14 - k * 11), color.darkened(0.4), 3.0)


func _draw_can(base: Vector2, color: Color) -> void:
	draw_rect(Rect2(base + Vector2(-14, -36), Vector2(28, 36)), color.darkened(0.4))
	draw_rect(Rect2(base + Vector2(-11, -33), Vector2(22, 30)), color)
	draw_rect(Rect2(base + Vector2(2, -44), Vector2(8, 8)), Color(0.25, 0.25, 0.25))


func _draw_plate(base: Vector2, color: Color) -> void:
	var pts := PackedVector2Array([base + Vector2(-16, -38), base + Vector2(16, -38),
			base + Vector2(16, -14), base + Vector2(0, 0), base + Vector2(-16, -14)])
	draw_colored_polygon(pts, color.darkened(0.35))
	draw_colored_polygon(PackedVector2Array([base + Vector2(-11, -33), base + Vector2(11, -33),
			base + Vector2(11, -16), base + Vector2(0, -6), base + Vector2(-11, -16)]), color)
