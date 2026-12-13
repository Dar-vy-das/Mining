class_name GasStations
extends NpcCamps
## Draws every gas station (Terrain.npc_cell &"station"): a rusty fuel pump
## with a hose and a flickering GAS sign, and a pump attendant in greasy
## overalls and a gas mask leaning on it. Around it: stacked fuel drums, a
## tyre pile, an oil puddle, a broken vending machine, a hazard barrier
## (each station picks its own). Stations stay: land at the pump any time
## to fill up (StationScreen); only the worm (or digging out its floor) ends one.

const OVERALLS := Color(0.25, 0.35, 0.5)
const SKIN := Color(0.72, 0.55, 0.42)
const PUMP := Color(0.75, 0.15, 0.1)
const DRUM := Color(0.55, 0.12, 0.08)

enum Prop { GAS_SIGN, DRUMS, TYRES, OIL_PUDDLE, VENDING }

## Hidden (drawn nowhere, never opens) for machines that don't use fuel.
var enabled := true


func _init() -> void:
	kind = &"station"


func _accent() -> Color:
	return W.FIRE


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	if not enabled:
		return
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 5 + npc.y * 11) * 0.31
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.GAS_SIGN), t, _draw_prop)
	_draw_pump(Vector2(center.x + 14, floor_y), t)
	_draw_attendant(Vector2(center.x - 16, floor_y), t)


## The pump: a red cabinet with a dial and a hose hanging in a loop.
func _draw_pump(base: Vector2, t: float) -> void:
	var body := Rect2(base + Vector2(-12, -58), Vector2(24, 58))
	draw_rect(body, PUMP)
	draw_rect(body, PUMP.darkened(0.5), false, 2.0)
	draw_rect(Rect2(base + Vector2(-14, -64), Vector2(28, 8)), W.CHROME.darkened(0.2))
	# Dial with a twitching needle.
	var dial := base + Vector2(0, -42)
	draw_circle(dial, 8, Color(0.95, 0.92, 0.8))
	draw_line(dial, dial + Vector2.from_angle(-PI * 0.75 + sin(t * 3.0) * 0.3) * 6.0, W.OIL, 2.0)
	draw_rect(Rect2(base + Vector2(-8, -26), Vector2(16, 8)), W.OIL)
	draw_string(W.title_font(), base + Vector2(-7, -19), "GAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, W.BLAZE)
	# Hose: from the side down in a loop to the nozzle hook.
	var hose := PackedVector2Array()
	for k in 9:
		var a := float(k) / 8.0
		hose.append(base + Vector2(12 + sin(a * PI) * 12.0, -48 + a * 36.0))
	draw_polyline(hose, W.OIL, 3.0)
	draw_rect(Rect2(base + Vector2(10, -16), Vector2(8, 5)), W.CHROME)


## The attendant: overalls, a gas mask with goggles, a rag waving.
func _draw_attendant(feet: Vector2, t: float) -> void:
	var sway := sin(t * 1.5) * 1.5
	var hip := feet + Vector2(0, -24)
	for side: float in [-1.0, 1.0]:
		draw_line(hip + Vector2(side * 4, 0), feet + Vector2(side * 6, 0), OVERALLS.darkened(0.2), 6)
	var chest := hip + Vector2(sway, -22)
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-10, 2), hip + Vector2(10, 2), chest + Vector2(9, -4),
			chest + Vector2(-9, -4)]), OVERALLS)
	draw_line(chest + Vector2(-6, -4), hip + Vector2(-6, 0), OVERALLS.lightened(0.2), 2)
	draw_line(chest + Vector2(6, -4), hip + Vector2(6, 0), OVERALLS.lightened(0.2), 2)
	# One arm on the pump, the other waving a rag.
	draw_line(chest + Vector2(8, -2), chest + Vector2(24, 6), OVERALLS, 5)
	var hand := chest + Vector2(-16, -14 + sin(t * 5.0) * 5.0)
	draw_line(chest + Vector2(-8, -2), hand, OVERALLS, 5)
	draw_circle(hand, 3.5, SKIN)
	draw_colored_polygon(PackedVector2Array([hand, hand + Vector2(-10, -6 + sin(t * 9.0) * 3.0), hand + Vector2(-8, 4)]), Color(0.85, 0.8, 0.6))
	var head := chest + Vector2(0, -14)
	draw_circle(head, 10, SKIN)
	# Gas mask: goggles and a filter snout.
	draw_rect(Rect2(head + Vector2(-9, -5), Vector2(18, 6)), W.OIL)
	draw_circle(head + Vector2(-4, -2), 3, Color(0.4, 0.9, 0.5, 0.8))
	draw_circle(head + Vector2(4, -2), 3, Color(0.4, 0.9, 0.5, 0.8))
	draw_circle(head + Vector2(0, 6), 5, W.SCRAP)
	draw_circle(head + Vector2(0, 6), 2.5, W.CHROME.darkened(0.4))
	draw_rect(Rect2(head + Vector2(-10, -12), Vector2(20, 5)), Color(0.85, 0.55, 0.15))  # cap


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.GAS_SIGN:
			var top := base.y - b * height
			var sign_at := Vector2(base.x, top + 30)
			draw_line(Vector2(base.x - 16, top), sign_at + Vector2(-16, -10), Color(0.12, 0.1, 0.08), 1.5)
			draw_line(Vector2(base.x + 16, top), sign_at + Vector2(16, -10), Color(0.12, 0.1, 0.08), 1.5)
			var on := fposmod(t * 1.3, 2.7) > 0.3
			var c := W.FIRE if on else W.FIRE.darkened(0.7)
			draw_rect(Rect2(sign_at + Vector2(-26, -12), Vector2(52, 24)), Color(0.06, 0.04, 0.03))
			if on:
				draw_rect(Rect2(sign_at + Vector2(-30, -16), Vector2(60, 32)), Color(c, 0.15))
			draw_string(W.title_font(), sign_at + Vector2(-17, 8), "GAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
		Prop.DRUMS:
			for i in 2:
				var d := Rect2(base + Vector2(-24 + i * 24, -36), Vector2(22, 36))
				draw_rect(d, DRUM if i == 0 else DRUM.lightened(0.15))
				for y: float in [-28.0, -10.0]:
					draw_rect(Rect2(base + Vector2(-25 + i * 24, y), Vector2(24, 3)), W.SCRAP)
			draw_rect(Rect2(base + Vector2(-12, -60), Vector2(22, 24)), DRUM.darkened(0.15))
		Prop.TYRES:
			for i in 3:
				var c := base + Vector2(0, -10 - i * 14)
				draw_rect(Rect2(c + Vector2(-20, -7), Vector2(40, 14)), Color(0.1, 0.1, 0.1))
				draw_rect(Rect2(c + Vector2(-8, -3), Vector2(16, 6)), Color(0.04, 0.04, 0.04))
		Prop.OIL_PUDDLE:
			draw_colored_polygon(PackedVector2Array([base + Vector2(-30, -1), base + Vector2(30, -1), base + Vector2(24, -5),
					base + Vector2(-20, -6)]), Color(0.05, 0.04, 0.06))
			var shine := fposmod(t * 0.4, 1.0)
			draw_line(base + Vector2(-20 + shine * 30, -4), base + Vector2(-10 + shine * 30, -4), Color(0.5, 0.3, 0.8, 0.6), 2)
			# An oil can lying in it.
			draw_rect(Rect2(base + Vector2(6, -14), Vector2(16, 12)), W.CHROME.darkened(0.35))
		Prop.VENDING:
			draw_rect(Rect2(base + Vector2(-18, -64), Vector2(36, 64)), Color(0.2, 0.35, 0.45))
			draw_rect(Rect2(base + Vector2(-13, -58), Vector2(20, 34)), Color(0.1, 0.15, 0.2))
			var flicker := 0.5 + 0.5 * sin(t * 11.0)
			draw_rect(Rect2(base + Vector2(-13, -58), Vector2(20, 34)), Color(0.4, 0.9, 1.0, 0.15 * flicker))
			draw_line(base + Vector2(-13, -58), base + Vector2(7, -24), Color(0.8, 0.9, 1.0, 0.5), 1.5)  # crack
			draw_rect(Rect2(base + Vector2(10, -48), Vector2(5, 10)), W.HAZARD)
