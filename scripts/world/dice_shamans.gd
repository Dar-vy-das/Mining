class_name DiceShamans
extends NpcCamps
## Draws every dice shaman (Terrain.npc_cell &"shaman"): a hunched shaman in
## a patched hide cloak and a skull mask, two big bone dice floating and
## tumbling between his raised hands over a smoking fire pit, a staff with a
## goat skull and rattling bones planted beside him. Around him: a ring of
## candle stubs, a totem pole of hubcaps, a hanging bone chime, painted rocks
## (each camp picks its own). One roll (DiceShamanScreen) per shaman; after it
## the dice drop and when you step out he is gone.

const CLOAK := Color(0.4, 0.3, 0.2)
const MASK := Color(0.9, 0.86, 0.74)
const BONE := Color(0.93, 0.89, 0.78)
const PIP := Color(0.25, 0.05, 0.05)
const SMOKE := Color(0.55, 0.7, 0.55)
const MAGIC := Color(0.55, 1.0, 0.45)

enum Prop { CANDLES, HUBCAP_TOTEM, BONE_CHIME, PAINTED_ROCKS }


func _init() -> void:
	kind = &"shaman"


func _junk() -> Array:
	return [CampJunk.Floor.SKULL_PILE, CampJunk.Floor.FLAG, CampJunk.Floor.TVS]


func _accent() -> Color:
	return MAGIC


func _shouts() -> Array[String]:
	return ["ROLL THE BONES!", "THE SPIRITS HUNGER!", "SEVEN IS SEVEN!", "FATE AWAITS!"]


func _draw_flair(_npc: Vector2i, feet: Vector2, _roof: float, t: float) -> void:
	CampFx.runes(self, feet + Vector2(-8, -40), DiceShamans.MAGIC, t)


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 11 + npc.y * 5) * 0.33
	var done := _used.has(npc)
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.CANDLES), t, _draw_prop)
	_draw_staff(Vector2(center.x - 30, floor_y), t)
	_draw_fire_pit(Vector2(center.x + 18, floor_y), t)
	_draw_shaman(Vector2(center.x - 8, floor_y), t)
	if done:
		draw_rect(Rect2(center.x + 4, floor_y - 9, 9, 9), BONE)
		draw_rect(Rect2(center.x + 16, floor_y - 9, 9, 9), BONE)
		draw_circle(Vector2(center.x + 8.5, floor_y - 4.5), 1.5, PIP)
	else:
		for i in 2:
			var at := Vector2(center.x + 4 + i * 18, floor_y - 62 + sin(t * 2.4 + i * 2.0) * 5.0)
			_draw_die(at, t * (1.4 + i * 0.5) + i, 1 + (int(t * 1.7) + i * 3) % 6)


## A bone die, spinning, showing `face` pips.
func _draw_die(at: Vector2, angle: float, face: int) -> void:
	draw_circle(at, 13, Color(MAGIC, 0.15 + 0.08 * sin(angle * 3.0)))
	draw_set_transform(at, angle, Vector2.ONE)
	draw_rect(Rect2(-8, -8, 16, 16), BONE)
	draw_rect(Rect2(-8, -8, 16, 16), BONE.darkened(0.4), false, 1.5)
	for pip: Vector2 in DiceShamanScreen.pips(face):
		draw_circle(pip * 5.0, 1.6, PIP)
	draw_set_transform(Vector2.ZERO)


## Staff with a goat skull, bones dangling from it.
func _draw_staff(base: Vector2, t: float) -> void:
	var top := base + Vector2(4, -78)
	draw_line(base, top, Color(0.35, 0.24, 0.14), 4)
	draw_circle(top + Vector2(0, -4), 8, BONE)
	draw_line(top + Vector2(-6, -8), top + Vector2(-14, -18), BONE.darkened(0.1), 3)
	draw_line(top + Vector2(6, -8), top + Vector2(14, -18), BONE.darkened(0.1), 3)
	draw_circle(top + Vector2(-3, -5), 2, PIP)
	draw_circle(top + Vector2(3, -5), 2, PIP)
	for i in 3:
		var hang := top + Vector2(-6 + i * 6, 6)
		var sway := sin(t * 3.0 + i) * 0.2
		draw_line(hang, hang + Vector2(0, 14).rotated(sway), BONE.darkened(0.2), 2)


## Stones around a fire of green-tinged flames and rising smoke.
func _draw_fire_pit(base: Vector2, t: float) -> void:
	for i in 4:
		draw_circle(base + Vector2(-12 + i * 8, -2), 4, Color(0.4, 0.38, 0.35))
	W.flame(self, base + Vector2(0, -4), 12.0, 16.0, t, 5.0)
	draw_circle(base + Vector2(0, -10), 9, Color(MAGIC, 0.25))
	for i in 3:
		var life := fposmod(t * 0.5 + i * 0.33, 1.0)
		draw_circle(base + Vector2(sin(t * 1.3 + i * 2.0) * 6.0, -24 - life * 40.0), 4.0 + life * 6.0,
				Color(SMOKE, 0.35 * (1.0 - life)))


## The shaman: hunched in his cloak, skull mask with glowing eyes, both hands
## raised to the dice.
func _draw_shaman(feet: Vector2, t: float) -> void:
	var sway := sin(t * 1.8) * 2.0
	var shoulders := feet + Vector2(sway, -40)
	draw_colored_polygon(PackedVector2Array([feet + Vector2(-16, 0), feet + Vector2(16, 0), shoulders + Vector2(11, 0),
			shoulders + Vector2(-11, 0)]), CLOAK)
	for i in 4:
		draw_rect(Rect2(feet + Vector2(-12 + i * 7, -14 - (i % 2) * 10), Vector2(6, 5)), CLOAK.lightened(0.15 + i * 0.05))
	var reach := sin(t * 2.4) * 3.0
	draw_line(shoulders + Vector2(8, 2), shoulders + Vector2(22, -14 + reach), CLOAK.darkened(0.2), 5)
	draw_line(shoulders + Vector2(-8, 2), shoulders + Vector2(4, -18 - reach), CLOAK.darkened(0.2), 5)
	var head := shoulders + Vector2(2, -10)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-11, 8), head + Vector2(0, -14), head + Vector2(11, 8)]), CLOAK.darkened(0.25))
	draw_circle(head, 8, MASK)
	var glow := Color(MAGIC, 0.7 + 0.3 * sin(t * 5.0))
	draw_circle(head + Vector2(-3, -1), 2.2, glow)
	draw_circle(head + Vector2(3, -1), 2.2, glow)
	draw_line(head + Vector2(-4, 5), head + Vector2(4, 5), PIP, 1.5)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.CANDLES:
			for i in 4:
				var at := base + Vector2(-21 + i * 14, 0)
				var h := 8.0 + (i * 5) % 9
				draw_rect(Rect2(at + Vector2(-2.5, -h), Vector2(5, h)), BONE.darkened(0.1))
				var flick := 1.0 + 0.25 * sin(t * 13.0 + i * 2.0)
				draw_circle(at + Vector2(0, -h - 4.0 * flick), 3.0 * flick, W.FIRE)
				draw_circle(at + Vector2(0, -h - 3.0), 1.6, W.BLAZE)
		Prop.HUBCAP_TOTEM:
			var top := minf(b * height - 10.0, 90.0)
			draw_line(base, base + Vector2(0, -top), Color(0.35, 0.24, 0.14), 4)
			for i in int(top / 24.0):
				var at := base + Vector2(0, -14 - i * 24)
				draw_circle(at, 10, W.CHROME.darkened(0.2 + 0.1 * (i % 2)))
				draw_circle(at, 4, W.SCRAP)
				draw_line(at + Vector2(-10, 0), at + Vector2(10, 0).rotated(sin(t + i) * 0.1), W.RUST, 1.5)
		Prop.BONE_CHIME:
			var top := base.y - b * height
			var hang := Vector2(base.x, top + 30)
			draw_line(Vector2(base.x, top), hang, Color(0.25, 0.2, 0.15), 1.5)
			draw_line(hang + Vector2(-16, 0), hang + Vector2(16, 0), Color(0.35, 0.24, 0.14), 3)
			for i in 5:
				var from := hang + Vector2(-14 + i * 7, 0)
				var swing := sin(t * 2.2 + i * 0.9) * 0.25
				draw_line(from, from + Vector2(0, 16 + (i % 3) * 5).rotated(swing), BONE, 3)
		Prop.PAINTED_ROCKS:
			draw_circle(base + Vector2(-10, -10), 12, Color(0.4, 0.37, 0.34))
			draw_circle(base + Vector2(12, -7), 8, Color(0.36, 0.33, 0.3))
			var c := Color(MAGIC, 0.6 + 0.4 * sin(t * 2.0))
			draw_arc(base + Vector2(-10, -10), 6, 0, TAU * 0.75, 10, c, 2)
			draw_line(base + Vector2(8, -9), base + Vector2(16, -5), c, 2)
