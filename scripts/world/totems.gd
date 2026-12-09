class_name Totems
extends Node2D
## Draws the All-Seeing Eye totem in every eye cave (Terrain.eye_cell is its
## plinth): a two-tile pole of stacked carved masks with a great winged eye on
## top whose pupil follows the car, glowing brighter while the car stands on
## the plinth (the view zooms out, see Game). The rest of its small cave is a
## shrine: candle clusters, a pile of skulls, a glowing rune stone, a smoking
## offering bowl, a fence of bones (Terrain.eye_cave; each totem picks its
## own). Totems stay; only the worm can take one (by eating its plinth).
## Placeholder art drawn in code.

const W := preload("res://scripts/ui/wasteland.gd")
const STONE := Color(0.46, 0.42, 0.38)
const BONE := Color(0.9, 0.86, 0.74)
const AMBER := Color(1.0, 0.7, 0.2)

enum Prop { CANDLES, SKULLS, RUNE_STONE, OFFERING, BONE_FENCE }

## The car (its global position steers the pupils).
var watcher: Node2D
var _terrain: Terrain
var _time := 0.0


func setup(terrain: Terrain, p_watcher: Node2D) -> void:
	_terrain = terrain
	watcher = p_watcher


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
			var base := _terrain.eye_cell(chunk)
			if base != Terrain.NO_CELL and _terrain.get_block(base) == Terrain.Block.EYE:
				_draw_shrine(base + Vector2i.UP, _terrain.eye_cave(chunk))


func _draw_shrine(anchor: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(anchor))
	var floor_y := center.y + b / 2.0
	var t := _time + float(anchor.x * 7 + anchor.y * 13) * 0.37
	var props: Array = Prop.values()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(anchor)
	for i in range(props.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = props[i]
		props[i] = props[j]
		props[j] = swap
	var k := 0
	for x in Terrain.cave_columns(cave):
		if x == anchor.x:
			continue
		_draw_prop(props[k % props.size()], Vector2(center.x + (x - anchor.x) * b, floor_y), t + k * 1.7)
		k += 1
	var awake := watcher != null and _terrain.cell_at(watcher.global_position) == anchor
	_draw_totem(Vector2(center.x, floor_y), t, awake)


func _draw_totem(base: Vector2, t: float, awake: bool) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var top := base.y - b * 1.9
	var glow := 0.75 + 0.25 * sin(t * 2.0)
	if awake:
		glow = 1.4 + 0.2 * sin(t * 6.0)
	# Aura behind the eye.
	var eye := Vector2(base.x, top + 22)
	for i in 4:
		draw_circle(eye, (46.0 - i * 9.0) * glow, Color(AMBER, 0.06 + i * 0.025))
	# The pole: three stacked masks, narrowing upward.
	for i in 3:
		var w := 26.0 - i * 3.0
		var y0 := base.y - i * 36.0
		var mask := Rect2(base.x - w, y0 - 36, w * 2.0, 36)
		draw_rect(mask, STONE.darkened(0.1 * (i % 2)))
		draw_rect(mask, STONE.darkened(0.5), false, 2.0)
		# Face: brow, slit eyes, a grimace with teeth.
		draw_line(Vector2(mask.position.x + 4, y0 - 26), Vector2(mask.end.x - 4, y0 - 26), STONE.darkened(0.4), 3.0)
		for side: float in [-1.0, 1.0]:
			draw_rect(Rect2(base.x + side * w * 0.45 - 5, y0 - 22, 10, 4), AMBER.darkened(0.2) if awake else Color(0.08, 0.05, 0.04))
		draw_rect(Rect2(base.x - w * 0.5, y0 - 12, w, 7), Color(0.08, 0.05, 0.04))
		for tooth in 4:
			draw_rect(Rect2(base.x - w * 0.5 + 2 + tooth * w / 4.0, y0 - 12, 3, 3), BONE)
	# Wings / horns spreading from the top mask.
	for side: float in [-1.0, 1.0]:
		var root := Vector2(base.x + side * 18.0, top + 30)
		var flap := sin(t * 1.5) * 0.08
		var pts := PackedVector2Array([root, root + Vector2(side * 30, -26).rotated(side * flap),
				root + Vector2(side * 40, -6).rotated(side * flap), root + Vector2(side * 26, 6), root + Vector2(side * 4, 10)])
		draw_colored_polygon(pts, STONE.lightened(0.05))
		for f in 3:
			draw_line(root + Vector2(side * 6, 4 - f * 6), root + Vector2(side * (26 + f * 4), -20 + f * 8).rotated(side * flap),
					STONE.darkened(0.35), 2.0)
	# The great eye: almond, iris, pupil looking at the car.
	var open := 1.0 if awake else 0.75 + 0.25 * absf(sin(t * 0.7))
	var lid := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		lid.append(eye + Vector2(-cos(a) * 26.0, -sin(a) * 15.0 * open))
	for i in range(1, 16):
		var a := PI * i / 16.0
		lid.append(eye + Vector2(cos(a) * 26.0, sin(a) * 15.0 * open))
	draw_colored_polygon(lid, STONE.darkened(0.55))
	var white := PackedVector2Array()
	for p in lid:
		white.append(eye + (p - eye) * 0.86)
	draw_colored_polygon(white, Color(0.95, 0.9, 0.78))
	var look := Vector2.ZERO
	if watcher != null:
		look = (to_local(watcher.global_position) - eye).normalized() * Vector2(9.0, 4.0 * open)
	draw_circle(eye + look, 9.0 * minf(open, 1.0) + 1.0, AMBER if not awake else Color(1.0, 0.85, 0.3))
	draw_circle(eye + look, 4.5, Color(0.05, 0.03, 0.02))
	draw_circle(eye + look + Vector2(-3, -3), 2.0, Color.WHITE)
	# Rays when it is seeing for you.
	if awake:
		for i in 10:
			var a := TAU * i / 10.0 + t * 0.4
			draw_line(eye + Vector2.from_angle(a) * 32.0, eye + Vector2.from_angle(a) * (44.0 + 6.0 * sin(t * 5.0 + i)),
					Color(AMBER, 0.6), 3.0)


func _draw_prop(prop: int, base: Vector2, t: float) -> void:
	match prop:
		Prop.CANDLES:
			for i in 4:
				var x := base.x - 22 + i * 14
				var h := 14.0 + (i * 7 % 13)
				draw_rect(Rect2(x - 3, base.y - h, 6, h), BONE)
				var flicker := 1.0 + 0.25 * sin(t * 13.0 + i * 2.0)
				draw_circle(Vector2(x, base.y - h - 5), 7 * flicker, Color(AMBER, 0.25))
				draw_circle(Vector2(x, base.y - h - 4), 3 * flicker, Color(1, 0.9, 0.5))
			draw_rect(Rect2(base.x - 28, base.y - 4, 50, 4), Color(0.85, 0.8, 0.7, 0.6))  # wax pool
		Prop.SKULLS:
			for p: Vector2 in [Vector2(-14, -10), Vector2(10, -10), Vector2(-2, -28)]:
				var at := base + p
				draw_circle(at, 11, BONE)
				draw_rect(Rect2(at + Vector2(-6, 6), Vector2(12, 6)), BONE)
				for side: float in [-4.0, 4.0]:
					draw_circle(at + Vector2(side, 0), 3, Color(0.08, 0.05, 0.04))
			var blink := fposmod(t * 0.5, 3.0) < 0.15
			if not blink:
				draw_circle(base + Vector2(-6, -28), 1.5, AMBER)
				draw_circle(base + Vector2(2, -28), 1.5, AMBER)
		Prop.RUNE_STONE:
			var stone := PackedVector2Array([base + Vector2(-18, 0), base + Vector2(-20, -40), base + Vector2(-8, -56),
					base + Vector2(12, -52), base + Vector2(20, -30), base + Vector2(18, 0)])
			draw_colored_polygon(stone, STONE.darkened(0.15))
			var pulse := 0.5 + 0.5 * sin(t * 2.5)
			var rune := Color(AMBER, 0.5 + 0.5 * pulse)
			draw_line(base + Vector2(-6, -44), base + Vector2(-6, -12), rune, 3.0)
			draw_line(base + Vector2(-6, -36), base + Vector2(8, -28), rune, 3.0)
			draw_line(base + Vector2(-6, -24), base + Vector2(8, -16), rune, 3.0)
			draw_circle(base + Vector2(0, -30), 22, Color(AMBER, 0.08 * pulse))
		Prop.OFFERING:
			draw_colored_polygon(PackedVector2Array([base + Vector2(-20, -16), base + Vector2(20, -16), base + Vector2(12, -2),
					base + Vector2(-12, -2)]), Color(0.55, 0.4, 0.2))
			draw_rect(Rect2(base + Vector2(-6, -2), Vector2(12, 2)), Color(0.4, 0.28, 0.14))
			for i in 3:  # coins and a gem in the bowl
				draw_circle(base + Vector2(-8 + i * 8, -18), 4, Color(0.95, 0.75, 0.25))
			draw_circle(base + Vector2(4, -22), 4, Color(0.95, 0.2, 0.3))
			for i in 3:  # smoke curling up
				var s := fposmod(t * 0.4 + i / 3.0, 1.0)
				draw_circle(base + Vector2(sin(t + i * 2.0) * 8.0 * s, -26 - s * 50.0), 4 + s * 8.0, Color(0.7, 0.68, 0.65, 0.3 * (1.0 - s)))
		Prop.BONE_FENCE:
			for i in 5:
				var x := base.x - 28 + i * 14
				var h := 26.0 + (i % 2) * 10.0
				draw_line(Vector2(x, base.y), Vector2(x, base.y - h), BONE, 4.0)
				draw_circle(Vector2(x - 2, base.y - h), 3, BONE)
				draw_circle(Vector2(x + 2, base.y - h), 3, BONE)
			draw_line(Vector2(base.x - 32, base.y - 16), Vector2(base.x + 32, base.y - 18), W.RUST_DARK, 2.0)
