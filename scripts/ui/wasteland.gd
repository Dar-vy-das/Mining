class_name Wasteland
extends RefCounted
## The game's look: a scorched, scrap-built wasteland. Rust, sand, fire and
## hazard yellow on oily black; slanted, chunky buttons; riveted scrap panels;
## a heavy slanted title font. Every screen styles itself through here.

const OIL := Color(0.07, 0.055, 0.045)
const SCRAP := Color(0.24, 0.21, 0.18)
const RUST := Color(0.62, 0.27, 0.1)
const RUST_DARK := Color(0.36, 0.15, 0.06)
const SAND := Color(0.95, 0.78, 0.5)
const FIRE := Color(1.0, 0.48, 0.1)
const BLAZE := Color(1.0, 0.8, 0.25)
const BLOOD := Color(0.78, 0.12, 0.08)
const HAZARD := Color(0.98, 0.76, 0.08)
const CHROME := Color(0.78, 0.8, 0.83)
const NEON := Color(1.0, 0.25, 0.6)
const NEON_CYAN := Color(0.3, 1.0, 0.95)

## Slant of buttons and panels (StyleBoxFlat.skew).
const SKEW := Vector2(0.12, 0.0)

static var _title_font: FontVariation
static var _body_font: FontVariation


## Heavy, slanted font for titles and big numbers.
static func title_font() -> Font:
	if _title_font == null:
		_title_font = FontVariation.new()
		_title_font.base_font = ThemeDB.fallback_font
		_title_font.variation_embolden = 1.1
		_title_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)
		_title_font.spacing_glyph = 2
	return _title_font


## Bold font for body text and buttons.
static func body_font() -> Font:
	if _body_font == null:
		_body_font = FontVariation.new()
		_body_font.base_font = ThemeDB.fallback_font
		_body_font.variation_embolden = 0.5
	return _body_font


## Styles a label as a title: heavy slanted letters, thick black outline.
static func title(label: Label, size: int, color := FIRE) -> Label:
	label.add_theme_font_override(&"font", title_font())
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", maxi(6, size / 6))
	label.add_theme_color_override(&"font_shadow_color", Color(RUST_DARK, 0.9))
	label.add_theme_constant_override(&"shadow_offset_x", 4)
	label.add_theme_constant_override(&"shadow_offset_y", 5)
	return label


## Styles a label as body text.
static func text(label: Label, size: int, color := SAND) -> Label:
	label.add_theme_font_override(&"font", body_font())
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", maxi(4, size / 7))
	return label


## A riveted scrap-metal panel: oily plate, thick rust border, hard shadow.
static func panel(border := RUST, fill := OIL, slant := true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(fill, 0.96)
	box.border_color = border
	box.set_border_width_all(5)
	box.border_width_bottom = 9
	box.set_corner_radius_all(3)
	box.corner_radius_top_left = 14
	box.corner_radius_bottom_right = 14
	box.set_content_margin_all(18)
	box.shadow_color = Color(0, 0, 0, 0.6)
	box.shadow_size = 2
	box.shadow_offset = Vector2(6, 8)
	if slant:
		box.skew = SKEW
	return box


## Slanted, chunky button in `color`, darker when pressed, grey when disabled.
static func button(b: Button, color := RUST, font_size := 32) -> Button:
	b.add_theme_font_override(&"font", title_font())
	b.add_theme_font_size_override(&"font_size", font_size)
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(state, SAND.lightened(0.3))
	b.add_theme_color_override(&"font_disabled_color", Color(SAND, 0.35))
	b.add_theme_color_override(&"font_outline_color", Color.BLACK)
	b.add_theme_constant_override(&"outline_size", 8)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box := panel(color.darkened(0.45), color)
		box.set_content_margin_all(12)
		match state:
			&"hover":
				box.bg_color = color.lightened(0.12)
			&"pressed":
				box.bg_color = color.darkened(0.25)
				box.shadow_offset = Vector2(2, 3)
			&"disabled":
				box.bg_color = SCRAP.darkened(0.2)
				box.border_color = SCRAP.darkened(0.5)
		b.add_theme_stylebox_override(state, box)
	return b


## Diagonal yellow-and-black hazard stripes filling `rect` on `item`.
static func hazard_stripes(item: CanvasItem, rect: Rect2, width := 18.0, offset := 0.0) -> void:
	item.draw_rect(rect, Color(0.08, 0.07, 0.05))
	var x := rect.position.x - rect.size.y + fmod(offset, width * 2.0) - width * 2.0
	while x < rect.end.x:
		var points := PackedVector2Array()
		for p: Vector2 in [Vector2(x, rect.end.y), Vector2(x + width, rect.end.y),
				Vector2(x + width + rect.size.y, rect.position.y), Vector2(x + rect.size.y, rect.position.y)]:
			points.append(Vector2(clampf(p.x, rect.position.x, rect.end.x), p.y))
		# Clamped at the edges a stripe can shrink to a sliver: skip those (no
		# triangulation for them).
		if points[1].x - points[0].x + points[2].x - points[3].x > 0.5:
			item.draw_colored_polygon(points, HAZARD)
		x += width * 2.0


## A rivet (bolt head) at `at`.
static func rivet(item: CanvasItem, at: Vector2, radius := 3.0) -> void:
	item.draw_circle(at + Vector2(0.8, 1.2), radius, Color(0, 0, 0, 0.5))
	item.draw_circle(at, radius, CHROME.darkened(0.35))
	item.draw_circle(at - Vector2(radius, radius) * 0.3, radius * 0.4, CHROME.lightened(0.2))


## A flickering flame rising from `base`, `height` tall, animated by `time`.
static func flame(item: CanvasItem, base: Vector2, width: float, height: float, time: float, seed := 0.0) -> void:
	var flicker := 0.75 + 0.25 * sin(time * 23.0 + seed * 7.0) * sin(time * 9.0 + seed)
	for layer in 3:
		var w := width * (1.0 - layer * 0.28)
		var h := height * flicker * (1.0 - layer * 0.25)
		var sway := sin(time * 11.0 + seed * 3.0 + layer) * width * 0.25
		var color: Color = [FIRE, BLAZE, Color(1, 0.97, 0.8)][layer]
		item.draw_colored_polygon(PackedVector2Array([
			base + Vector2(-w / 2.0, 0), base + Vector2(-w * 0.3, -h * 0.5),
			base + Vector2(sway, -h), base + Vector2(w * 0.3, -h * 0.55), base + Vector2(w / 2.0, 0)]),
			Color(color, 0.9 - layer * 0.1))
