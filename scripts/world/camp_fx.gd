class_name CampFx
extends RefCounted
## Shared bits of life every NPC camp and shop gets (NpcCamps, Shops): a
## pulsing light pool in its accent colour, dust motes drifting in it, a
## bouncing arrow over an NPC you can still visit, and a speech bubble
## popping up now and then with one of its shouted lines.

const W := preload("res://scripts/ui/wasteland.gd")
## Seconds between shouts, and how long a bubble stays up.
const SHOUT_EVERY := 4.5
const SHOUT_TIME := 2.0
const SHOUT_SIZE := 15


## A soft light pool around `at`, breathing.
static func glow(item: CanvasItem, at: Vector2, color: Color, t: float, radius := 90.0) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	item.draw_circle(at, radius * 1.25, Color(color, 0.04 + 0.02 * pulse))
	item.draw_circle(at, radius * 0.8, Color(color, 0.06 + 0.03 * pulse))
	item.draw_circle(at, radius * 0.4, Color(color, 0.05 + 0.03 * pulse))


## Dust motes drifting up through the light around `at`.
static func motes(item: CanvasItem, at: Vector2, color: Color, t: float, spread := 80.0) -> void:
	for i in 10:
		var life := fposmod(t * 0.25 + i * 0.1, 1.0)
		var x := at.x + sin(i * 2.3 + t * 0.7) * spread * 0.8
		var y := at.y + spread * 0.4 - life * spread * 1.2
		item.draw_circle(Vector2(x, y), 1.0 + (i % 3) * 0.6, Color(color.lightened(0.5), 0.5 * sin(life * PI)))


## A chevron bouncing over an NPC that is still open for business.
static func arrow(item: CanvasItem, at: Vector2, color: Color, t: float) -> void:
	var tip := at + Vector2(0, -absf(sin(t * 4.0)) * 10.0)
	var points := PackedVector2Array([tip, tip + Vector2(-14, -15), tip + Vector2(-6, -15), tip + Vector2(-6, -27),
			tip + Vector2(6, -27), tip + Vector2(6, -15), tip + Vector2(14, -15)])
	item.draw_colored_polygon(points, Color.BLACK)
	var inner := PackedVector2Array()
	for p in points:
		inner.append(tip + (p - tip) * 0.7 + Vector2(0, -3))
	item.draw_colored_polygon(inner, color.lightened(0.2))


## Every SHOUT_EVERY seconds, a speech bubble pops over `at` with the next of
## `lines` (each camp starts at its own point in time via `t`).
static func shout(item: CanvasItem, at: Vector2, lines: Array[String], t: float, color := W.SAND) -> void:
	if lines.is_empty():
		return
	var phase := fposmod(t, SHOUT_EVERY)
	if phase > SHOUT_TIME:
		return
	var line := lines[int(t / SHOUT_EVERY) % lines.size()]
	var pop := minf(1.0, phase * 8.0) * (1.0 + 0.15 * maxf(0.0, 1.0 - phase * 4.0))
	var fade := clampf((SHOUT_TIME - phase) * 4.0, 0.0, 1.0)
	var font := W.title_font()
	var text_size := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, SHOUT_SIZE)
	var wobble := sin(t * 18.0) * 1.5 if phase < 0.6 else 0.0
	item.draw_set_transform(at + Vector2(wobble, 0), sin(t * 3.0) * 0.04, Vector2.ONE * pop)
	var box := Rect2(Vector2(-text_size.x / 2.0 - 8, -text_size.y - 8), Vector2(text_size.x + 16, text_size.y + 10))
	item.draw_colored_polygon(PackedVector2Array([Vector2(-6, box.end.y - 1), Vector2(6, box.end.y - 1), Vector2(-2, box.end.y + 9)]),
			Color(0.98, 0.95, 0.85, fade))
	item.draw_rect(box.grow(2), Color(0, 0, 0, fade))
	item.draw_rect(box, Color(0.98, 0.95, 0.85, fade))
	item.draw_string(font, Vector2(-text_size.x / 2.0, -6), line, HORIZONTAL_ALIGNMENT_LEFT, -1, SHOUT_SIZE,
			Color(color.darkened(0.55), fade))
	item.draw_set_transform(Vector2.ZERO)


## A rotating siren beacon on a post top at `at`, sweeping a beam of light.
static func beacon(item: CanvasItem, at: Vector2, color: Color, t: float) -> void:
	var angle := t * 5.0
	for side: float in [0.0, PI]:
		var dir := Vector2.from_angle(angle + side)
		var spread := dir.orthogonal() * 18.0
		var far := at + dir * 110.0
		item.draw_colored_polygon(PackedVector2Array([at, far + spread, far - spread]), Color(color, 0.12 * (0.6 + 0.4 * absf(dir.x))))
	item.draw_rect(Rect2(at + Vector2(-7, 2), Vector2(14, 5)), W.SCRAP)
	item.draw_circle(at, 7, color.darkened(0.2))
	item.draw_circle(at + Vector2.from_angle(angle) * 3.0, 3.5, color.lightened(0.6))


## A disco ball hanging from `roof` at x, spinning, throwing coloured spots
## around the cave.
static func disco(item: CanvasItem, top: Vector2, drop: float, t: float) -> void:
	var ball := top + Vector2(0, drop)
	item.draw_line(top, ball, W.CHROME.darkened(0.4), 1.5)
	var colors: Array[Color] = [W.NEON, W.NEON_CYAN, W.HAZARD, Color(0.6, 1, 0.4)]
	for i in 8:
		var a := t * 1.3 + i * TAU / 8.0
		var spot := ball + Vector2(cos(a) * (70.0 + 20.0 * sin(i * 1.7)), 30.0 + sin(a * 0.7 + i) * 35.0)
		item.draw_circle(spot, 5.0 + (i % 3), Color(colors[i % colors.size()], 0.35))
		if i % 2 == 0:
			item.draw_line(ball, spot, Color(colors[i % colors.size()], 0.08), 4.0)
	item.draw_circle(ball, 9, W.CHROME.darkened(0.2))
	for k in 6:
		var facet := ball + Vector2(cos(t * 3.0 + k * 1.05) * 5.0, -5.0 + (k % 3) * 4.0)
		if cos(t * 3.0 + k * 1.05) > 0.0:
			item.draw_rect(Rect2(facet - Vector2(1.5, 1.5), Vector2(3, 3)), colors[k % colors.size()].lightened(0.4))


## Embers rising off a fire at `at`, wobbling and dimming.
static func embers(item: CanvasItem, at: Vector2, t: float, count := 9, height := 90.0) -> void:
	for i in count:
		var life := fposmod(t * 0.6 + i * 0.113, 1.0)
		var p := at + Vector2(sin(t * 2.0 + i * 1.9) * 12.0 * life, -life * height)
		item.draw_circle(p, 2.2 * (1.0 - life) + 0.6, Color(W.FIRE.lerp(W.BLAZE, fposmod(i * 0.37, 1.0)), 1.0 - life))


## Puffs of steam hissing out of a pipe end at `at` now and then.
static func steam(item: CanvasItem, at: Vector2, t: float) -> void:
	var burst := fposmod(t, 3.0)
	if burst > 1.4:
		return
	for i in 5:
		var life := fposmod(burst * 1.6 + i * 0.2, 1.0)
		item.draw_circle(at + Vector2(life * 24.0, -life * 30.0 + sin(i) * 4.0), 4.0 + life * 9.0, Color(0.9, 0.92, 0.95, 0.4 * (1.0 - life)))


## Glowing runes orbiting `at`, ghost wisps curling up between them.
static func runes(item: CanvasItem, at: Vector2, color: Color, t: float) -> void:
	for i in 5:
		var a := t * 0.9 + i * TAU / 5.0
		var p := at + Vector2(cos(a) * 46.0, sin(a) * 14.0 - 10.0)
		var front := sin(a) > 0.0
		var c := Color(color, 0.85 if front else 0.35)
		match i % 3:
			0:
				item.draw_line(p + Vector2(-4, -5), p + Vector2(4, 5), c, 2.0)
				item.draw_line(p + Vector2(4, -5), p + Vector2(-4, 5), c, 2.0)
			1:
				item.draw_arc(p, 5.0, 0.0, TAU * 0.75, 8, c, 2.0)
			2:
				item.draw_polyline(PackedVector2Array([p + Vector2(0, -6), p + Vector2(5, 4), p + Vector2(-5, 4), p + Vector2(0, -6)]), c, 2.0)
	for i in 2:
		var life := fposmod(t * 0.35 + i * 0.5, 1.0)
		var base := at + Vector2(-20 + i * 40, 10 - life * 70.0)
		var wisp := PackedVector2Array()
		for k in 6:
			wisp.append(base + Vector2(sin(t * 3.0 + k * 0.8 + i) * 5.0, -k * 5.0))
		item.draw_polyline(wisp, Color(color, 0.4 * sin(life * PI)), 3.0)
		item.draw_circle(wisp[5], 4.0, Color(color.lightened(0.4), 0.5 * sin(life * PI)))


## A burst of confetti every few seconds from `at`.
static func confetti(item: CanvasItem, at: Vector2, t: float) -> void:
	var burst := fposmod(t, 3.2)
	if burst > 1.8:
		return
	var colors: Array[Color] = [W.NEON, W.NEON_CYAN, W.HAZARD, Color(0.5, 1, 0.4), W.FIRE]
	for i in 16:
		var dir := Vector2.from_angle(-PI / 2.0 + sin(i * 2.3) * 1.3)
		var p := at + dir * burst * 80.0 + Vector2(sin(burst * 6.0 + i) * 4.0, burst * burst * 40.0)
		var spin := burst * 9.0 + i
		var c := Color(colors[i % colors.size()], clampf((1.8 - burst) * 2.0, 0.0, 1.0))
		item.draw_line(p - Vector2.from_angle(spin) * 3.0, p + Vector2.from_angle(spin) * 3.0, c, 3.0)


## Banknotes fluttering down around `at`.
static func cash(item: CanvasItem, at: Vector2, t: float) -> void:
	for i in 5:
		var life := fposmod(t * 0.3 + i * 0.2, 1.0)
		var p := at + Vector2(-40 + i * 20 + sin(t * 2.0 + i) * 10.0, -70 + life * 80.0)
		var tilt := sin(t * 4.0 + i * 1.3) * 0.6
		var a := clampf(sin(life * PI) * 1.5, 0.0, 1.0)
		item.draw_set_transform(p, tilt, Vector2(1.0, absf(cos(t * 3.0 + i))))
		item.draw_rect(Rect2(-7, -4, 14, 8), Color(0.45, 0.75, 0.4, a))
		item.draw_circle(Vector2.ZERO, 2.0, Color(0.25, 0.5, 0.25, a))
		item.draw_set_transform(Vector2.ZERO)


## A little canary flitting around `at` in a figure of eight.
static func canary(item: CanvasItem, at: Vector2, t: float) -> void:
	var p := at + Vector2(sin(t * 0.9) * 40.0, sin(t * 1.8) * 14.0)
	var facing := 1.0 if cos(t * 0.9) >= 0.0 else -1.0
	var flap := 1.0 + absf(sin(t * 22.0)) * 4.0  # never flat (a flat wing is no polygon)
	item.draw_circle(p, 4.5, Color(1, 0.88, 0.2))
	item.draw_circle(p + Vector2(4 * facing, -3), 3.0, Color(1, 0.9, 0.25))
	item.draw_line(p + Vector2(6 * facing, -2), p + Vector2(10 * facing, -2), W.FIRE, 2.0)
	item.draw_circle(p + Vector2(5 * facing, -4), 0.9, Color.BLACK)
	item.draw_line(p + Vector2(0, -1), p + Vector2(-1 * facing, -3 - flap), Color(0.95, 0.75, 0.15), 3.0)


## Roof junk (CampJunk.roof) hanging over the cave columns of a camp whose
## NPC stands at `npc` (`center`: his cell's local centre): one in most
## columns at least 2 tall, picked per column.
static func roof_junk(item: CanvasItem, npc: Vector2i, cave: Array[Vector2i], center: Vector2, t: float, accent: Color) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var tops := {}
	for c in cave:
		tops[c.x] = mini(tops.get(c.x, c.y), c.y)
	for x: int in tops:
		if x == npc.x or npc.y - tops[x] < 1:
			continue
		var roll := hash([npc, x, &"roof"])
		if roll % 10 < 3:
			continue
		var top := Vector2(center.x + (x - npc.x) * b, center.y + (tops[x] - npc.y) * b - b / 2.0)
		CampJunk.roof(item, (roll >> 4) % CampJunk.Roof.size(), top, t + x * 0.7, accent)
