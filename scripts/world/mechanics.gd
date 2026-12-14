class_name Mechanics
extends NpcCamps
## Draws every repair shop (Terrain.npc_cell &"repair"): a mechanic in a
## welding mask and an oily apron, spraying sparks from a torch at a bent
## car door, a giant wrench over his shoulder. Around him a garage: a neon
## FIX IT sign hung from the roof, a red tool chest, an engine block on a
## hoist chain, a pile of spare wheels, a rack of hanging wrenches (each camp
## picks its own). Land in his tile to repair (RepairScreen); he stays, so
## every visit opens it again.

const SKIN := Color(0.7, 0.5, 0.38)
const APRON := Color(0.35, 0.28, 0.2)
const SHIRT := Color(0.3, 0.45, 0.35)
const MASK := Color(0.28, 0.3, 0.32)
const CHEST := Color(0.72, 0.12, 0.1)
const SPARK := Color(1.0, 0.92, 0.5)

enum Prop { FIX_SIGN, TOOL_CHEST, ENGINE_HOIST, WHEELS, WRENCH_RACK }


func _init() -> void:
	kind = &"repair"


func _junk() -> Array:
	return [CampJunk.Floor.WRECK, CampJunk.Floor.TVS, CampJunk.Floor.FLAME_TOTEM]


func _accent() -> Color:
	return W.NEON_CYAN


func _shouts() -> Array[String]:
	return ["I FIX ANYTHING!", "DENTS? I LOVE DENTS!", "CLANG! CLANG!", "DUCT TAPE TIME!"]


func _draw_flair(_npc: Vector2i, feet: Vector2, roof: float, t: float) -> void:
	CampFx.beacon(self, Vector2(feet.x + 36, roof + 14), W.HAZARD, t * 0.8)
	CampFx.steam(self, Vector2(feet.x - 40, roof + 20), t)


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 7 + npc.y * 13) * 0.37
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.FIX_SIGN), t, _draw_prop)
	_draw_door(Vector2(center.x + 20, floor_y))
	_draw_mechanic(Vector2(center.x - 10, floor_y), t)


## A bent car door propped on the floor, the torch's target.
func _draw_door(base: Vector2) -> void:
	var door := PackedVector2Array([base + Vector2(-6, 0), base + Vector2(18, 0), base + Vector2(16, -34), base + Vector2(-2, -40)])
	draw_colored_polygon(door, W.RUST)
	draw_polyline(door + PackedVector2Array([door[0]]), W.RUST_DARK, 2.0)
	draw_rect(Rect2(base + Vector2(0, -36), Vector2(14, 12)), Color(0.3, 0.45, 0.55, 0.7))  # cracked window
	draw_line(base + Vector2(2, -34), base + Vector2(12, -26), W.CHROME, 1.5)


## The mechanic: welding mask, apron, a wrench on his shoulder and a torch
## spitting sparks at the door.
func _draw_mechanic(feet: Vector2, t: float) -> void:
	var bob := absf(sin(t * 2.0)) * 1.5
	var hip := feet + Vector2(0, -24)
	for side: float in [-1.0, 1.0]:
		draw_line(hip + Vector2(side * 4, 0), feet + Vector2(side * 7, 0), APRON.darkened(0.35), 6)
	var chest := hip + Vector2(0, -22 - bob)
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-11, 2), hip + Vector2(11, 2), chest + Vector2(10, -4),
			chest + Vector2(-10, -4)]), SHIRT)
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-8, 4), hip + Vector2(8, 4), chest + Vector2(6, 2),
			chest + Vector2(-6, 2)]), APRON)
	# Wrench over the shoulder.
	var grip := chest + Vector2(-12, 0)
	draw_line(chest + Vector2(-8, -2), grip, SHIRT, 5)
	draw_line(grip + Vector2(4, 8), grip + Vector2(-14, -30), W.CHROME.darkened(0.2), 5)
	draw_circle(grip + Vector2(-14, -30), 7, W.CHROME.darkened(0.2))
	draw_circle(grip + Vector2(-16, -33), 3.5, Color(0.08, 0.06, 0.05))
	# Torch hand towards the door, sparks flying.
	var torch := chest + Vector2(20, 6 + sin(t * 3.0) * 2.0)
	draw_line(chest + Vector2(8, -2), torch, SHIRT, 5)
	draw_line(torch, torch + Vector2(10, -2), W.CHROME, 3)
	var tip := torch + Vector2(11, -2)
	draw_circle(tip, 3.0 + absf(sin(t * 23.0)) * 2.0, Color(0.6, 0.85, 1.0, 0.9))
	for i in 7:
		var life := fposmod(t * 2.5 + i * 0.37, 1.0)
		var dir := Vector2.from_angle(-PI * 0.9 + fposmod(i * 2.39, 1.0) * PI * 0.8 + sin(i * 5.1))
		var spark := tip + dir * life * 34.0 + Vector2(0, life * life * 26.0)
		draw_line(spark, spark - dir * 4.0, Color(SPARK, 1.0 - life), 2.0)
	var head := chest + Vector2(0, -14)
	draw_circle(head, 11, SKIN)
	# Welding mask flipped down, a glowing slit.
	draw_rect(Rect2(head + Vector2(-11, -10), Vector2(22, 20)), MASK)
	draw_rect(Rect2(head + Vector2(-8, -4), Vector2(16, 5)), Color(0.3, 0.9, 1.0, 0.6 + 0.3 * sin(t * 17.0)))
	draw_rect(Rect2(head + Vector2(-12, -13), Vector2(24, 4)), MASK.darkened(0.3))


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.FIX_SIGN:
			var top := base.y - b * height
			var sign_at := Vector2(base.x, top + 30)
			draw_line(Vector2(base.x - 16, top), sign_at + Vector2(-16, -10), Color(0.12, 0.1, 0.08), 1.5)
			draw_line(Vector2(base.x + 16, top), sign_at + Vector2(16, -10), Color(0.12, 0.1, 0.08), 1.5)
			var on := fposmod(t * 1.1, 2.3) > 0.2
			var c := W.NEON_CYAN if on else W.NEON_CYAN.darkened(0.7)
			draw_rect(Rect2(sign_at + Vector2(-32, -12), Vector2(64, 24)), Color(0.04, 0.05, 0.06))
			if on:
				draw_rect(Rect2(sign_at + Vector2(-36, -16), Vector2(72, 32)), Color(c, 0.15))
			draw_string(W.title_font(), sign_at + Vector2(-27, 8), "FIX IT", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c)
		Prop.TOOL_CHEST:
			draw_rect(Rect2(base + Vector2(-22, -44), Vector2(44, 44)), CHEST)
			for i in 4:
				draw_rect(Rect2(base + Vector2(-20, -42 + i * 10), Vector2(40, 8)), CHEST.darkened(0.2))
				draw_rect(Rect2(base + Vector2(-6, -39 + i * 10), Vector2(12, 2)), W.CHROME)
			# A drawer hanging open with a screwdriver.
			draw_line(base + Vector2(-10, -46), base + Vector2(10, -54), Color(0.95, 0.8, 0.2), 3)
		Prop.ENGINE_HOIST:
			var top := base.y - b * height
			var swing := sin(t * 1.2) * 4.0
			var hook := Vector2(base.x + swing, base.y - 40)
			draw_line(Vector2(base.x, top), hook, W.CHROME.darkened(0.4), 2.0)
			draw_rect(Rect2(hook + Vector2(-16, 0), Vector2(32, 24)), Color(0.32, 0.32, 0.34))
			for i in 3:
				draw_rect(Rect2(hook + Vector2(-14 + i * 10, -6), Vector2(7, 6)), Color(0.25, 0.25, 0.27))
			draw_circle(hook + Vector2(0, 12), 5, W.OIL)
			draw_circle(hook + Vector2(10, 26 + fposmod(t * 30.0, 14.0)), 2.0, W.OIL)  # dripping oil
		Prop.WHEELS:
			for i in 2:
				var c := base + Vector2(-10 + i * 18, -16 - i * 4)
				draw_circle(c, 15, Color(0.1, 0.1, 0.1))
				draw_circle(c, 6, W.CHROME.darkened(0.3))
		Prop.WRENCH_RACK:
			draw_rect(Rect2(base + Vector2(-24, -70), Vector2(48, 6)), W.SCRAP)
			for i in 4:
				var x := base.x - 18 + i * 12
				var swing := sin(t * 2.0 + i) * 0.08
				var end := Vector2(x, base.y - 64) + Vector2(0, 26 + i * 4).rotated(swing)
				draw_line(Vector2(x, base.y - 64), end, W.CHROME.darkened(0.1 + i * 0.05), 3)
				draw_circle(end, 4, W.CHROME.darkened(0.2))
