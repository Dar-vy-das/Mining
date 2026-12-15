class_name GrabRats
extends NpcCamps
## Draws every grab rat (Terrain.npc_cell &"grab"): a big goggled rat in a
## striped jumper perched on a stack of rusty safes, a crowbar in his
## paw, prying at a safe; the top safe's door swings and glints with
## loot. Around him: a stack of safes, a crate of dynamite with fizzing
## fuses, loot sacks, crowbars in a barrel (each camp picks its own), plus
## shared junk. One Smash & Grab (GrabScreen) per rat; after it the safes
## stand open and empty, and when you step out he is gone.

const FUR := Color(0.48, 0.44, 0.42)
const JUMPER := Color(0.15, 0.13, 0.13)
const SAFE := Color(0.4, 0.37, 0.35)
const LOOT := Color(1.0, 0.82, 0.25)

enum Prop { SAFE_STACK, DYNAMITE, LOOT_SACKS, CROWBARS }


func _init() -> void:
	kind = &"grab"


func _junk() -> Array:
	return [CampJunk.Floor.WRECK, CampJunk.Floor.SPEAKERS, CampJunk.Floor.FLAG]


func _accent() -> Color:
	return LOOT


func _shouts() -> Array[String]:
	return ["SMASH & GRAB!", "THREE OF A KIND!", "NO COPS DOWN HERE!", "ALL LOOT, NO RISK!"]


func _head_height() -> float:
	return 110.0


func _draw_flair(npc: Vector2i, feet: Vector2, _roof: float, t: float) -> void:
	if not is_open(npc):
		return
	# Coins and gems hopping out of the open safe.
	for i in 4:
		var life := fposmod(t * 0.9 + i * 0.25, 1.0)
		var at := feet + Vector2(16 + life * (14.0 + i * 6.0) * (1.0 if i % 2 == 0 else -0.6), -58 - sin(life * PI) * 30.0 + life * 20.0)
		draw_circle(at, 3.2, Color(LOOT if i % 2 == 0 else Color(0.5, 0.95, 1.0), 1.0 - life))


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 7 + npc.y * 3) * 0.41
	var done := _used.has(npc)
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.SAFE_STACK), t, _draw_prop)
	# His perch: two safes, the top one's door swinging.
	_draw_safe(Rect2(center.x - 4, floor_y - 30, 34, 30), t, false, done)
	_draw_safe(Rect2(center.x, floor_y - 56, 28, 26), t, true, done)
	_draw_rat(Vector2(center.x - 16, floor_y), t)


## A rusty safe; `swinging`: its door swings open now and then over the loot
## (empty once `done`).
func _draw_safe(rect: Rect2, t: float, swinging: bool, done: bool) -> void:
	draw_rect(rect, SAFE)
	draw_rect(rect, SAFE.darkened(0.5), false, 2.0)
	var dial := rect.get_center()
	if swinging:
		var gap := 0.5 + 0.5 * sin(t * 1.3)
		var inside := rect.grow(-3)
		draw_rect(inside, Color(0.08, 0.06, 0.05))
		if not done:
			for k in 3:
				draw_circle(inside.position + Vector2(5 + k * 8, inside.size.y - 4), 3.5, LOOT if k != 1 else Color(0.5, 0.95, 1.0))
		# The door, hinged on the left, foreshortened as it swings out.
		var w := rect.size.x * (1.0 - gap * 0.8)
		draw_rect(Rect2(rect.position.x - (rect.size.x - w) * 0.3, rect.position.y, w, rect.size.y), SAFE.lightened(0.08))
		dial = Vector2(rect.position.x + w * 0.5, rect.get_center().y)
	draw_circle(dial, 6, Color(0.15, 0.14, 0.13))
	draw_circle(dial, 4.5, W.CHROME.darkened(0.25))
	draw_line(dial, dial + Vector2.from_angle(t * 2.0) * 4.0, W.BLOOD, 1.5)
	W.rivet(self, rect.position + Vector2(4, 4), 1.6)
	W.rivet(self, Vector2(rect.end.x - 4, rect.position.y + 4), 1.6)


## The rat: hunched, goggles up on his head, striped jumper, a long tail
## curling, a crowbar in one paw.
func _draw_rat(feet: Vector2, t: float) -> void:
	var bob := sin(t * 3.0) * 1.5
	var tail := PackedVector2Array()
	for k in 8:
		var f := k / 7.0
		tail.append(feet + Vector2(-8 - f * 26.0, -6 - sin(f * 3.0 + t * 2.0) * 8.0 * f))
	draw_polyline(tail, Color(0.85, 0.6, 0.6), 2.5)
	var body := feet + Vector2(0, -26 + bob)
	draw_circle(body, 15, JUMPER)
	for k in 3:
		draw_line(body + Vector2(-13, -6 + k * 7), body + Vector2(13, -6 + k * 7), Color(0.75, 0.72, 0.68), 2.0)
	draw_line(feet + Vector2(-6, 0), body + Vector2(-5, 10), FUR.darkened(0.2), 4)
	draw_line(feet + Vector2(6, 0), body + Vector2(5, 10), FUR.darkened(0.2), 4)
	var head := body + Vector2(4, -20)
	draw_circle(head + Vector2(-9, -9), 7, FUR)  # ears
	draw_circle(head + Vector2(-9, -9), 4, Color(0.9, 0.6, 0.6))
	draw_circle(head + Vector2(7, -10), 7, FUR)
	draw_circle(head + Vector2(7, -10), 4, Color(0.9, 0.6, 0.6))
	draw_circle(head, 11, FUR)
	draw_colored_polygon(PackedVector2Array([head + Vector2(6, -4), head + Vector2(20, 3), head + Vector2(6, 7)]), FUR)
	draw_circle(head + Vector2(20, 3), 2.5, Color(0.95, 0.55, 0.6))
	for side: float in [-1.0, 1.0]:
		draw_line(head + Vector2(16, 4), head + Vector2(24, 4 + side * 4), Color(0.9, 0.9, 0.85), 1.0)
	# Goggles pushed up, a beady eye.
	draw_line(head + Vector2(-10, -6), head + Vector2(10, -8), Color(0.3, 0.2, 0.1), 2.5)
	draw_circle(head + Vector2(-1, -7), 4, W.CHROME.darkened(0.2))
	draw_circle(head + Vector2(-1, -7), 2.5, Color(0.4, 0.8, 1.0))
	draw_circle(head + Vector2(5, -1), 2, Color.BLACK)
	draw_circle(head + Vector2(5.5, -1.5), 0.7, Color.WHITE)
	# A red crowbar in his paw, prying at the top safe.
	var paw := body + Vector2(16, -2 + sin(t * 4.0) * 2.0)
	draw_line(body + Vector2(8, -2), paw, FUR.darkened(0.1), 4)
	var pry := sin(t * 4.0) * 0.25
	var bar_end := paw + Vector2.from_angle(-0.9 + pry) * 26.0
	draw_line(paw + Vector2.from_angle(-0.9 + pry) * -6.0, bar_end, W.BLOOD.darkened(0.1), 3.5)
	draw_arc(bar_end + Vector2(3, 0), 4.0, PI, TAU, 5, W.BLOOD.darkened(0.1), 3.0)
	draw_line(body + Vector2(-13, -4), body + Vector2(13, -4), Color(0.75, 0.72, 0.68), 2.0)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	match prop:
		Prop.SAFE_STACK:
			for i in mini(height, 2) + 1:
				_draw_safe(Rect2(base + Vector2(-18 + (i % 2) * 6, -26 - i * 26), Vector2(32, 26)), t + i, false, true)
		Prop.DYNAMITE:
			draw_rect(Rect2(base + Vector2(-22, -20), Vector2(44, 20)), Color(0.5, 0.33, 0.17))
			draw_string(W.title_font(), base + Vector2(-19, -5), "TNT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, W.BLOOD)
			for k in 4:
				var stick := base + Vector2(-15 + k * 10, -20)
				draw_rect(Rect2(stick + Vector2(-3, -16), Vector2(7, 16)), Color(0.8, 0.15, 0.1))
				var fuse := stick + Vector2(0, -16)
				draw_line(fuse, fuse + Vector2(2, -6), Color(0.2, 0.18, 0.15), 1.5)
				if (int(t * 6.0) + k) % 2 == 0:
					draw_circle(fuse + Vector2(2, -7), 2.5, W.BLAZE)
		Prop.LOOT_SACKS:
			for k in 2:
				var at := base + Vector2(-12 + k * 22, -14)
				draw_circle(at, 14 - k * 2, Color(0.55, 0.45, 0.3))
				draw_line(at + Vector2(-4, -12), at + Vector2(4, -12), Color(0.3, 0.2, 0.1), 3)
				draw_string(W.title_font(), at + Vector2(-5, 5), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.2, 0.45, 0.2))
			for k in 3:
				draw_circle(base + Vector2(-20 + k * 14, -3), 3, LOOT)
		Prop.CROWBARS:
			draw_rect(Rect2(base + Vector2(-13, -30), Vector2(26, 30)), W.RUST.darkened(0.2))
			draw_rect(Rect2(base + Vector2(-14, -24), Vector2(28, 3)), W.RUST_DARK)
			for k in 3:
				var top := base + Vector2(-8 + k * 8, -30 - 26 - k * 4)
				draw_line(base + Vector2(-6 + k * 6, -30), top, W.BLOOD.darkened(0.1), 3.5)
				draw_arc(top + Vector2(3, 0), 4.0, PI, TAU, 5, W.BLOOD.darkened(0.1), 3.0)
