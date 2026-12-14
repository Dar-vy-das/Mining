class_name CargoGauge
extends Control
## The HUD's cargo readout: a riveted scrap hopper filling up with chunks in
## the colours of what's carried (each item's share of the load), the load /
## hold count beside it, flashing red FULL when there's no room. Tap it to
## see the load (`pressed`).

signal pressed

const W := preload("res://scripts/ui/wasteland.gd")
const HOPPER := Rect2(4, 6, 62, 50)

var carried := 0
var hold := 20
## Item -> count carried (only what takes cargo room is counted toward `carried`).
var items: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(210, 62)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		pressed.emit()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var full := carried >= hold
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 110.0)
	# Hopper: a tapered scrap bin.
	var r := HOPPER
	var bin := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x - 8, r.end.y), Vector2(r.position.x + 8, r.end.y)])
	draw_colored_polygon(bin, Color(W.OIL, 0.9))
	# Fill: chunks stacked from the bottom, coloured by each item's share.
	var ratio := clampf(float(carried) / maxf(1.0, hold), 0.0, 1.0)
	var colors: Array[Color] = []
	var total := 0
	for id: StringName in items:
		total += items[id]
	var cols := 6
	var rows := 5
	var cells := roundi(ratio * cols * rows)
	if total > 0:
		for id: StringName in items:
			for _k in maxi(1, roundi(float(items[id]) / total * cells)):
				colors.append(Items.color(id))
	for i in mini(cells, colors.size()):
		var cx := i % cols
		var cy := floori(i / float(cols))
		var at := Vector2(r.position.x + 9 + cx * 9 + (cy % 2) * 3, r.end.y - 7 - cy * 8.5)
		draw_circle(at, 5.0, colors[i].darkened(0.5))
		draw_circle(at, 3.8, colors[i])
		draw_circle(at - Vector2(1.2, 1.2), 1.2, colors[i].lightened(0.5))
	if full:
		draw_colored_polygon(bin, Color(1, 0.1, 0.05, 0.25 * pulse))
	draw_polyline(PackedVector2Array([bin[0], bin[1], bin[2], bin[3], bin[0]]), Color.BLACK, 5.0)
	draw_polyline(PackedVector2Array([bin[0], bin[1], bin[2], bin[3], bin[0]]), W.RUST, 2.5)
	draw_line(Vector2(r.position.x - 3, r.position.y), Vector2(r.end.x + 3, r.position.y), W.CHROME.darkened(0.3), 4.0)
	for x: float in [r.position.x + 8, r.end.x - 8]:
		W.rivet(self, Vector2(x, r.position.y + 7), 2.5)
	# Count, and a hint that it opens.
	var font := W.title_font()
	var text := "FULL!" if full else "%d/%d" % [carried, hold]
	var color := Color(1, 0.35 + 0.4 * pulse, 0.25) if full else W.SAND
	var pos := Vector2(r.end.x + 12, 38)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 8, Color.BLACK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, color)
	draw_string_outline(W.body_font(), pos + Vector2(2, 20), "CARGO ▸", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color.BLACK)
	draw_string(W.body_font(), pos + Vector2(2, 20), "CARGO ▸", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(W.SAND, 0.75))
