class_name Shops
extends Node2D
## Draws the Crazy Shop in every shop cave (Terrain.shops): a jury-rigged
## scrap shack of rusty corrugated sheets under a spiked hazard-striped awning,
## a flickering neon CRAZY SHOP sign jutting into the rock above, blinking
## bulbs, a burning oil barrel spitting embers, a gear swinging on a chain,
## a skull on a pole and a twitchy mohawked mole trader waving a wrench over
## a scrap counter. Sits behind the car. Placeholder art drawn in code.
## A shop the worm eats (Terrain.shop_destroyed) vanishes in a burst of debris.

const W := preload("res://scripts/ui/wasteland.gd")
const MOLE := Color(0.33, 0.25, 0.24)
const MOLE_NOSE := Color(0.95, 0.55, 0.6)
const SIGN_TEXT := "CRAZY SHOP"

var _terrain: Terrain
var _time := 0.0


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	if not terrain.shop_placed.is_connected(_on_shops_changed):
		terrain.shop_placed.connect(_on_shops_changed)
		terrain.rows_pruned.connect(_on_shops_changed)
		terrain.shop_destroyed.connect(_on_shop_destroyed)
	queue_redraw()


func _on_shops_changed(_arg: Variant = null) -> void:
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
		var top_left := _terrain.cell_center(rect.position) - Vector2.ONE * b / 2.0
		if view.grow(b * 2.0).intersects(Rect2(top_left, Vector2(rect.size) * b)):
			_draw_shop(rect)


func _draw_shop(rect: Rect2i) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var tl := to_local(_terrain.cell_center(rect.position)) - Vector2.ONE * b / 2.0
	var size := Vector2(rect.size) * b
	var floor_y := tl.y + size.y
	var cx := tl.x + size.x / 2.0
	# Each shop twitches on its own rhythm.
	var t := _time + float(rect.position.x * 7 + rect.position.y * 13) * 0.37

	# Fire glow from the barrel filling the pocket.
	var barrel := Vector2(tl.x + 30, floor_y)
	var glow := 0.8 + 0.2 * sin(t * 17.0) * sin(t * 5.0)
	for i in 4:
		draw_circle(barrel + Vector2(10, -50), b * (1.7 - i * 0.32) * glow, Color(W.FIRE, 0.05 + i * 0.02))

	# Back wall: corrugated sheets of mismatched rust, patched and riveted.
	var wall := Rect2(tl.x + 4, tl.y + 34, size.x - 8, size.y - 34)
	draw_rect(wall, W.RUST_DARK)
	var ridge := 10.0
	var x := wall.position.x
	var sheet := 0
	while x < wall.end.x:
		var shade := W.RUST if sheet % 3 != 1 else W.RUST.darkened(0.25)
		if sheet % 5 == 3:
			shade = Color(0.35, 0.4, 0.42)  # a stray grey sheet
		var w := minf(ridge, wall.end.x - x)
		draw_rect(Rect2(x, wall.position.y, w, wall.size.y), shade)
		draw_rect(Rect2(x, wall.position.y, 2, wall.size.y), shade.lightened(0.18))
		x += ridge
		if int((x - wall.position.x) / ridge) % 6 == 0:
			sheet += 1
	draw_rect(Rect2(wall.position.x + 60, wall.position.y + 24, 46, 30), W.SCRAP)
	for p: Vector2 in [Vector2(63, 27), Vector2(103, 27), Vector2(63, 51), Vector2(103, 51)]:
		W.rivet(self, wall.position + p, 2.5)
	for i in 4:
		W.rivet(self, Vector2(wall.position.x + 8 + i * (wall.size.x - 16) / 3.0, wall.position.y + 8), 2.5)

	# Shelf of parts: drill bit, armor plate, fuel can, fuel drop.
	var shelf_y := wall.position.y + 50
	draw_rect(Rect2(wall.position.x + 110, shelf_y, wall.size.x - 120, 5), W.SCRAP.lightened(0.2))
	for k in 4:
		var at := Vector2(wall.position.x + 116 + (wall.size.x - 132) * (k + 0.5) / 4.0, shelf_y)
		draw_set_transform(at + Vector2(0, sin(t * 6.0 + k) * 1.5), sin(t * 3.0 + k * 2.0) * 0.15, Vector2.ONE * 0.45)
		match k:
			0: _draw_drill_bit(Vector2.ZERO, W.FIRE)
			1: _draw_plate(Vector2.ZERO, Color(0.45, 0.9, 0.45))
			2: _draw_can(Vector2.ZERO, W.BLOOD)
			3: _draw_drop(Vector2.ZERO, W.BLAZE)
	draw_set_transform(Vector2.ZERO)

	# Gear swinging on a chain from the awning.
	var pivot := Vector2(tl.x + 92, wall.position.y + 6)
	var swing := sin(t * 2.6) * 0.5
	var gear := pivot + Vector2.from_angle(PI / 2.0 + swing) * 40.0
	for i in 6:
		draw_circle(pivot.lerp(gear, i / 6.0), 2.2, W.CHROME.darkened(0.4))
	_draw_gear(gear, 10.0, t * 3.0)

	# Counter of scrap and hazard stripes (right tile), mole trader behind it.
	var counter := Rect2(tl.x + size.x - b + 2, floor_y - 34, b - 10, 34)
	_draw_mole(Vector2(counter.get_center().x, counter.position.y - 12), t)
	W.hazard_stripes(self, counter, 9.0, t * 20.0)
	draw_rect(Rect2(counter.position - Vector2(2, 4), Vector2(counter.size.x + 4, 6)), W.SCRAP.lightened(0.15))
	for k in 3:
		draw_circle(Vector2(counter.position.x + 10 + k * 6, counter.position.y - 6 - (k % 2) * 4), 4, W.BLAZE)

	# Spiked tire leaning on the wall.
	var tire := Vector2(tl.x + 112, floor_y - 16)
	for k in 10:
		var a := TAU * k / 10.0 + 0.2
		draw_colored_polygon(PackedVector2Array([tire + Vector2.from_angle(a - 0.15) * 15.0,
				tire + Vector2.from_angle(a + 0.15) * 15.0, tire + Vector2.from_angle(a) * 22.0]), W.CHROME.darkened(0.3))
	draw_circle(tire, 16, Color(0.1, 0.1, 0.1))
	draw_circle(tire, 7, W.SCRAP)

	# Burning oil barrel with embers.
	var barrel_rect := Rect2(barrel.x - 15, floor_y - 38, 30, 38)
	draw_rect(barrel_rect, W.RUST.darkened(0.15))
	for band_y: float in [barrel_rect.position.y + 6, barrel_rect.end.y - 9]:
		draw_rect(Rect2(barrel_rect.position.x - 1, band_y, 32, 4), W.RUST_DARK)
	draw_rect(Rect2(barrel_rect.position.x + 4, barrel_rect.position.y, 4, 38), Color(1, 1, 1, 0.08))
	W.flame(self, Vector2(barrel.x, barrel_rect.position.y + 2), 30.0, 40.0, t, rect.position.x)
	for k in 6:
		var phase := fposmod(t * 0.7 + k / 6.0, 1.0)
		var ember := Vector2(barrel.x + sin(t * 2.0 + k * 1.7) * 14.0 * phase, barrel_rect.position.y - phase * 110.0)
		draw_circle(ember, 2.5 * (1.0 - phase) + 0.8, Color(W.BLAZE, 1.0 - phase))

	# Skull on a pole (left edge).
	var pole_x := tl.x + 6
	draw_rect(Rect2(pole_x - 2, tl.y + 20, 4, size.y - 20), W.SCRAP.lightened(0.1))
	_draw_skull(Vector2(pole_x, tl.y + 16), 0.8)

	# Awning: hazard stripes with a row of spikes hanging off it.
	var awning := Rect2(tl.x - 4, wall.position.y - 6, size.x + 8, 14)
	W.hazard_stripes(self, awning, 12.0)
	draw_rect(Rect2(awning.position.x, awning.end.y, awning.size.x, 3), Color(0, 0, 0, 0.6))
	var spikes := 14
	for k in spikes:
		var sx := awning.position.x + (k + 0.5) * awning.size.x / spikes
		draw_colored_polygon(PackedVector2Array([Vector2(sx - 5, awning.end.y), Vector2(sx + 5, awning.end.y),
				Vector2(sx, awning.end.y + 9 + (k % 3) * 3)]), W.CHROME.darkened(0.25))
	# Blinking bulbs along the awning.
	for k in 7:
		var on := fposmod(t * 3.0 - k * 0.5, 2.0) < 1.2
		var bulb := Vector2(awning.position.x + 12 + k * (awning.size.x - 24) / 6.0, awning.position.y - 3)
		var col: Color = [W.NEON, W.BLAZE, W.NEON_CYAN][k % 3]
		if on:
			draw_circle(bulb, 9, Color(col, 0.25))
		draw_circle(bulb, 4, col if on else col.darkened(0.7))

	# Neon sign jutting up into the rock, tilted and buzzing.
	_draw_sign(Vector2(cx + 4, tl.y - 6), t)


func _draw_sign(center: Vector2, t: float) -> void:
	var jitter := Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)) if fposmod(t, 3.1) < 0.25 else Vector2.ZERO
	draw_set_transform(center + jitter, -0.09 + sin(t * 1.3) * 0.02)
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
