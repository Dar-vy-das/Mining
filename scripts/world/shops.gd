class_name Shops
extends Node2D
## Draws a trader's stall in every shop cave (Terrain.shops): plank wall,
## striped awning, SHOP sign, counter with parts, a mole shopkeeper and a
## flickering lantern. Sits behind the car. Placeholder art drawn in code.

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
	queue_redraw()


func _on_shops_changed(_arg: Variant = null) -> void:
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _terrain and not _terrain.shops.is_empty():
		queue_redraw()


func _draw() -> void:
	if _terrain == null:
		return
	for rect in _terrain.shops:
		_draw_shop(rect)


func _draw_shop(rect: Rect2i) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var top_left := to_local(_terrain.cell_center(rect.position)) - Vector2.ONE * b / 2.0
	var size := Vector2(rect.size) * b
	var floor_y := top_left.y + size.y
	var cx := top_left.x + size.x / 2.0

	# Warm lantern light filling the cave.
	var flicker := 0.85 + 0.1 * sin(_time * 9.0) + 0.05 * sin(_time * 23.0)
	var lamp := Vector2(cx + b * 2.1, top_left.y + b * 1.1)
	for i in 5:
		draw_circle(lamp, b * (3.2 - i * 0.55) * flicker, Color(GLOW, 0.05 + i * 0.015))

	# Back wall of planks.
	var wall := Rect2(cx - b * 2.2, top_left.y + b * 0.9, b * 4.4, floor_y - top_left.y - b * 0.9)
	draw_rect(wall, WOOD_DARK)
	var plank := wall.size.x / 6.0
	for i in 6:
		var r := Rect2(wall.position.x + i * plank + 2, wall.position.y, plank - 4, wall.size.y)
		draw_rect(r, WOOD if i % 2 == 0 else WOOD.darkened(0.08))
		draw_rect(Rect2(r.position.x + plank * 0.4, r.position.y + 14, 4, 4), WOOD_DARK)
	# Posts.
	for x: float in [wall.position.x - 8, wall.end.x - 8]:
		draw_rect(Rect2(x, wall.position.y - 10, 16, wall.size.y + 10), WOOD_LIGHT.darkened(0.2))

	# Shelf with parts on the wall: gear, drill bit, fuel can, armor plate.
	var shelf_y := wall.position.y + b * 1.05
	draw_rect(Rect2(wall.position.x + 16, shelf_y, wall.size.x - 32, 8), WOOD_LIGHT)
	_draw_gear(Vector2(cx - b * 1.45, shelf_y - 20), 16, Color(0.35, 0.75, 1))
	_draw_drill_bit(Vector2(cx - b * 0.5, shelf_y), Color(1, 0.55, 0.2))
	_draw_can(Vector2(cx + b * 0.5, shelf_y), Color(0.95, 0.3, 0.25))
	_draw_plate(Vector2(cx + b * 1.45, shelf_y), Color(0.45, 0.9, 0.45))

	# Shopkeeper: a mole in goggles behind the counter.
	var counter_top := floor_y - b * 0.75
	var mole := Vector2(cx, counter_top - b * 0.28 + sin(_time * 2.2) * 3.0)
	draw_circle(mole + Vector2(0, b * 0.25), b * 0.42, MOLE.darkened(0.15))
	draw_circle(mole, b * 0.32, MOLE)
	draw_circle(mole + Vector2(-12, -6), 9, Color(0.2, 0.2, 0.22))
	draw_circle(mole + Vector2(12, -6), 9, Color(0.2, 0.2, 0.22))
	draw_circle(mole + Vector2(-12, -6), 6, Color(0.7, 0.9, 1.0))
	draw_circle(mole + Vector2(12, -6), 6, Color(0.7, 0.9, 1.0))
	draw_line(mole + Vector2(-26, -8), mole + Vector2(26, -8), Color(0.2, 0.2, 0.22), 3.0)
	draw_circle(mole + Vector2(0, 8), 6, MOLE_NOSE)

	# Counter.
	var counter := Rect2(cx - b * 1.6, counter_top, b * 3.2, b * 0.75)
	draw_rect(counter, WOOD)
	draw_rect(Rect2(counter.position, Vector2(counter.size.x, 12)), WOOD_LIGHT)
	for i in 3:
		draw_rect(Rect2(counter.position.x + 10, counter.position.y + 22 + i * 14, counter.size.x - 20, 3), WOOD_DARK)
	# Coins on the counter.
	for k in 3:
		draw_circle(Vector2(counter.position.x + 30 + k * 10, counter_top - 4 - k * 5), 8, Color(1, 0.82, 0.2))
		draw_circle(Vector2(counter.position.x + 30 + k * 10, counter_top - 4 - k * 5), 5, Color(1, 0.92, 0.5))

	# Striped awning with a scalloped edge.
	var awning_y := wall.position.y - 6
	var stripes := 8
	var stripe := (wall.size.x + 40) / stripes
	for i in stripes:
		var x := wall.position.x - 20 + i * stripe
		var col := AWNING_A if i % 2 == 0 else AWNING_B
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + 6, awning_y - 26), Vector2(x + stripe + 6, awning_y - 26),
			Vector2(x + stripe, awning_y + 10), Vector2(x, awning_y + 10)]), col)
		draw_circle(Vector2(x + stripe / 2.0, awning_y + 10), stripe / 2.0, col)

	# Hanging sign.
	var sign_rect := Rect2(cx - 78, top_left.y + 6, 156, 44)
	draw_line(Vector2(sign_rect.position.x + 20, sign_rect.end.y), Vector2(sign_rect.position.x + 20, awning_y - 26), WOOD_DARK, 3.0)
	draw_line(Vector2(sign_rect.end.x - 20, sign_rect.end.y), Vector2(sign_rect.end.x - 20, awning_y - 26), WOOD_DARK, 3.0)
	draw_rect(sign_rect.grow(4), WOOD_DARK)
	draw_rect(sign_rect, WOOD_LIGHT)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(sign_rect.position.x, sign_rect.end.y - 9), "SHOP",
			HORIZONTAL_ALIGNMENT_CENTER, sign_rect.size.x, 34, Color(0.25, 0.12, 0.04))

	# Lantern on a hook.
	draw_line(lamp + Vector2(0, -30), lamp + Vector2(0, -14), Color(0.2, 0.2, 0.2), 3.0)
	draw_rect(Rect2(lamp + Vector2(-12, -14), Vector2(24, 30)), Color(0.2, 0.2, 0.22))
	draw_rect(Rect2(lamp + Vector2(-8, -10), Vector2(16, 22)), GLOW.lightened(0.3 * flicker))

	# Crates beside the stall.
	for c: Rect2 in [Rect2(top_left.x + 16, floor_y - 56, 56, 56), Rect2(top_left.x + 28, floor_y - 96, 40, 40),
			Rect2(top_left.x + size.x - 76, floor_y - 52, 60, 52)]:
		draw_rect(c, WOOD_DARK)
		draw_rect(c.grow(-5), WOOD)
		draw_line(c.position + Vector2(5, 5), c.end - Vector2(5, 5), WOOD_DARK, 4.0)


func _draw_gear(at: Vector2, r: float, color: Color) -> void:
	for k in 8:
		var dir := Vector2.from_angle(TAU * k / 8.0)
		draw_line(at, at + dir * (r + 6), color.darkened(0.3), 8.0)
	draw_circle(at, r, color)
	draw_circle(at, r * 0.4, color.darkened(0.5))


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
