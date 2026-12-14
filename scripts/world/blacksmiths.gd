class_name Blacksmiths
extends NpcCamps
## Draws every blacksmith (Terrain.npc_cell &"smith"): a bald, bearded smith
## in a leather apron hammering a glowing bar on an anvil, sparks flying on
## every blow, a forge of scrap bricks roaring beside him. Around him: a
## bellows, a stack of finished bars, a quench barrel steaming, a rack of
## tongs, a crucible pouring molten metal (each camp picks its own). Land in
## his tile to smelt ores into bars (SmithScreen); he stays, so every visit
## opens it again.

const SKIN := Color(0.66, 0.44, 0.32)
const APRON := Color(0.38, 0.24, 0.14)
const BEARD := Color(0.3, 0.2, 0.14)
const IRON := Color(0.22, 0.22, 0.24)
const BRICK := Color(0.45, 0.2, 0.12)
const GLOW := Color(1.0, 0.55, 0.15)
const HOT := Color(1.0, 0.85, 0.4)

enum Prop { BELLOWS, BAR_STACK, QUENCH_BARREL, TONG_RACK, CRUCIBLE }


func _init() -> void:
	kind = &"smith"


func _junk() -> Array:
	return [CampJunk.Floor.FLAME_TOTEM, CampJunk.Floor.SKULL_PILE, CampJunk.Floor.FLAG]


func _accent() -> Color:
	return W.FIRE


func _shouts() -> Array[String]:
	return ["ORE IN! BARS OUT!", "HOT! HOT! HOT!", "SMELT IT, GENIUS!", "BARS STACK!"]


func _draw_flair(_npc: Vector2i, feet: Vector2, roof: float, t: float) -> void:
	CampFx.embers(self, feet + Vector2(-31, -40), t, 12, feet.y - roof - 50.0)


func _draw_camp(npc: Vector2i, cave: Array[Vector2i]) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var t := _time + float(npc.x * 3 + npc.y * 17) * 0.41
	_draw_props(npc, cave, _props_for(npc, Prop.values(), Prop.BAR_STACK), t, _draw_prop)
	_draw_forge(Vector2(center.x - 30, floor_y), t)
	var swing := fposmod(t * 1.6, 1.0)
	_draw_anvil(Vector2(center.x + 16, floor_y), t, swing)
	_draw_smith(Vector2(center.x - 4, floor_y), t, swing)


## A forge of scrap bricks with coals glowing and flames licking out.
func _draw_forge(base: Vector2, t: float) -> void:
	draw_rect(Rect2(base + Vector2(-16, -34), Vector2(30, 34)), BRICK)
	for row in 4:
		var y := base.y - 8 - row * 8
		draw_line(Vector2(base.x - 16, y), Vector2(base.x + 14, y), BRICK.darkened(0.4), 1.0)
	var mouth := Rect2(base + Vector2(-10, -26), Vector2(18, 12))
	draw_rect(mouth, Color(0.1, 0.04, 0.02))
	draw_rect(mouth.grow(-2), GLOW.lerp(HOT, 0.5 + 0.5 * sin(t * 9.0)))
	W.flame(self, base + Vector2(-1, -34), 14.0, 18.0, t, 3.0)
	draw_circle(base + Vector2(-1, -24), 22, Color(GLOW, 0.12 + 0.05 * sin(t * 7.0)))


## The anvil with a glowing bar on it; a burst of sparks when the hammer lands.
func _draw_anvil(base: Vector2, _t: float, swing: float) -> void:
	draw_rect(Rect2(base + Vector2(-6, -12), Vector2(12, 12)), IRON)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-14, -12), base + Vector2(14, -12), base + Vector2(20, -20),
			base + Vector2(-22, -20), base + Vector2(-26, -16)]), IRON.lightened(0.1))
	draw_rect(Rect2(base + Vector2(-8, -24), Vector2(18, 4)), HOT)
	if swing < 0.25:
		var life := swing / 0.25
		for i in 6:
			var dir := Vector2.from_angle(-PI * 0.95 + i * PI * 0.18)
			var spark := base + Vector2(0, -24) + dir * life * 26.0 + Vector2(0, life * life * 14.0)
			draw_line(spark, spark - dir * 4.0, Color(HOT, 1.0 - life), 2.0)


## The smith: bald, big beard, leather apron, hammer raised and falling.
func _draw_smith(feet: Vector2, t: float, swing: float) -> void:
	var hip := feet + Vector2(0, -24)
	for side: float in [-1.0, 1.0]:
		draw_line(hip + Vector2(side * 5, 0), feet + Vector2(side * 8, 0), IRON, 7)
	var chest := hip + Vector2(0, -24)
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-13, 2), hip + Vector2(13, 2), chest + Vector2(13, -4),
			chest + Vector2(-13, -4)]), SKIN.darkened(0.1))
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-10, 6), hip + Vector2(10, 6), chest + Vector2(7, 2),
			chest + Vector2(-7, 2)]), APRON)
	# Hammer arm: raised high, then down on the anvil (swing 0 = the blow).
	var lift := 1.0 - pow(1.0 - swing, 3.0) if swing > 0.25 else 0.0
	var shoulder := chest + Vector2(9, -2)
	var angle := lerpf(0.35, -1.9, lift)
	var hand := shoulder + Vector2(18, 0).rotated(angle)
	draw_line(shoulder, hand, SKIN, 6)
	var head := hand + Vector2(12, 0).rotated(angle - PI / 2.0 + 0.2)
	draw_line(hand, head, Color(0.4, 0.28, 0.16), 3)
	draw_rect(Rect2(head - Vector2(6, 5), Vector2(12, 10)), IRON.lightened(0.2))
	draw_line(chest + Vector2(-9, -2), chest + Vector2(-14, 14), SKIN, 6)
	var face := chest + Vector2(0, -14 + sin(t * 2.0) * 0.5)
	draw_circle(face, 11, SKIN)
	draw_colored_polygon(PackedVector2Array([face + Vector2(-9, 2), face + Vector2(9, 2), face + Vector2(4, 18),
			face + Vector2(-4, 18)]), BEARD)
	draw_rect(Rect2(face + Vector2(-8, -4), Vector2(16, 4)), Color(0.1, 0.1, 0.1))  # goggles
	draw_circle(face + Vector2(-4, -2), 2.5, GLOW)
	draw_circle(face + Vector2(4, -2), 2.5, GLOW)


func _draw_prop(prop: int, base: Vector2, height: int, t: float) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	match prop:
		Prop.BELLOWS:
			var squeeze := 0.75 + 0.25 * sin(t * 3.0)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-20, -8), base + Vector2(14, -14 - 10 * squeeze),
					base + Vector2(14, -2), base + Vector2(-20, -2)]), APRON.lightened(0.1))
			draw_line(base + Vector2(-20, -5), base + Vector2(-32, -5), IRON, 3)
			draw_line(base + Vector2(14, -14 - 10 * squeeze), base + Vector2(22, -24 - 10 * squeeze), Color(0.4, 0.28, 0.16), 3)
		Prop.BAR_STACK:
			var colors: Array[Color] = [Items.color(&"copper"), Items.color(&"iron"), Items.color(&"silver"),
					Items.color(&"gold"), Items.color(&"copper"), Items.color(&"gold")]
			var k := 0
			for row in 3:
				for i in 3 - row:
					var at := base + Vector2(-20 + i * 14 + row * 7, -7 - row * 7)
					var c := colors[k % colors.size()]
					draw_colored_polygon(PackedVector2Array([at, at + Vector2(12, 0), at + Vector2(10, -6), at + Vector2(2, -6)]), c)
					draw_line(at + Vector2(2, -6), at + Vector2(10, -6), c.lightened(0.4), 1.0)
					k += 1
			var shine := fposmod(t * 0.7, 3.0)
			if shine < 1.0:
				draw_circle(base + Vector2(-10 + shine * 24, -12), 2.0, Color(1, 1, 1, 1.0 - shine))
		Prop.QUENCH_BARREL:
			draw_rect(Rect2(base + Vector2(-14, -30), Vector2(28, 30)), Color(0.3, 0.22, 0.14))
			for y: float in [-24.0, -8.0]:
				draw_line(base + Vector2(-14, y), base + Vector2(14, y), IRON, 2)
			draw_rect(Rect2(base + Vector2(-12, -32), Vector2(24, 4)), Color(0.2, 0.3, 0.35))
			for i in 3:
				var life := fposmod(t * 0.6 + i * 0.33, 1.0)
				draw_circle(base + Vector2(-6 + i * 6 + sin(t + i) * 4.0, -36 - life * 34.0), 4.0 + life * 5.0,
						Color(0.85, 0.85, 0.85, 0.35 * (1.0 - life)))
		Prop.TONG_RACK:
			var top := base.y - minf(b * height, 80.0)
			draw_line(Vector2(base.x - 18, base.y), Vector2(base.x - 18, top + 10), Color(0.35, 0.25, 0.15), 3)
			draw_line(Vector2(base.x + 18, base.y), Vector2(base.x + 18, top + 10), Color(0.35, 0.25, 0.15), 3)
			draw_line(Vector2(base.x - 20, top + 14), Vector2(base.x + 20, top + 14), Color(0.35, 0.25, 0.15), 3)
			for i in 3:
				var x := base.x - 10 + i * 10
				var sway := sin(t * 1.5 + i) * 2.0
				draw_line(Vector2(x, top + 14), Vector2(x - 3 + sway, top + 44), IRON.lightened(0.2), 2)
				draw_line(Vector2(x, top + 14), Vector2(x + 3 + sway, top + 44), IRON.lightened(0.2), 2)
		Prop.CRUCIBLE:
			var tilt := 0.3 + 0.15 * sin(t * 0.8)
			var pot := base + Vector2(-6, -34)
			var rim := PackedVector2Array([Vector2(-10, -8), Vector2(10, -8), Vector2(8, 10), Vector2(-8, 10)])
			var shape := PackedVector2Array()
			for p in rim:
				shape.append(pot + p.rotated(tilt))
			draw_line(base + Vector2(-16, 0), pot, IRON, 2)
			draw_line(base + Vector2(4, 0), pot, IRON, 2)
			draw_colored_polygon(shape, IRON.lightened(0.15))
			var lip := pot + Vector2(10, -8).rotated(tilt)
			draw_line(lip, Vector2(lip.x + 2, base.y - 4), HOT, 3)
			draw_circle(Vector2(lip.x + 2, base.y - 3), 5, GLOW)
