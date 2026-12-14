class_name ItemIcon
extends Control
## Draws one item (placeholder art in code): a crystal as a faceted gem, an
## ore as a cluster of nuggets, a bar as a stamped ingot, in the item's
## colour (Items.color) with a dark outline and a glint.

var item: StringName:
	set(value):
		item = value
		queue_redraw()


func _init(p_item: StringName = &"", size_px := 48.0) -> void:
	item = p_item
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if item != &"":
		draw_item(self, size / 2.0, minf(size.x, size.y), item)


## Draws `id` on `canvas`, centred on `at`, fitting a `px` square.
static func draw_item(canvas: CanvasItem, at: Vector2, px: float, id: StringName) -> void:
	var color := Items.color(id)
	var outline := color.darkened(0.6)
	var s := px / 48.0
	if Items.is_bar(id):
		# A stamped ingot: trapezoid, lighter top face.
		var bar := PackedVector2Array([at + Vector2(-20, 10) * s, at + Vector2(20, 10) * s, at + Vector2(14, -8) * s, at + Vector2(-14, -8) * s])
		var top := PackedVector2Array([at + Vector2(-14, -8) * s, at + Vector2(14, -8) * s, at + Vector2(10, -14) * s, at + Vector2(-10, -14) * s])
		canvas.draw_colored_polygon(bar, outline)
		canvas.draw_colored_polygon(_shrink(bar, 0.86), color)
		canvas.draw_colored_polygon(top, color.lightened(0.35))
		canvas.draw_line(at + Vector2(-8, 1) * s, at + Vector2(8, 1) * s, color.darkened(0.3), 2.0 * s)
		canvas.draw_circle(at + Vector2(-9, -11) * s, 1.8 * s, Color(1, 1, 1, 0.9))
	elif Items.CRYSTALS.has(id):
		# A faceted gem: crown and pavilion, a facet line and a glint.
		var gem := PackedVector2Array([at + Vector2(-18, -6) * s, at + Vector2(-10, -16) * s, at + Vector2(10, -16) * s,
				at + Vector2(18, -6) * s, at + Vector2(0, 18) * s])
		canvas.draw_colored_polygon(gem, outline)
		canvas.draw_colored_polygon(_shrink(gem, 0.8), color)
		canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-12, -6) * s, at + Vector2(-7, -12) * s,
				at + Vector2(7, -12) * s, at + Vector2(12, -6) * s]), color.lightened(0.35))
		canvas.draw_line(at + Vector2(-12, -6) * s, at + Vector2(0, 13) * s, color.darkened(0.25), 1.5 * s)
		canvas.draw_line(at + Vector2(12, -6) * s, at + Vector2(0, 13) * s, color.darkened(0.25), 1.5 * s)
		canvas.draw_circle(at + Vector2(-6, -9) * s, 2.2 * s, Color(1, 1, 1, 0.95))
	else:
		# An ore: three nuggets in a cluster.
		for lump: Vector3 in [Vector3(-7, 4, 10), Vector3(8, 6, 8), Vector3(1, -7, 9)]:
			canvas.draw_circle(at + Vector2(lump.x, lump.y) * s, (lump.z + 2.0) * s, outline)
		for lump: Vector3 in [Vector3(-7, 4, 10), Vector3(8, 6, 8), Vector3(1, -7, 9)]:
			canvas.draw_circle(at + Vector2(lump.x, lump.y) * s, lump.z * s, color)
			canvas.draw_circle(at + Vector2(lump.x - lump.z * 0.35, lump.y - lump.z * 0.35) * s, lump.z * 0.3 * s, color.lightened(0.45))


static func _shrink(points: PackedVector2Array, f: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var center := Vector2.ZERO
	for p in points:
		center += p
	center /= points.size()
	for p in points:
		out.append(center + (p - center) * f)
	return out
