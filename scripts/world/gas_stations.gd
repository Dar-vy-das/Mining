class_name GasStations
extends NpcCamps
## Draws every gas station (Terrain.npc_cell &"station"), loud and a little
## unhinged: string lights blinking across the cave roof, a red pump with
## chasing bulbs round its cabinet and a flame jet roaring out of its top,
## its counter spinning, and a mohawked attendant in a gas mask dancing
## beside it with a flaming rag in one hand and a nozzle in the other. Around
## it: a giant GAS GAS GAS sign of chasing bulbs, an inflatable tube man
## flailing, a burning barrel, stacked fuel drums, a tyre pile, an oil puddle,
## a broken vending machine (each station picks its own). Land at the pump to
## fill up (StationScreen). Stations stay: every visit opens it again.

const OVERALLS := Color(0.25, 0.35, 0.5)
const SKIN := Color(0.72, 0.55, 0.42)
const PUMP := Color(0.75, 0.15, 0.1)
const DRUM := Color(0.55, 0.12, 0.08)
## Bulb colours for the chasing lights.
const BULBS: Array[Color] = [Color(1, 0.3, 0.2), Color(1, 0.85, 0.2), Color(0.3, 1, 0.5), Color(0.3, 0.8, 1), Color(1, 0.35, 0.85)]

enum Prop { GAS_SIGN, TUBE_MAN, FIRE_BARREL, DRUMS, TYRES, OIL_PUDDLE, VENDING }

## Hidden (drawn nowhere, never opens) for machines that don't use fuel.
var enabled := true


func _init() -> void:
	kind = &"station"


func _junk() -> Array:
	return [CampJunk.Floor.WRECK, CampJunk.Floor.FLAME_TOTEM, CampJunk.Floor.SPEAKERS]


func _accent() -> Color:
	return W.FIRE


func _shouts() -> Array[String]:
	return ["GAS! GAS! GAS!", "FILL 'ER UP!!", "CASH ONLY!!", "BEST JUICE DOWN HERE!"]


func _draw_flair(npc: Vector2i, feet: Vector2, roof: float, t: float) -> void:
	CampFx.beacon(self, Vector2(feet.x - 34, roof + 14), W.FIRE if is_open(npc) else W.FIRE.darkened(0.6), t)


func _shown() -> bool:
	return enabled


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	if not enabled:
		return
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 5 + npc.y * 11) * 0.31
	var lit := not _used.has(npc)
	_draw_string_lights(npc, cave, t, lit)
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.GAS_SIGN), t, _draw_prop)
	_draw_pump(Vector2(center.x + 14, floor_y), t, lit)
	_draw_attendant(Vector2(center.x - 16, floor_y), t, lit)


## A sagging string of party bulbs across the cave roof, blinking in a chase.
func _draw_string_lights(npc: Vector2i, cave: Array[Vector2i], t: float, lit: bool) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var columns := Terrain.cave_columns(cave)
	if columns.size() < 2:
		return
	var tops := {}
	for c in cave:
		tops[c.x] = mini(tops.get(c.x, c.y), c.y)
	var center := to_local(_terrain.cell_center(npc))
	# Pinned under each column's roof; where the roof steps down, pinned at
	# the step's corner too so the wire never cuts through rock.
	var roof := func(x: int, top: int) -> Vector2:
		return Vector2(center.x + (x - npc.x) * b, center.y + (top - npc.y) * b - b / 2.0 + 10.0)
	var points := PackedVector2Array()
	for i in columns.size():
		var x: int = columns[i]
		if i > 0 and tops[x] != tops[columns[i - 1]]:
			var lower: int = maxi(tops[x], tops[columns[i - 1]])
			points.append(roof.call(x, lower) + Vector2(-b / 2.0 if x > columns[i - 1] else b / 2.0, 0))
		points.append(roof.call(x, tops[x]))
	var bulb := 0
	for i in points.size() - 1:
		var a := points[i]
		var c := points[i + 1]
		var wire := PackedVector2Array()
		for k in 7:
			var f := float(k) / 6.0
			wire.append(a.lerp(c, f) + Vector2(0, sin(f * PI) * 16.0))
		draw_polyline(wire, Color(0.1, 0.08, 0.06), 1.5)
		for k in [1, 3, 5]:
			var color := BULBS[bulb % BULBS.size()]
			var on := lit and (int(t * 8.0) + bulb) % 3 != 0
			if on:
				draw_circle(wire[k] + Vector2(0, 5), 8.0, Color(color, 0.25))
			draw_circle(wire[k] + Vector2(0, 5), 3.5, color if on else color.darkened(0.75))
			bulb += 1


## The pump: a red cabinet ringed with chasing bulbs, a spinning counter, a
## flame jet out of the top and a hose hanging in a loop.
func _draw_pump(base: Vector2, t: float, lit: bool) -> void:
	if lit:
		W.flame(self, base + Vector2(0, -66), 16.0, 30.0 + 10.0 * absf(sin(t * 3.0)), t, base.x)
	var body := Rect2(base + Vector2(-12, -58), Vector2(24, 58))
	draw_rect(body, PUMP)
	draw_rect(body, PUMP.darkened(0.5), false, 2.0)
	draw_rect(Rect2(base + Vector2(-14, -64), Vector2(28, 8)), W.CHROME.darkened(0.2))
	# Chasing bulbs up one side and down the other.
	for i in 10:
		var side := -1.0 if i < 5 else 1.0
		var y := -6.0 - (i % 5) * 11.0 if i < 5 else -50.0 + (i % 5) * 11.0
		var on := lit and (int(t * 10.0) - i) % 4 == 0
		var at := base + Vector2(side * 12.0, y)
		if on:
			draw_circle(at, 6.0, Color(W.BLAZE, 0.35))
		draw_circle(at, 2.5, W.BLAZE if on else W.BLAZE.darkened(0.7))
	# Counter rolling over (or stopped at 0000 once closed).
	var counter := Rect2(base + Vector2(-9, -50), Vector2(18, 10))
	draw_rect(counter, W.OIL)
	draw_string(W.body_font(), counter.position + Vector2(1, 9), "%04d" % (int(t * 37.0) % 10000 if lit else 0),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.4, 1, 0.5))
	draw_rect(Rect2(base + Vector2(-8, -30), Vector2(16, 10)), W.OIL)
	draw_string(W.title_font(), base + Vector2(-7, -22), "GAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, W.BLAZE)
	# Hose: from the side down in a loop to the nozzle hook.
	var hose := PackedVector2Array()
	for k in 9:
		var a := float(k) / 8.0
		hose.append(base + Vector2(12 + sin(a * PI) * 12.0, -48 + a * 36.0))
	draw_polyline(hose, W.OIL, 3.0)
	draw_rect(Rect2(base + Vector2(10, -16), Vector2(8, 5)), W.CHROME)


## The attendant: dancing (knees bouncing, hips swaying) with a flaming rag
## held high and a nozzle squirting; slumped and still once the station is done.
func _draw_attendant(feet: Vector2, t: float, lit: bool) -> void:
	var beat := absf(sin(t * 6.0)) if lit else 0.0
	var sway := sin(t * 3.0) * 4.0 if lit else 0.0
	var hip := feet + Vector2(sway, -24 + beat * 4.0)
	for side: float in [-1.0, 1.0]:
		var knee := (hip + feet + Vector2(side * 6, 0)) / 2.0 + Vector2(side * beat * 5.0, 0)
		draw_polyline(PackedVector2Array([hip + Vector2(side * 4, 0), knee, feet + Vector2(side * 7, 0)]), OVERALLS.darkened(0.2), 6)
	var chest := hip + Vector2(sway * 0.5, -22)
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-10, 2), hip + Vector2(10, 2), chest + Vector2(9, -4),
			chest + Vector2(-9, -4)]), OVERALLS)
	draw_line(chest + Vector2(-6, -4), hip + Vector2(-6, 0), OVERALLS.lightened(0.2), 2)
	draw_line(chest + Vector2(6, -4), hip + Vector2(6, 0), OVERALLS.lightened(0.2), 2)
	# Rag hand up high (on fire while open), nozzle hand pumping.
	var rag := chest + (Vector2(-14, -26 + sin(t * 6.0) * 6.0) if lit else Vector2(-12, 16))
	draw_line(chest + Vector2(-8, -2), rag, OVERALLS, 5)
	draw_circle(rag, 3.5, SKIN)
	draw_colored_polygon(PackedVector2Array([rag, rag + Vector2(-9, -4 + sin(t * 9.0) * 3.0), rag + Vector2(-6, 5)]), Color(0.85, 0.8, 0.6))
	if lit:
		W.flame(self, rag + Vector2(-5, -2), 10.0, 18.0, t, 3.0)
	var nozzle := chest + (Vector2(18, -6 - beat * 10.0) if lit else Vector2(14, 14))
	draw_line(chest + Vector2(8, -2), nozzle, OVERALLS, 5)
	draw_rect(Rect2(nozzle + Vector2(-2, -3), Vector2(10, 6)), W.CHROME)
	if lit:
		for i in 4:
			var f := fposmod(t * 2.0 + i * 0.25, 1.0)
			draw_circle(nozzle + Vector2(10 + f * 20.0, -8 + f * f * 30.0 - f * 10.0), 2.0, Color(0.95, 0.7, 0.2, 1.0 - f))
	var head := chest + Vector2(0, -14)
	draw_circle(head, 10, SKIN)
	# Gas mask: goggles and a filter snout; a spiky orange mohawk.
	draw_rect(Rect2(head + Vector2(-9, -5), Vector2(18, 6)), W.OIL)
	var glow := Color(0.4, 0.9, 0.5, 0.8) if lit else Color(0.2, 0.3, 0.25, 0.8)
	draw_circle(head + Vector2(-4, -2), 3, glow)
	draw_circle(head + Vector2(4, -2), 3, glow)
	draw_circle(head + Vector2(0, 6), 5, W.SCRAP)
	draw_circle(head + Vector2(0, 6), 2.5, W.CHROME.darkened(0.4))
	for i in 5:
		var x := -6.0 + i * 3.0
		draw_line(head + Vector2(x, -8), head + Vector2(x + sway * 0.3, -18 - (3 - absi(i - 2)) * 2.0), W.FIRE, 2.5)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.GAS_SIGN:
			# A big board ringed with chasing bulbs: GAS GAS GAS.
			var top := base.y - b * height
			var sign_at := Vector2(base.x, top + 34)
			draw_line(Vector2(base.x - 30, top), sign_at + Vector2(-30, -14), Color(0.12, 0.1, 0.08), 1.5)
			draw_line(Vector2(base.x + 30, top), sign_at + Vector2(30, -14), Color(0.12, 0.1, 0.08), 1.5)
			var board := Rect2(sign_at + Vector2(-50, -14), Vector2(100, 28))
			draw_rect(board, Color(0.06, 0.04, 0.03))
			var word := int(t * 3.0) % 4  # GAS lights up word by word, then all flash
			for i in 3:
				var on := word == 3 or word == i
				var c := BULBS[(i + int(t * 2.0)) % BULBS.size()] if on else W.FIRE.darkened(0.75)
				draw_string(W.title_font(), sign_at + Vector2(-46 + i * 31, 5), "GAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
			for i in 20:
				var f := float(i) / 20.0
				var at := board.position + (Vector2(board.size.x * f * 2.0, 0) if f < 0.5 else Vector2(board.size.x * (f - 0.5) * 2.0, board.size.y))
				var on := (int(t * 12.0) + i) % 3 == 0
				draw_circle(at, 2.5, BULBS[i % BULBS.size()] if on else Color(0.25, 0.2, 0.15))
		Prop.TUBE_MAN:
			# Inflatable tube man: a fan box blowing him into wild flails.
			draw_rect(Rect2(base + Vector2(-12, -12), Vector2(24, 12)), W.SCRAP)
			var body := PackedVector2Array()
			var color := BULBS[(int(base.x) / 7) % BULBS.size()]
			for k in 9:
				var f := float(k) / 8.0
				body.append(base + Vector2(sin(t * 7.0 - f * 4.0) * 14.0 * f, -12 - f * 62.0 + absf(sin(t * 5.0)) * f * 10.0))
			draw_polyline(body, color, 10.0)
			var arms := body[5]
			for side: float in [-1.0, 1.0]:
				draw_line(arms, arms + Vector2(side * 16, -10 + sin(t * 11.0 * side) * 14.0), color, 5.0)
			draw_circle(body[8], 7, color)
			draw_circle(body[8] + Vector2(-2, -1), 1.8, W.OIL)
			draw_circle(body[8] + Vector2(3, -1), 1.8, W.OIL)
			draw_arc(body[8] + Vector2(0, 2), 3.0, 0.2, PI - 0.2, 6, W.OIL, 1.5)
		Prop.FIRE_BARREL:
			draw_rect(Rect2(base + Vector2(-14, -34), Vector2(28, 34)), DRUM.darkened(0.2))
			for y: float in [-28.0, -10.0]:
				draw_rect(Rect2(base + Vector2(-15, y), Vector2(30, 3)), W.SCRAP)
			W.flame(self, base + Vector2(0, -34), 24.0, 34.0, t, base.x * 0.1)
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
