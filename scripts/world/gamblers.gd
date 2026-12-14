class_name Gamblers
extends NpcCamps
## Draws the gambler in every gambler camp (Terrain.npc_cell &"gambler"): a
## shifty one-eyed dealer in a green visor and a long coat behind an
## upturned crate, sliding three rusty cans around on it. Around him a
## gambling den: a neon BET sign hung from the roof, a cracked safe spilling
## cash, a barrel of dice, a crate of bottles, a rat in a cage (each camp
## picks its own). One shell game (GamblerScreen) per gambler; after it he
## pockets the cans and tips his visor, and when you step out he is gone.

const SKIN := Color(0.78, 0.6, 0.48)
const COAT := Color(0.22, 0.2, 0.24)
const VISOR := Color(0.2, 0.75, 0.35)
const CRATE := Color(0.45, 0.3, 0.16)
const CAN := Color(0.62, 0.33, 0.14)

enum Prop { NEON_BET, SAFE, DICE_BARREL, BOTTLES, RAT_CAGE }


func _init() -> void:
	kind = &"gambler"


func _junk() -> Array:
	return [CampJunk.Floor.SPEAKERS, CampJunk.Floor.TVS, CampJunk.Floor.ROCKET]


func _accent() -> Color:
	return VISOR


func _shouts() -> Array[String]:
	return ["PSST! HEY, YOU!", "FIND THE NUGGET!", "EASY MONEY!", "DOUBLE OR NOTHING!"]


func _draw_flair(npc: Vector2i, feet: Vector2, _roof: float, t: float) -> void:
	if is_open(npc):
		CampFx.cash(self, feet + Vector2(0, -20), t)


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 3 + npc.y * 17) * 0.29
	var done := _used.has(npc)
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.NEON_BET), t, _draw_prop)
	_draw_gambler(Vector2(center.x, floor_y - 30), t, done)
	# The crate table in front of him, cans on top.
	var table := Rect2(center.x - 30, floor_y - 30, 60, 30)
	draw_rect(table, CRATE)
	draw_rect(table, CRATE.darkened(0.45), false, 2.0)
	draw_line(table.position, table.end, CRATE.darkened(0.3), 2.0)
	if not done:
		for i in 3:
			# Cans slide around each other in a slow loop.
			var phase := t * 1.6 + TAU * i / 3.0
			var x := center.x + cos(phase) * 18.0
			var depth := sin(phase)
			_draw_can(Vector2(x, floor_y - 30 - depth * 2.0), 1.0 - depth * 0.08)


func _draw_can(base: Vector2, s: float) -> void:
	var w := 10.0 * s
	var h := 16.0 * s
	draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(w, 0), base + Vector2(w * 0.8, -h),
			base + Vector2(-w * 0.8, -h)]), CAN)
	draw_line(base + Vector2(-w * 0.9, -h * 0.5), base + Vector2(w * 0.9, -h * 0.5), CAN.darkened(0.35), 2.0)
	draw_line(base + Vector2(-w * 0.8, -h), base + Vector2(w * 0.8, -h), CAN.lightened(0.2), 2.0)


## The dealer: hands shuffling over the table and a "!" while he wants a
## game; tipping his visor once it's played (`done`).
func _draw_gambler(seat: Vector2, t: float, done: bool) -> void:
	var lean := sin(t * 1.3) * 2.0
	var chest := seat + Vector2(lean, -26)
	draw_colored_polygon(PackedVector2Array([seat + Vector2(-18, 4), seat + Vector2(18, 4), chest + Vector2(13, -6),
			chest + Vector2(-13, -6)]), COAT)
	draw_line(chest + Vector2(0, -6), seat + Vector2(0, 4), COAT.lightened(0.15), 2.0)
	# Hands over the table.
	for side: float in [-1.0, 1.0]:
		var shoulder := chest + Vector2(side * 12, -2)
		var hand := seat + Vector2(side * 16 + (sin(t * 6.0 * side) * 6.0 if not done else 0.0), 0)
		draw_line(shoulder, hand, COAT.lightened(0.08), 6)
		draw_circle(hand, 4, SKIN)
	var head := chest + Vector2(0, -16)
	draw_circle(head, 12, SKIN)
	# Stubble, a smirk, one eye and a patch.
	draw_circle(head + Vector2(0, 6), 7, Color(SKIN.darkened(0.25), 0.6))
	draw_line(head + Vector2(-4, 5), head + Vector2(5, 3), Color(0.25, 0.12, 0.08), 2)
	draw_circle(head + Vector2(4, -2), 2.0, Color(0.1, 0.07, 0.05))
	draw_circle(head + Vector2(-4, -2), 4, Color(0.08, 0.06, 0.05))
	draw_line(head + Vector2(-12, -6), head + Vector2(10, 2), Color(0.08, 0.06, 0.05), 1.5)
	# Dealer's visor (lifted when tipping it).
	var lift := absf(sin(t * 4.0)) * 8.0 if done else 0.0
	var band := head + Vector2(0, -8 - lift)
	draw_rect(Rect2(band + Vector2(-12, -3), Vector2(24, 4)), Color(0.1, 0.08, 0.06))
	draw_colored_polygon(PackedVector2Array([band + Vector2(-12, 1), band + Vector2(12, 1), band + Vector2(18, 8),
			band + Vector2(-6, 8)]), Color(VISOR, 0.85))
	if not done:
		var at := head + Vector2(0, -44 + sin(t * 4.0) * 4.0)
		draw_circle(at, 13, W.OIL)
		draw_circle(at, 11, VISOR)
		draw_string(W.title_font(), at + Vector2(-5, 7), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, W.OIL)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.NEON_BET:
			var top := base.y - b * height
			var sign_at := Vector2(base.x, top + 30)
			draw_line(Vector2(base.x - 16, top), sign_at + Vector2(-16, -10), Color(0.12, 0.1, 0.08), 1.5)
			draw_line(Vector2(base.x + 16, top), sign_at + Vector2(16, -10), Color(0.12, 0.1, 0.08), 1.5)
			var on := fposmod(t * 1.7, 3.0) > 0.25
			var c := W.NEON if on else W.NEON.darkened(0.7)
			draw_rect(Rect2(sign_at + Vector2(-26, -12), Vector2(52, 24)), Color(0.06, 0.04, 0.05))
			if on:
				draw_rect(Rect2(sign_at + Vector2(-30, -16), Vector2(60, 32)), Color(c, 0.15))
			draw_string(W.title_font(), sign_at + Vector2(-17, 8), "BET", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
		Prop.SAFE:
			draw_rect(Rect2(base + Vector2(-22, -40), Vector2(44, 40)), Color(0.3, 0.32, 0.3))
			draw_rect(Rect2(base + Vector2(-22, -40), Vector2(44, 40)), Color(0.12, 0.12, 0.12), false, 2.0)
			draw_circle(base + Vector2(0, -20), 7, W.CHROME.darkened(0.3))
			draw_line(base + Vector2(-22, -40), base + Vector2(-10, -24), Color(0.08, 0.08, 0.08), 2)  # crack
			for i in 3:
				var bill := base + Vector2(14 + i * 6, -4 - i * 3)
				draw_rect(Rect2(bill, Vector2(16, 7)), Color(0.45, 0.7, 0.35))
		Prop.DICE_BARREL:
			draw_rect(Rect2(base + Vector2(-16, -38), Vector2(32, 38)), CRATE.darkened(0.1))
			for y: float in [-32.0, -8.0]:
				draw_rect(Rect2(base + Vector2(-17, y), Vector2(34, 3)), W.SCRAP)
			for i in 2:
				var d := base + Vector2(-10 + i * 14, -50 + sin(t * 3.0 + i) * 2.0)
				draw_rect(Rect2(d, Vector2(11, 11)), Color(0.95, 0.92, 0.85))
				draw_circle(d + Vector2(5.5, 5.5), 1.6, W.OIL)
		Prop.BOTTLES:
			draw_rect(Rect2(base + Vector2(-24, -20), Vector2(48, 20)), CRATE)
			for i in 4:
				var c := Color(0.3, 0.5, 0.25) if i % 2 == 0 else Color(0.5, 0.35, 0.15)
				draw_rect(Rect2(base + Vector2(-20 + i * 11, -38), Vector2(8, 18)), c)
				draw_rect(Rect2(base + Vector2(-18 + i * 11, -44), Vector2(4, 6)), c.darkened(0.2))
		Prop.RAT_CAGE:
			var cage := Rect2(base + Vector2(-18, -34), Vector2(36, 34))
			var rat := base + Vector2(sin(t * 2.0) * 8.0, -8)
			draw_circle(rat, 6, Color(0.45, 0.42, 0.4))
			draw_circle(rat + Vector2(6, -2), 3, Color(0.5, 0.46, 0.44))
			draw_line(rat + Vector2(-6, 0), rat + Vector2(-14, -4 + sin(t * 8.0) * 3.0), Color(0.75, 0.55, 0.5), 1.5)
			for i in 6:
				var x := cage.position.x + i * cage.size.x / 5.0
				draw_line(Vector2(x, cage.position.y), Vector2(x, cage.end.y), W.CHROME.darkened(0.35), 2)
			draw_rect(Rect2(cage.position - Vector2(2, 2), Vector2(cage.size.x + 4, 4)), W.SCRAP)
