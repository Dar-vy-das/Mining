class_name ArtifactIcon
extends Control
## Draws one artifact (placeholder art in code, replace with sprites later).
## Every ArtifactData.Form has its own drawing, tinted with the artifact's
## colour. Behind it: a rarity aura (`aura`: rare glows cyan, legendary has
## turning golden rays) or a small rarity-framed plate (`framed`, for shelves).
## Drawn in a 100x100 box centred on the control and scaled to fit.

const W := preload("res://scripts/ui/wasteland.gd")
const F := ArtifactData.Form
const OUTLINE := Color(0.06, 0.04, 0.03)
const GOLD := Color(0.92, 0.7, 0.25)
const BRONZE := Color(0.7, 0.45, 0.2)
const BONE := Color(0.92, 0.88, 0.76)

var data: ArtifactData:
	set(value):
		data = value
		queue_redraw()
## Glow / rays behind the artifact.
var aura := true
## Dark plate with a rarity-coloured border behind the artifact.
var framed := false

var _time := 0.0


func _init(p_data: ArtifactData = null, size_px := 64.0) -> void:
	data = p_data
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if data == null:
		return
	var s := minf(size.x, size.y) / 100.0
	if framed:
		_draw_frame()
	draw_set_transform(size / 2.0, 0.0, Vector2(s, s))
	if aura:
		_draw_aura()
	var c := data.color
	match data.form:
		F.RING: _ring(c)
		F.AMULET: _amulet(c)
		F.CHALICE: _chalice(c)
		F.EYE: _eye(c)
		F.CROWN: _crown(c)
		F.SCEPTER: _scepter(c)
		F.MASK: _mask(c)
		F.ORB: _orb(c)
		F.IDOL: _idol(c)
		F.COIN: _coin(c)
		F.KEY: _key(c)
		F.HORN: _horn(c)
		F.SKULL: _skull(c)
		F.GEAR: _gear(c)
		F.TOTEM: _totem()
		F.PRISM: _prism()
		F.HEART: _heart(c)
	draw_set_transform(Vector2.ZERO)


func _draw_frame() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(W.OIL, 0.85)
	box.border_color = data.rarity_color()
	box.set_border_width_all(maxi(2, int(size.x / 22.0)))
	box.set_corner_radius_all(int(size.x / 8.0))
	draw_style_box(box, Rect2(Vector2.ZERO, size))


func _draw_aura() -> void:
	var rc := data.rarity_color()
	match data.rarity:
		ArtifactData.Rarity.RARE:
			var pulse := 0.5 + 0.5 * sin(_time * 3.0)
			for i in 4:
				draw_circle(Vector2.ZERO, 50.0 - i * 8.0, Color(rc, 0.06 + 0.04 * pulse))
		ArtifactData.Rarity.LEGENDARY:
			for i in 12:
				var a := _time * 0.6 + TAU * i / 12.0
				draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - 0.12) * 54.0,
						Vector2.from_angle(a + 0.12) * 54.0]), Color(rc, 0.28))
			draw_circle(Vector2.ZERO, 38.0, Color(rc, 0.15 + 0.08 * sin(_time * 4.0)))


# --- helpers ---

func _poly(points: Array, color: Color, outline := true) -> void:
	var packed := PackedVector2Array(points)
	draw_colored_polygon(packed, color)
	if outline:
		packed.append(packed[0])
		draw_polyline(packed, OUTLINE, 3.0)


func _disc(at: Vector2, r: float, color: Color) -> void:
	draw_circle(at, r + 2.0, OUTLINE)
	draw_circle(at, r, color)


## A cut gem: diamond-shaped facets with a glint.
func _gem(at: Vector2, r: float, color: Color) -> void:
	var pts := [at + Vector2(0, -r), at + Vector2(r * 0.85, 0), at + Vector2(0, r), at + Vector2(-r * 0.85, 0)]
	_poly(pts, color)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.85, 0), at]), color.lightened(0.3))
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, r), at + Vector2(-r * 0.85, 0), at]), color.darkened(0.3))
	var glint := 0.5 + 0.5 * sin(_time * 3.0 + at.x)
	draw_circle(at + Vector2(-r * 0.25, -r * 0.35), r * 0.14, Color(1, 1, 1, 0.5 + 0.5 * glint))


func _shade(color: Color) -> Color:
	return color.darkened(0.35)


# --- crystal artifacts: gems set in gold ---

func _ring(c: Color) -> void:
	draw_arc(Vector2(0, 14), 27, 0, TAU, 40, OUTLINE, 14)
	draw_arc(Vector2(0, 14), 27, 0, TAU, 40, GOLD, 8)
	draw_arc(Vector2(0, 14), 27, PI * 0.15, PI * 0.85, 16, GOLD.lightened(0.3), 3)
	_poly([Vector2(-14, -12), Vector2(14, -12), Vector2(8, -2), Vector2(-8, -2)], GOLD)
	_gem(Vector2(0, -26), 17, c)


func _amulet(c: Color) -> void:
	for i in 9:  # chain links
		var a := PI * (1.08 + 0.84 * i / 8.0)
		draw_circle(Vector2(0, 4) + Vector2.from_angle(a) * 40.0, 3.5, GOLD.darkened(0.1))
	_poly([Vector2(0, -12), Vector2(22, 8), Vector2(14, 34), Vector2(0, 44), Vector2(-14, 34), Vector2(-22, 8)], GOLD)
	_poly([Vector2(0, -4), Vector2(14, 10), Vector2(9, 30), Vector2(0, 36), Vector2(-9, 30), Vector2(-14, 10)], c)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -4), Vector2(14, 10), Vector2(0, 16)]), c.lightened(0.35))
	_disc(Vector2(0, -14), 5, GOLD)


func _chalice(c: Color) -> void:
	_poly([Vector2(-30, -30), Vector2(30, -30), Vector2(22, -4), Vector2(6, 6), Vector2(5, 26), Vector2(20, 36),
			Vector2(-20, 36), Vector2(-5, 26), Vector2(-6, 6), Vector2(-22, -4)], GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(-27, -28), Vector2(27, -28), Vector2(25, -22), Vector2(-25, -22)]), c)
	for i in 3:  # bubbling brew
		var y := -32.0 - fposmod(_time * 12.0 + i * 7.0, 18.0)
		draw_circle(Vector2(-12 + i * 12, y), 3.0, Color(c, 0.8))
	_gem(Vector2(0, -12), 9, c)
	draw_line(Vector2(-18, 30), Vector2(18, 30), GOLD.darkened(0.3), 2)


func _eye(c: Color) -> void:
	for i in 8:  # rays
		var a := TAU * i / 8.0 + 0.2
		draw_line(Vector2.from_angle(a) * 34.0, Vector2.from_angle(a) * 46.0, GOLD, 4)
	var pts := []
	for i in 17:
		var t := PI * i / 16.0
		pts.append(Vector2(-38 + 76 * i / 16.0, -sin(t) * 22.0))
	for i in range(15, 0, -1):
		var t := PI * i / 16.0
		pts.append(Vector2(-38 + 76 * i / 16.0, sin(t) * 22.0))
	_poly(pts, BONE)
	var look := Vector2(sin(_time * 0.9) * 6.0, 0)
	_disc(look, 15, c)
	draw_circle(look, 6, OUTLINE)
	draw_circle(look + Vector2(-5, -5), 3, Color(1, 1, 1, 0.8))


func _crown(c: Color) -> void:
	_poly([Vector2(-38, 30), Vector2(38, 30), Vector2(40, -20), Vector2(22, 0), Vector2(12, -30), Vector2(0, -4),
			Vector2(-12, -30), Vector2(-22, 0), Vector2(-40, -20)], GOLD)
	draw_rect(Rect2(-38, 16, 76, 6), GOLD.darkened(0.3))
	for p: Vector2 in [Vector2(-40, -20), Vector2(-12, -30), Vector2(12, -30), Vector2(40, -20)]:
		_disc(p, 4, GOLD.lightened(0.2))
	_gem(Vector2(0, 8), 11, c)
	_gem(Vector2(-24, 12), 6, c)
	_gem(Vector2(24, 12), 6, c)


func _scepter(c: Color) -> void:
	draw_line(Vector2(-30, 42), Vector2(16, -14), OUTLINE, 12)
	draw_line(Vector2(-30, 42), Vector2(16, -14), GOLD, 7)
	for t: float in [0.3, 0.6]:
		var p := Vector2(-30, 42).lerp(Vector2(16, -14), t)
		draw_line(p + Vector2(-6, -5), p + Vector2(6, 5), GOLD.darkened(0.35), 5)
	_poly([Vector2(8, -6), Vector2(-4, -24), Vector2(14, -18)], GOLD)
	_poly([Vector2(24, -4), Vector2(34, -22), Vector2(28, 0)], GOLD)
	_gem(Vector2(22, -24), 16, c)


func _mask(c: Color) -> void:
	_poly([Vector2(-34, -30), Vector2(34, -30), Vector2(36, 0), Vector2(22, 30), Vector2(0, 40), Vector2(-22, 30),
			Vector2(-36, 0)], W.CHROME)
	draw_line(Vector2(0, -30), Vector2(0, 0), W.CHROME.darkened(0.25), 3)
	for side: float in [-1.0, 1.0]:
		_poly([Vector2(6 * side, -10), Vector2(26 * side, -14), Vector2(24 * side, 0), Vector2(8 * side, 0)], OUTLINE, false)
		_gem(Vector2(16 * side, -7), 6, c)
		_poly([Vector2(34 * side, -24), Vector2(46 * side, -38), Vector2(36 * side, -12)], c)
	for i in 5:  # teeth
		draw_rect(Rect2(-15 + i * 6, 18, 4, 7), OUTLINE)


func _orb(c: Color) -> void:
	_poly([Vector2(-22, 38), Vector2(22, 38), Vector2(14, 24), Vector2(-14, 24)], BRONZE)
	_disc(Vector2(0, -4), 32, c)
	var flecks: Array[Color] = [Color(0.3, 1, 0.8), Color(1, 0.4, 0.8), Color(0.5, 0.8, 1), Color(0.9, 1, 0.4)]
	for i in 10:
		var a := _time * 0.8 + i * 2.4
		var r := 8.0 + fposmod(i * 7.3, 20.0)
		draw_circle(Vector2(0, -4) + Vector2.from_angle(a) * r, 3.0 + i % 3, Color(flecks[i % 4], 0.85))
	draw_arc(Vector2(-8, -14), 14, PI * 1.05, PI * 1.5, 10, Color(1, 1, 1, 0.6), 4)


# --- ore artifacts: crude metal relics ---

func _idol(c: Color) -> void:
	var body := c.lightened(0.15)
	_poly([Vector2(-18, 40), Vector2(18, 40), Vector2(24, 4), Vector2(14, -12), Vector2(-14, -12), Vector2(-24, 4)], body)
	_poly([Vector2(-24, 4), Vector2(-38, 18), Vector2(-34, 24), Vector2(-20, 14)], body)
	_poly([Vector2(24, 4), Vector2(38, 18), Vector2(34, 24), Vector2(20, 14)], body)
	_disc(Vector2(0, -24), 18, body)
	var ember := 0.6 + 0.4 * sin(_time * 5.0)
	for side: float in [-7.0, 7.0]:
		draw_circle(Vector2(side, -26), 4.0, Color(W.FIRE, ember))
	draw_line(Vector2(-6, -14), Vector2(6, -14), W.FIRE, 2)
	draw_line(Vector2(-10, 12), Vector2(10, 22), body.lightened(0.2), 2)


func _coin(c: Color) -> void:
	_disc(Vector2.ZERO, 38, c)
	draw_arc(Vector2.ZERO, 31, 0, TAU, 40, _shade(c), 3)
	for i in 24:  # milled edge
		var a := TAU * i / 24.0
		draw_line(Vector2.from_angle(a) * 35.0, Vector2.from_angle(a) * 38.0, _shade(c), 2)
	# Stamped skull.
	draw_circle(Vector2(0, -4), 13, _shade(c))
	draw_rect(Rect2(-7, 6, 14, 8), _shade(c))
	for side: float in [-5.0, 5.0]:
		draw_circle(Vector2(side, -4), 3.5, c.lightened(0.25))
	draw_line(Vector2(-24, 22), Vector2(-14, 28), c.lightened(0.3), 3)


func _key(c: Color) -> void:
	var metal := c.lightened(0.2)
	draw_arc(Vector2(-22, -22), 15, 0, TAU, 24, OUTLINE, 14)
	draw_arc(Vector2(-22, -22), 15, 0, TAU, 24, metal, 9)
	draw_line(Vector2(-11, -11), Vector2(32, 32), OUTLINE, 12)
	draw_line(Vector2(-11, -11), Vector2(32, 32), metal, 7)
	for t: float in [0.62, 0.85]:
		var p := Vector2(-11, -11).lerp(Vector2(32, 32), t)
		_poly([p, p + Vector2(10, -10), p + Vector2(16, -4), p + Vector2(6, 6)], metal)
	draw_circle(Vector2(-22, -22), 5, BRONZE)


func _horn(c: Color) -> void:
	var left := []
	var right := []
	for i in 13:
		var t := i / 12.0
		var a := lerpf(PI * 0.95, PI * 2.15, t)
		var center := Vector2.from_angle(a) * lerpf(38.0, 22.0, t) + Vector2(6, 10)
		var normal := Vector2.from_angle(a)
		var w := lerpf(17.0, 2.0, t)
		left.append(center + normal * w)
		right.push_front(center - normal * w)
	_poly(left + right, c)
	for i in range(1, 9, 2):  # ridges
		draw_line(left[i], right[right.size() - 1 - i], _shade(c), 2)
	_disc(left[0].lerp(right[right.size() - 1], 0.5), 5, BRONZE)


func _skull(c: Color) -> void:
	_poly([Vector2(-30, -12), Vector2(-26, -32), Vector2(0, -42), Vector2(26, -32), Vector2(30, -12), Vector2(24, 8),
			Vector2(16, 12), Vector2(16, 28), Vector2(-16, 28), Vector2(-16, 12), Vector2(-24, 8)], c)
	for side: float in [-1.0, 1.0]:
		draw_circle(Vector2(12 * side, -10), 9, OUTLINE)
		draw_circle(Vector2(12 * side, -10), 3 + sin(_time * 4.0), W.BLOOD.lightened(0.3))
	_poly([Vector2(0, 0), Vector2(-4, 8), Vector2(4, 8)], OUTLINE, false)
	for i in 4:
		draw_line(Vector2(-10 + i * 7, 16), Vector2(-10 + i * 7, 28), _shade(c), 2)
	draw_line(Vector2(-14, -34), Vector2(-4, -24), c.lightened(0.4), 2)


func _gear(c: Color) -> void:
	var turn := _time * 0.7
	var pts := []
	for i in 40:
		var a := turn + TAU * i / 40.0
		var tooth := posmod(i, 5) < 2
		pts.append(Vector2.from_angle(a) * (40.0 if tooth else 30.0))
	_poly(pts, c)
	draw_circle(Vector2.ZERO, 20, _shade(c))
	_disc(Vector2.ZERO, 11, OUTLINE)
	for i in 4:
		W.rivet(self, Vector2.from_angle(turn + TAU * i / 4.0 + 0.4) * 22.0, 3.0)


# --- rare & legendary ---

## Three stacked ore faces (copper, iron, gold) with glowing eyes.
func _totem() -> void:
	var faces: Array[StringName] = [&"gold", &"iron", &"copper"]
	for i in 3:
		var y := -36.0 + i * 26.0
		var c := Items.color(faces[i])
		_poly([Vector2(-20, y), Vector2(20, y), Vector2(22, y + 24), Vector2(-22, y + 24)], c)
		var glow := 0.5 + 0.5 * sin(_time * 4.0 + i * 1.3)
		for side: float in [-8.0, 8.0]:
			draw_rect(Rect2(side - 4, y + 6, 8, 5), Color(W.NEON_CYAN, 0.4 + 0.6 * glow))
		draw_line(Vector2(-8, y + 17), Vector2(8, y + 17), _shade(c), 3)
	_poly([Vector2(-22, -36), Vector2(-44, -48), Vector2(-30, -26)], Items.color(&"gold"))
	_poly([Vector2(22, -36), Vector2(44, -48), Vector2(30, -26)], Items.color(&"gold"))
	_poly([Vector2(-26, 42), Vector2(26, 42), Vector2(22, 48), Vector2(-22, 48)], BRONZE)


## A cluster of crystals in four colours.
func _prism() -> void:
	var shards := [
		[Vector2(-20, 36), 26.0, 0.0, -0.45, &"emerald"],
		[Vector2(20, 36), 28.0, 0.0, 0.42, &"sapphire"],
		[Vector2(-2, 38), 46.0, 0.0, -0.05, &"amethyst"],
		[Vector2(8, 38), 30.0, 0.0, 0.15, &"ruby"],
	]
	_poly([Vector2(-38, 44), Vector2(38, 44), Vector2(30, 34), Vector2(-30, 34)], W.SCRAP)
	for shard: Array in shards:
		var base: Vector2 = shard[0]
		var dir := Vector2.UP.rotated(shard[3])
		var side := dir.orthogonal() * 8.0
		var length: float = shard[1] + 2.0 * sin(_time * 2.0 + base.x)
		var tip := base + dir * (length + 10.0)
		var c := Items.color(shard[4])
		_poly([base - side, base + side, base + side + dir * length, tip, base - side + dir * length], c)
		draw_line(base, tip, c.lightened(0.35), 2)


## A pulsing molten heart ringed with ores and crystals.
func _heart(c: Color) -> void:
	var beat := 1.0 + 0.07 * maxf(0.0, sin(_time * 6.0)) ** 4
	var pts := []
	for i in 32:
		var t := TAU * i / 32.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		pts.append(Vector2(x, y) * 2.2 * beat + Vector2(0, -2))
	for i in 8:  # spikes
		var a := TAU * i / 8.0 + PI / 8.0
		_poly([Vector2.from_angle(a - 0.15) * 28.0, Vector2.from_angle(a) * 46.0, Vector2.from_angle(a + 0.15) * 28.0], W.CHROME.darkened(0.2))
	_poly(pts, c)
	draw_circle(Vector2(0, -4), 14.0 * beat, W.BLAZE)
	_gem(Vector2(0, -4), 10, Items.color(&"diamond"))
	var ring: Array[StringName] = [&"gold", &"ruby", &"emerald", &"sapphire"]
	for i in ring.size():
		var a := -_time * 1.2 + TAU * i / ring.size()
		_disc(Vector2.from_angle(a) * 40.0, 5, Items.color(ring[i]))
