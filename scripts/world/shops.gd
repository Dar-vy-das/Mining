class_name Shops
extends Node2D
## Draws a trader's stall in every shop cave (Terrain.shops): plank wall,
## striped awning, SHOP sign, counter with parts, a mole shopkeeper and a
## flickering lantern. Sits behind the car. Placeholder art drawn in code.
## A shop the worm eats (Terrain.shop_destroyed) vanishes in a burst of debris.

const WOOD := Color(0.45, 0.28, 0.14)
const WOOD_DARK := Color(0.28, 0.17, 0.08)
const WOOD_LIGHT := Color(0.6, 0.4, 0.2)
const AWNING_A := Color(0.78, 0.2, 0.16)
const AWNING_B := Color(0.95, 0.88, 0.7)
const GLOW := Color(1.0, 0.72, 0.3)
const MOLE := Color(0.33, 0.25, 0.24)
const MOLE_NOSE := Color(0.95, 0.55, 0.6)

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
	Fx.burst(self, center, b * 1.6, WOOD_LIGHT, 0.5)
	Fx.burst(self, center + Vector2(-b * 0.6, 10), b * 0.8, AWNING_A, 0.4)
	Fx.burst(self, center + Vector2(b * 0.6, -10), b * 0.8, GLOW, 0.4)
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
	var right_x := tl.x + size.x  # right edge

	# Warm lantern light filling the pocket.
	var flicker := 0.85 + 0.1 * sin(_time * 9.0) + 0.05 * sin(_time * 23.0)
	var lamp := Vector2(tl.x + 26, tl.y + 70)
	for i in 4:
		draw_circle(lamp + Vector2(b * 0.8, 0), b * (1.6 - i * 0.3) * flicker, Color(GLOW, 0.05 + i * 0.015))

	# Back wall of planks.
	var wall := Rect2(tl.x + 6, tl.y + 40, size.x - 12, size.y - 40)
	draw_rect(wall, WOOD_DARK)
	var planks := 5
	var plank := wall.size.x / planks
	for i in planks:
		var r := Rect2(wall.position.x + i * plank + 2, wall.position.y, plank - 4, wall.size.y)
		draw_rect(r, WOOD if i % 2 == 0 else WOOD.darkened(0.08))
	for x: float in [wall.position.x - 4, wall.end.x - 6]:
		draw_rect(Rect2(x, wall.position.y - 6, 10, wall.size.y + 6), WOOD_LIGHT.darkened(0.2))

	# Shelf with the four parts: drill bit, armor plate, fuel can, fuel drop.
	var shelf_y := wall.position.y + 44
	draw_rect(Rect2(wall.position.x + 10, shelf_y, wall.size.x - 20, 5), WOOD_LIGHT)
	var icons := 4
	for k in icons:
		var at := Vector2(wall.position.x + 10 + (wall.size.x - 20) * (k + 0.5) / icons, shelf_y)
		draw_set_transform(at, 0.0, Vector2.ONE * 0.55)
		match k:
			0: _draw_drill_bit(Vector2.ZERO, Color(1, 0.55, 0.2))
			1: _draw_plate(Vector2.ZERO, Color(0.45, 0.9, 0.45))
			2: _draw_can(Vector2.ZERO, Color(0.95, 0.3, 0.25))
			3: _draw_drop(Vector2.ZERO, Color(1, 0.75, 0.2))
	draw_set_transform(Vector2.ZERO)

	# Shopkeeper: a small mole in goggles behind the counter (right tile).
	var counter := Rect2(right_x - b + 4, floor_y - 34, b - 12, 34)
	var mole := Vector2(counter.get_center().x, counter.position.y - 12 + sin(_time * 2.2) * 2.0)
	draw_circle(mole + Vector2(0, 14), 20, MOLE.darkened(0.15))
	draw_circle(mole, 16, MOLE)
	for side: float in [-6.0, 6.0]:
		draw_circle(mole + Vector2(side, -4), 5, Color(0.2, 0.2, 0.22))
		draw_circle(mole + Vector2(side, -4), 3, Color(0.7, 0.9, 1.0))
	draw_line(mole + Vector2(-14, -5), mole + Vector2(14, -5), Color(0.2, 0.2, 0.22), 2.0)
	draw_circle(mole + Vector2(0, 5), 3.5, MOLE_NOSE)
	draw_rect(counter, WOOD)
	draw_rect(Rect2(counter.position, Vector2(counter.size.x, 7)), WOOD_LIGHT)
	draw_rect(Rect2(counter.position.x + 6, counter.position.y + 16, counter.size.x - 12, 3), WOOD_DARK)
	for k in 2:
		draw_circle(Vector2(counter.position.x + 12 + k * 7, counter.position.y - 3 - k * 4), 5, Color(1, 0.82, 0.2))

	# Small crate (left tile).
	var crate := Rect2(tl.x + 12, floor_y - 30, 34, 30)
	draw_rect(crate, WOOD_DARK)
	draw_rect(crate.grow(-3), WOOD)
	draw_line(crate.position + Vector2(3, 3), crate.end - Vector2(3, 3), WOOD_DARK, 3.0)

	# Striped awning with a scalloped edge.
	var awning_y := wall.position.y
	var stripes := 6
	var stripe := (size.x - 4) / stripes
	for i in stripes:
		var x := tl.x + 2 + i * stripe
		var col := AWNING_A if i % 2 == 0 else AWNING_B
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + 3, awning_y - 14), Vector2(x + stripe + 3, awning_y - 14),
			Vector2(x + stripe, awning_y + 6), Vector2(x, awning_y + 6)]), col)
		draw_circle(Vector2(x + stripe / 2.0, awning_y + 6), stripe / 2.0, col)

	# Sign above the awning.
	var sign_rect := Rect2(cx - 46, tl.y + 3, 92, 24)
	draw_rect(sign_rect.grow(3), WOOD_DARK)
	draw_rect(sign_rect, WOOD_LIGHT)
	draw_string(ThemeDB.fallback_font, Vector2(sign_rect.position.x, sign_rect.end.y - 5), "SHOP",
			HORIZONTAL_ALIGNMENT_CENTER, sign_rect.size.x, 20, Color(0.25, 0.12, 0.04))

	# Lantern on the left post.
	draw_rect(Rect2(lamp + Vector2(-7, -9), Vector2(14, 18)), Color(0.2, 0.2, 0.22))
	draw_rect(Rect2(lamp + Vector2(-4, -6), Vector2(8, 12)), GLOW.lightened(0.3 * flicker))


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
