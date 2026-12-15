class_name Safecrackers
extends NpcCamps
## Draws every safecracker (Terrain.npc_cell &"vault"): a big round vault
## door bolted into the cave wall, its spoked handle creaking round and a
## keypad blinking, and a hunched old weasel in a trench coat and headlamp
## with a stethoscope pressed to it, tapping numbers. Around him: a thermal
## lance on a tripod spraying sparks, a stack of gold bars, an alarm bell on
## a pole, a chalkboard scrawled with codes (each camp picks its own), plus
## shared junk. One Vault Crack (VaultScreen) per safecracker; after it the
## door hangs open and empty, and when you step out he is gone.

const FUR := Color(0.55, 0.4, 0.26)
const COAT := Color(0.32, 0.27, 0.2)
const VAULT := Color(0.46, 0.48, 0.5)
const GOLD := Color(1.0, 0.8, 0.25)
const CODE_GREEN := Color(0.4, 1.0, 0.45)

enum Prop { LANCE, GOLD_BARS, ALARM, CHALKBOARD }


func _init() -> void:
	kind = &"vault"


func _junk() -> Array:
	return [CampJunk.Floor.TVS, CampJunk.Floor.SKULL_PILE, CampJunk.Floor.ROCKET]


func _accent() -> Color:
	return CODE_GREEN


func _shouts() -> Array[String]:
	return ["CRACK THE CODE!", "FOUR LITTLE NUMBERS!", "LISTEN TO IT CLICK!", "SIX TRIES, SWEETHEART!"]


func _head_height() -> float:
	return 100.0


func _draw_flair(npc: Vector2i, feet: Vector2, _roof: float, t: float) -> void:
	if not is_open(npc):
		return
	# Code digits and question marks drifting up off the door.
	var font := W.title_font()
	for i in 4:
		var life := fposmod(t * 0.5 + i * 0.25, 1.0)
		var at := feet + Vector2(26 + sin(life * 6.0 + i) * 10.0, -40 - life * 70.0)
		var glyph := "?" if i % 2 == 0 else str(posmod(i * 3 + int(t), 6) + 1)
		draw_string(font, at, glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color(CODE_GREEN, (1.0 - life) * 0.9))


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 7 + npc.y * 3) * 0.41
	var done := _used.has(npc)
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.CHALKBOARD), t, _draw_prop)
	_draw_vault(Vector2(center.x + 10, floor_y - 30), t, done)
	_draw_weasel(Vector2(center.x - 14, floor_y), t)


## The vault door: a riveted steel disc in a frame, a three-spoke handle
## turning in fits, a keypad flashing; swung open (and empty) once `done`.
func _draw_vault(at: Vector2, t: float, done: bool) -> void:
	draw_rect(Rect2(at - Vector2(30, 30), Vector2(60, 60)), Color(0.2, 0.2, 0.21))
	draw_rect(Rect2(at - Vector2(30, 30), Vector2(60, 60)), Color(0.08, 0.08, 0.08), false, 2.0)
	if done:
		draw_circle(at, 25, Color(0.05, 0.04, 0.04))
		# The door swung out to the side, seen edge-on.
		draw_rect(Rect2(at + Vector2(24, -26), Vector2(10, 52)), VAULT.darkened(0.2))
		draw_rect(Rect2(at + Vector2(24, -26), Vector2(10, 52)), Color(0.08, 0.08, 0.08), false, 1.5)
		return
	draw_circle(at, 26, Color(0.1, 0.1, 0.1))
	draw_circle(at, 24, VAULT)
	draw_arc(at, 19, 0, TAU, 24, VAULT.darkened(0.3), 2.0)
	for k in 8:
		W.rivet(self, at + Vector2.from_angle(TAU * k / 8.0) * 21.5, 1.4)
	var turn := floorf(t * 1.5) * 0.7 + smoothstep(0.0, 0.25, fposmod(t * 1.5, 1.0)) * 0.7
	for k in 3:
		var a := turn + TAU * k / 3.0
		draw_line(at, at + Vector2.from_angle(a) * 15.0, W.CHROME.darkened(0.1), 3.0)
		draw_circle(at + Vector2.from_angle(a) * 15.0, 2.5, W.CHROME)
	draw_circle(at, 5, W.CHROME.darkened(0.4))
	# The keypad on the frame, its little screen flashing.
	var pad := Rect2(at + Vector2(-28, -27), Vector2(12, 16))
	draw_rect(pad, Color(0.12, 0.12, 0.12))
	var blink := int(t * 4.0) % 3
	draw_rect(Rect2(pad.position + Vector2(2, 2), Vector2(8, 3)), CODE_GREEN if blink != 0 else W.BLOOD)
	for k in 4:
		draw_rect(Rect2(pad.position + Vector2(2 + (k % 2) * 4, 7 + (k >> 1) * 4), Vector2(3, 3)), W.CHROME.darkened(0.3))


## The safecracker: an old weasel hunched in a trench coat, a headlamp on his
## brow, one ear-tip of a stethoscope in, its chest piece on the door, the
## other paw tapping at the keypad.
func _draw_weasel(feet: Vector2, t: float) -> void:
	var lean := sin(t * 1.6) * 1.5
	var tail := PackedVector2Array()
	for k in 7:
		var f := k / 6.0
		tail.append(feet + Vector2(-10 - f * 18.0, -8 + sin(f * 2.5 + t * 1.5) * 4.0 - f * 6.0))
	draw_polyline(tail, FUR.darkened(0.15), 5.0)
	draw_line(feet + Vector2(-5, 0), feet + Vector2(-4, -12), COAT.darkened(0.3), 4)
	draw_line(feet + Vector2(6, 0), feet + Vector2(5, -12), COAT.darkened(0.3), 4)
	var body := feet + Vector2(2 + lean, -24)
	draw_colored_polygon(PackedVector2Array([body + Vector2(-12, -12), body + Vector2(10, -14), body + Vector2(14, 14),
			body + Vector2(-14, 14)]), COAT)
	draw_line(body + Vector2(-1, -12), body + Vector2(1, 14), COAT.darkened(0.35), 1.5)
	draw_circle(body + Vector2(4, 0), 1.4, Color(0.15, 0.12, 0.08))
	draw_circle(body + Vector2(4, 6), 1.4, Color(0.15, 0.12, 0.08))
	var head := body + Vector2(10, -18)
	draw_circle(head + Vector2(-6, -9), 4, FUR.darkened(0.1))
	draw_circle(head, 10, FUR)
	draw_colored_polygon(PackedVector2Array([head + Vector2(4, -5), head + Vector2(17, 1), head + Vector2(4, 6)]), FUR)
	draw_circle(head + Vector2(17, 1), 2.2, Color(0.15, 0.1, 0.08))
	draw_circle(head + Vector2(4, -2), 1.8, Color.BLACK)
	# Bushy white brow and whiskers.
	draw_line(head + Vector2(1, -6), head + Vector2(8, -6), Color(0.92, 0.9, 0.85), 2.0)
	for side: float in [-1.0, 1.0]:
		draw_line(head + Vector2(13, 3), head + Vector2(21, 3 + side * 3), Color(0.9, 0.9, 0.85), 1.0)
	# Headlamp: strap, lamp and a flickering beam onto the door.
	draw_line(head + Vector2(-9, -6), head + Vector2(6, -10), Color(0.15, 0.12, 0.1), 2.5)
	var lamp := head + Vector2(5, -10)
	draw_circle(lamp, 3.5, W.CHROME.darkened(0.2))
	var beam_alpha := 0.2 + 0.08 * sin(t * 13.0)
	draw_colored_polygon(PackedVector2Array([lamp, lamp + Vector2(26, -4), lamp + Vector2(26, 14)]), Color(1.0, 0.95, 0.7, beam_alpha))
	draw_circle(lamp, 2, Color(1.0, 0.95, 0.7))
	# Stethoscope: ear tip in, tube down to the chest piece on the door.
	var chest := body + Vector2(26, -4)
	var tube := PackedVector2Array([head + Vector2(-4, 4), body + Vector2(6, -6), body + Vector2(18, 2), chest])
	draw_polyline(tube, Color(0.15, 0.15, 0.15), 2.0)
	draw_circle(chest, 3.5, W.CHROME)
	# Paw tapping at the keypad, now and then.
	var tap := maxf(0.0, sin(t * 7.0)) * 3.0
	draw_line(body + Vector2(8, -8), body + Vector2(22, -22 + tap), FUR.darkened(0.1), 3.5)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	match prop:
		Prop.LANCE:
			# A tripod with a thermal lance spraying sparks at the wall.
			for dx: float in [-14.0, 0.0, 14.0]:
				draw_line(base + Vector2(dx, 0), base + Vector2(0, -30), Color(0.3, 0.3, 0.3), 2.5)
			var tip := base + Vector2(20, -36)
			draw_line(base + Vector2(-8, -28), tip, W.CHROME.darkened(0.2), 5)
			draw_circle(tip, 4 + sin(t * 30.0), Color(1.0, 0.9, 0.6))
			for k in 6:
				var life := fposmod(t * 2.5 + k * 0.17, 1.0)
				var dir := Vector2.from_angle(-PI / 2.0 + (k - 2.5) * 0.45)
				draw_circle(tip + dir * life * 24.0 + Vector2(0, life * life * 14.0), 1.6, Color(W.BLAZE, 1.0 - life))
		Prop.GOLD_BARS:
			var rows := mini(height, 2) + 1
			for r in rows:
				for k in rows - r + 1:
					var bar := Rect2(base + Vector2(-22 + k * 15 + r * 7, -9 - r * 9), Vector2(14, 8))
					draw_rect(bar, GOLD)
					draw_rect(bar, GOLD.darkened(0.45), false, 1.0)
			if int(t * 2.0) % 3 == 0:
				var glint := base + Vector2(-10 + fposmod(t * 20.0, 30.0), -12)
				draw_line(glint + Vector2(-3, 0), glint + Vector2(3, 0), Color.WHITE, 1.0)
				draw_line(glint + Vector2(0, -3), glint + Vector2(0, 3), Color.WHITE, 1.0)
		Prop.ALARM:
			draw_line(base, base + Vector2(0, -48), Color(0.3, 0.3, 0.3), 3.0)
			var ring := sin(t * 40.0) * 2.0 if int(t * 0.7) % 3 == 0 else 0.0
			var bell := base + Vector2(ring, -52)
			draw_circle(bell, 10, W.BLOOD)
			draw_circle(bell, 10, W.BLOOD.darkened(0.4), false, 1.5)
			draw_circle(bell + Vector2(-3, -3), 3, W.BLOOD.lightened(0.4))
			draw_circle(bell + Vector2(0, 9), 2.5, W.CHROME)
			if ring != 0.0:
				for side: float in [-1.0, 1.0]:
					draw_arc(bell, 16.0, -0.6 + (0.0 if side > 0 else PI), 0.6 + (0.0 if side > 0 else PI), 5, Color(W.BLOOD, 0.7), 2.0)
		Prop.CHALKBOARD:
			var board := Rect2(base + Vector2(-20, -42), Vector2(40, 28))
			draw_line(base + Vector2(-14, 0), board.position + Vector2(6, 28), Color(0.4, 0.28, 0.15), 2.5)
			draw_line(base + Vector2(14, 0), board.position + Vector2(34, 28), Color(0.4, 0.28, 0.15), 2.5)
			draw_rect(board, Color(0.12, 0.2, 0.15))
			draw_rect(board, Color(0.4, 0.28, 0.15), false, 2.5)
			var font := W.title_font()
			draw_string(font, board.position + Vector2(4, 12), "3?5?", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.9, 0.9, 0.85, 0.8))
			draw_string(font, board.position + Vector2(4, 24), "%d1%d6" % [posmod(int(t * 0.5), 6) + 1, posmod(int(t * 0.5) + 2, 6) + 1],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(CODE_GREEN, 0.8))
