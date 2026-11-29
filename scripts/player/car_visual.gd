class_name CarVisual
extends Node2D
## Placeholder drawing of the mining car (replace with sprites later).
## Fits the 64x56 collision box; the drill pokes out on the facing side.

const BODY_COLOR := Color(0.96, 0.72, 0.15)
const CABIN_COLOR := Color(0.85, 0.55, 0.1)
const GLASS_COLOR := Color(0.6, 0.85, 1.0)
const WHEEL_COLOR := Color(0.13, 0.13, 0.14)
const HUB_COLOR := Color(0.55, 0.55, 0.58)
const DRILL_COLOR := Color(0.7, 0.72, 0.76)

var facing := 1:
	set(value):
		if value != facing:
			facing = value
			queue_redraw()
var drill_down := false:
	set(value):
		if value != drill_down:
			drill_down = value
			queue_redraw()
var drilling := false
var thrusting := false

var _spin := 0.0


func _process(delta: float) -> void:
	if thrusting:
		_spin = fmod(_spin + delta * 12.0, 1.0)
		queue_redraw()
	if drilling:
		_spin = fmod(_spin + delta * 12.0, 1.0)
		position = Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		queue_redraw()
	elif position != Vector2.ZERO:
		position = Vector2.ZERO
		queue_redraw()


func _draw() -> void:
	var f := float(facing)
	if thrusting:
		var flame := 18.0 + 10.0 * sin(_spin * TAU)
		for fx in [-18.0, 18.0]:
			draw_colored_polygon(PackedVector2Array([
				Vector2(fx - 7, 26), Vector2(fx + 7, 26), Vector2(fx, 26 + flame)]), Color(1, 0.6, 0.1, 0.9))
	# Cabin sits at the back of the car.
	var cabin_x := -26.0 if facing == 1 else 2.0
	draw_rect(Rect2(cabin_x, -28, 24, 16), CABIN_COLOR)
	draw_rect(Rect2(cabin_x + 4, -25, 16, 9), GLASS_COLOR)
	draw_rect(Rect2(-30, -14, 60, 26), BODY_COLOR)
	for wx in [-18.0, 18.0]:
		draw_circle(Vector2(wx, 16), 11, WHEEL_COLOR)
		draw_circle(Vector2(wx, 16), 4, HUB_COLOR)

	var tip: Vector2
	var base_a: Vector2
	var base_b: Vector2
	if drill_down:
		base_a = Vector2(-11, 22)
		base_b = Vector2(11, 22)
		tip = Vector2(0, 46)
	else:
		base_a = Vector2(30 * f, -13)
		base_b = Vector2(30 * f, 9)
		tip = Vector2(50 * f, -2)
	draw_colored_polygon(PackedVector2Array([base_a, base_b, tip]), DRILL_COLOR)
	# Spiral stripes that move while drilling.
	for i in 3:
		var t := (i + _spin) / 3.0
		var a := base_a.lerp(tip, t)
		var b := base_b.lerp(tip, t)
		draw_line(a, b, DRILL_COLOR.darkened(0.4), 2.0)
