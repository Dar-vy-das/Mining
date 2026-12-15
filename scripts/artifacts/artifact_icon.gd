class_name ArtifactIcon
extends Control
## Draws one artifact (placeholder art in code, replace with sprites later):
## wasteland junk-relics - scrap, chrome, spikes, chains, fire and sparks,
## with gems or ore of the artifact's colour bolted on. Every
## ArtifactData.Form has its own animated drawing. Behind it: a rarity aura
## (`aura`: rare crackles, legendary has turning fire rays) and/or a
## rarity-framed plate (`framed`, for shelves).
## `buried`: still in the ground - a block of earth with the relic showing
## through, framed by a pulsing border of its rarity colour with glowing
## corner studs, a glint running over it now and then, so relic blocks stand
## out from ore and rock.
## Drawn in a 100x100 box centred on the control and scaled to fit.
## A foiled Miner's gift is drawn through the foil shader (a rainbow sheen).

const W := preload("res://scripts/ui/wasteland.gd")
const F := ArtifactData.Form
const OUTLINE := Color(0.06, 0.04, 0.03)
const GOLD := Color(0.92, 0.7, 0.25)
const BONE := Color(0.92, 0.88, 0.76)
const RUBBER := Color(0.13, 0.12, 0.12)
const LEATHER := Color(0.42, 0.25, 0.14)
const STEEL := Color(0.55, 0.57, 0.6)
const EARTH := Color(0.36, 0.24, 0.15)
const FOIL_SHADER := preload("res://shaders/foil.gdshader")

var data: ArtifactData:
	set(value):
		data = value
		_apply_foil()
		queue_redraw()
## Glow / rays behind the artifact.
var aura := true
## Dark plate with a rarity-coloured border behind the artifact.
var framed := false
## Still in the ground: only a hint of the artifact shows.
var buried := false

var _time := 0.0


func _init(p_data: ArtifactData = null, size_px := 64.0) -> void:
	data = p_data
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _apply_foil() -> void:
	if data == null or not data.is_foil():
		material = null
		return
	var foil := ShaderMaterial.new()
	foil.shader = FOIL_SHADER
	material = foil


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if data == null:
		return
	if buried:
		_draw_buried()
		return
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter(&"scale", 2.2 / maxf(1.0, minf(size.x, size.y)))
	if framed:
		_draw_frame()
	_xform()
	if aura:
		_draw_aura()
	_draw_artifact()
	draw_set_transform(Vector2.ZERO)


## Draw transform: the 100x100 box centred on the control, rotated by `turn`
## around its centre, optionally moved by `offset` (box units) and scaled by `zoom`.
func _xform(turn := 0.0, offset := Vector2.ZERO, zoom := 1.0) -> void:
	var s := minf(size.x, size.y) / 100.0
	draw_set_transform(size / 2.0 + offset * s, turn, Vector2(s, s) * zoom)


func _draw_artifact() -> void:
	var c := data.color
	match data.form:
		F.SPARK_PLUG: _spark_plug(c)
		F.HOOD_ORNAMENT: _hood_ornament(c)
		F.GAS_MASK: _gas_mask(c)
		F.GOGGLES: _goggles(c)
		F.STEERING_WHEEL: _steering_wheel(c)
		F.PISTON: _piston(c)
		F.SAW_BLADE: _saw_blade(c)
		F.HUBCAP: _hubcap(c)
		F.BURNING_SKULL: _burning_skull(c)
		F.WIRE_CROWN: _wire_crown(c)
		F.FLAIL: _flail(c)
		F.LIGHTER: _lighter(c)
		F.SPIKED_HELMET: _spiked_helmet(c)
		F.TURBO: _turbo(c)
		F.JUNK_TOTEM: _junk_totem()
		F.CRYSTAL_JAR: _crystal_jar()
		F.BLOWER: _blower()
		F.TWIN_TANKS: _twin_tanks(c)
		F.GOLDEN_NOZZLE: _golden_nozzle(c)
		F.GRAVEDIGGER_SHOVEL: _gravedigger_shovel(c)
		F.ROCK_CRUSHER: _rock_crusher(c)
		F.LUCKY_DICE: _lucky_dice(c)
		F.IDOL_SCALE: _idol_scale(c)
		F.MINERS_LAMP: _miners_lamp(c)
		F.CUTTERS_LOUPE: _cutters_loupe(c)
		F.LODE_MAP: _lode_map(c)
		F.CANARY_CAGE: _canary_cage(c)
		F.GAS_CARD: _gas_card(c)
		F.WARRANTY: _warranty(c)
		F.MINERS_BELL: _miners_bell(c)
		F.LOYALTY_CARD: _loyalty_card(c)
		F.HAGGLERS_HORN: _hagglers_horn(c)
		F.CARGO_COMPACTOR: _cargo_compactor(c)
		F.EMERGENCY_KIT: _emergency_kit(c)
		F.WELDING_TORCH: _welding_torch(c)
		F.SCRAP_SATCHEL: _scrap_satchel(c)
		F.CRASH_HELMET: _crash_helmet(c)
		F.RAFFLE_TICKET: _raffle_ticket(c)
		F.RESTOCK_TOKEN: _restock_token(c)
		F.TIP_JAR: _tip_jar(c)
		F.RIGGED_WHEEL: _rigged_wheel(c)
		F.XRAY_GOGGLES: _xray_goggles(c)
		F.MINERS_PICK: _miners_pick(c)
		F.ALL_SEEING_EYE: _all_seeing_eye(c)
		F.PHOENIX_FEATHER: _phoenix_feather(c)
		F.TWIN_GIFT: _twin_gift(c)
		F.GOLD_PAN: _gold_pan(c)
		F.COAL_STOKER: _coal_stoker(c)
		F.TWIN_NUGGET: _twin_nugget(c)
		F.GOLD_HOPPER: _gold_hopper(c)
		F.GOLD_RESERVE: _gold_reserve(c)
		F.MIDAS_TOUCH: _midas_touch(c)
		F.CARBURETOR: _carburetor(c)
		F.ENCORE_HORN: _encore_horn(c)
		F.ECHO_IDOL: _echo_idol(c)
		F.STETHOSCOPE: _stethoscope(c)
		F.LOOT_SACK: _loot_sack(c)


## A block of packed earth with the relic stuck in it at an angle, mostly
## covered: a faint shape, a few bits poking out, a rarity glint.
func _draw_buried() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, EARTH)
	var s := minf(size.x, size.y) / 100.0
	# The relic, small and tilted, deep in the dirt.
	_xform(0.5, Vector2(4, 6), 0.72)
	_draw_artifact()
	draw_set_transform(Vector2.ZERO)
	# Earth over it: a thin veil and a few clumps at the edges.
	draw_rect(rect, Color(EARTH, 0.35))
	var clumps := [Vector2(10, 12), Vector2(90, 10), Vector2(92, 88), Vector2(8, 90)]
	for i in clumps.size():
		draw_circle(clumps[i] * s, (10.0 + (i % 2) * 3.0) * s, EARTH.darkened(0.08 * (i % 2)))
	for i in 9:  # pebbles
		var p := Vector2(fposmod(i * 37.0, 92.0) + 4, fposmod(i * 53.0, 92.0) + 4) * s
		draw_rect(Rect2(p, Vector2(5, 4) * s), EARTH.lightened(0.12) if i % 2 else EARTH.darkened(0.25))
	# Every second or so a glint of the rarity colour runs over it.
	var t := fposmod(_time + float(hash(data.id) % 100) / 37.0, 1.4)
	if t < 0.5:
		var at := Vector2(30 + t * 80.0, 70 - t * 80.0) * s
		var glint := Color(data.rarity_color(), sin(t / 0.5 * PI))
		draw_line(at + Vector2(-6, 0) * s, at + Vector2(6, 0) * s, glint, 2.0 * s)
		draw_line(at + Vector2(0, -6) * s, at + Vector2(0, 6) * s, glint, 2.0 * s)
	# Pulsing frame in the rarity colour, glowing studs in the corners.
	var rc := data.rarity_color()
	var pulse := 0.5 + 0.5 * sin(_time * 3.0 + float(hash(data.id) % 7))
	draw_rect(rect.grow(-2.0 * s), Color(rc, 0.12 + 0.12 * pulse), false, 10.0 * s)
	draw_rect(rect.grow(-3.0 * s), Color(rc, 0.65 + 0.35 * pulse), false, 4.0 * s)
	for corner: Vector2 in [Vector2(9, 9), Vector2(91, 9), Vector2(9, 91), Vector2(91, 91)]:
		draw_circle(corner * s, 6.0 * s, Color(rc, 0.3 * pulse))
		draw_circle(corner * s, 3.5 * s, rc.lightened(0.3))


func _draw_frame() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(W.OIL, 0.88)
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
			var a := floorf(_time * 6.0) * 2.4  # stray crackle round the edge
			_bolt(Vector2.from_angle(a) * 46.0, Vector2.from_angle(a + 0.7) * 44.0, Color(rc, 0.8), 2.0, 4)
		ArtifactData.Rarity.LEGENDARY:
			for i in 12:
				var a := _time * 0.6 + TAU * i / 12.0
				var reach := 50.0 + 6.0 * sin(_time * 7.0 + i * 1.7)
				draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - 0.13) * reach,
						Vector2.from_angle(a + 0.13) * reach]), Color(W.FIRE if i % 2 else rc, 0.3))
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


func _ring(at: Vector2, r: float, color: Color, width: float) -> void:
	draw_arc(at, r, 0, TAU, 32, OUTLINE, width + 4.0)
	draw_arc(at, r, 0, TAU, 32, color, width)


## A cut gem with facets and a glint.
func _gem(at: Vector2, r: float, color: Color) -> void:
	_poly([at + Vector2(0, -r), at + Vector2(r * 0.85, 0), at + Vector2(0, r), at + Vector2(-r * 0.85, 0)], color)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.85, 0), at]), color.lightened(0.3))
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, r), at + Vector2(-r * 0.85, 0), at]), color.darkened(0.3))
	var glint := 0.5 + 0.5 * sin(_time * 3.0 + at.x)
	draw_circle(at + Vector2(-r * 0.25, -r * 0.35), r * 0.14, Color(1, 1, 1, 0.5 + 0.5 * glint))


## A ring of `count` spikes between radii r0 and r1, turned by `turn`.
func _spikes(at: Vector2, r0: float, r1: float, count: int, color: Color, turn := 0.0, width := 0.22) -> void:
	for i in count:
		var a := turn + TAU * i / count
		_poly([at + Vector2.from_angle(a - width) * r0, at + Vector2.from_angle(a) * r1,
				at + Vector2.from_angle(a + width) * r0], color)


## One spike from `base` pointing along `dir`.
func _spike(base: Vector2, dir: Vector2, length: float, half_width: float, color: Color) -> void:
	var side := dir.orthogonal() * half_width
	_poly([base - side, base + dir * length, base + side], color)


## A flickering flame from `base` along `dir` (W.flame points only up).
func _flame(base: Vector2, dir: Vector2, width: float, length: float, seed := 0.0) -> void:
	var flicker := 0.75 + 0.25 * sin(_time * 23.0 + seed * 7.0) * sin(_time * 9.0 + seed)
	var side := dir.orthogonal()
	for layer in 3:
		var w := width * (1.0 - layer * 0.28)
		var h := length * flicker * (1.0 - layer * 0.25)
		var sway := sin(_time * 11.0 + seed * 3.0 + layer) * width * 0.25
		var color: Color = [W.FIRE, W.BLAZE, Color(1, 0.97, 0.8)][layer]
		draw_colored_polygon(PackedVector2Array([base - side * w / 2.0, base - side * w * 0.3 + dir * h * 0.5,
				base + side * sway + dir * h, base + side * w * 0.3 + dir * h * 0.55, base + side * w / 2.0]),
				Color(color, 0.9 - layer * 0.1))


## A flickering zigzag of electricity from a to b.
func _bolt(a: Vector2, b: Vector2, color: Color, width := 2.5, kinks := 5) -> void:
	var step := floorf(_time * 14.0)
	var points := PackedVector2Array([a])
	var normal := (b - a).orthogonal().normalized()
	for i in range(1, kinks):
		var jitter := sin(step * 12.9898 + i * 78.233 + a.x) * 43758.5453
		jitter = (jitter - floorf(jitter) - 0.5) * 14.0
		points.append(a.lerp(b, i / float(kinks)) + normal * jitter)
	points.append(b)
	draw_polyline(points, Color(color, 0.35), width + 4.0)
	draw_polyline(points, color, width)


## A few rust blotches around `at`.
func _rust(at: Vector2, spread: float, count := 4) -> void:
	for i in count:
		var p := at + Vector2(sin(i * 2.7 + at.x) * spread, cos(i * 1.9 + at.y) * spread * 0.7)
		draw_circle(p, 2.5 + i % 3, Color(W.RUST, 0.65))


func _shade(color: Color) -> Color:
	return color.darkened(0.35)



# --- crystal artifacts: engine junk with gems ---

## A spark plug with a crystal insulator, crackling with electricity.
func _spark_plug(c: Color) -> void:
	_poly([Vector2(-5, -48), Vector2(5, -48), Vector2(5, -38), Vector2(-5, -38)], W.CHROME)
	_poly([Vector2(-10, -38), Vector2(10, -38), Vector2(12, 0), Vector2(-12, 0)], c)
	for i in 4:
		draw_line(Vector2(-11, -30 + i * 8), Vector2(11, -30 + i * 8), _shade(c), 2)
	draw_line(Vector2(-5, -36), Vector2(-6, -4), Color(1, 1, 1, 0.5), 3)
	_poly([Vector2(-18, 0), Vector2(18, 0), Vector2(18, 14), Vector2(-18, 14)], STEEL)
	draw_line(Vector2(-6, 0), Vector2(-6, 14), STEEL.darkened(0.3), 2)
	draw_line(Vector2(6, 0), Vector2(6, 14), STEEL.darkened(0.3), 2)
	_poly([Vector2(-10, 14), Vector2(10, 14), Vector2(10, 34), Vector2(-10, 34)], STEEL.darkened(0.15))
	for i in 5:
		draw_line(Vector2(-10, 17 + i * 4), Vector2(10, 15 + i * 4), STEEL.darkened(0.45), 2)
	draw_line(Vector2(0, 34), Vector2(0, 42), STEEL, 4)
	draw_line(Vector2(-8, 42), Vector2(8, 42), STEEL, 4)
	_bolt(Vector2(-30, -44), Vector2(-11, -14), W.NEON_CYAN)
	_bolt(Vector2(30, -34), Vector2(12, -6), W.NEON_CYAN)
	for i in 5:  # sparks at the gap
		var a := TAU * i / 5.0 + _time * 9.0
		draw_line(Vector2(0, 46), Vector2(0, 46) + Vector2.from_angle(a) * 8.0, W.BLAZE, 2)


## A chrome winged hood ornament with a big gem chest and spikes.
func _hood_ornament(c: Color) -> void:
	var flap := sin(_time * 3.0) * 4.0
	for side: float in [-1.0, 1.0]:
		_poly([Vector2(6 * side, -6), Vector2(48 * side, -26 - flap), Vector2(44 * side, -14 - flap),
				Vector2(50 * side, -8 - flap), Vector2(40 * side, -flap * 0.5), Vector2(44 * side, 6),
				Vector2(28 * side, 8), Vector2(8 * side, 10)], W.CHROME)
		for k in 3:
			draw_line(Vector2(12 * side, -2 + k * 4), Vector2((36 + k * 3) * side, -18 + k * 9 - flap), W.CHROME.darkened(0.3), 2)
	_poly([Vector2(0, -34), Vector2(12, -8), Vector2(8, 22), Vector2(-8, 22), Vector2(-12, -8)], W.CHROME.darkened(0.1))
	_spike(Vector2(0, -32), Vector2.UP, 16, 5, W.CHROME)
	_gem(Vector2(0, -2), 13, c)
	_poly([Vector2(-26, 22), Vector2(26, 22), Vector2(30, 36), Vector2(-30, 36)], STEEL.darkened(0.2))
	W.hazard_stripes(self, Rect2(-24, 26, 48, 6), 6.0, _time * 10.0)
	W.rivet(self, Vector2(-22, 33), 2.5)
	W.rivet(self, Vector2(22, 33), 2.5)


## A rubber gas mask with gem-tinted glowing lenses, a striped filter and hoses.
func _gas_mask(c: Color) -> void:
	draw_line(Vector2(-34, -14), Vector2(-48, -22), LEATHER, 6)
	draw_line(Vector2(34, -14), Vector2(48, -22), LEATHER, 6)
	_poly([Vector2(-34, -30), Vector2(0, -40), Vector2(34, -30), Vector2(38, 0), Vector2(22, 22), Vector2(0, 30),
			Vector2(-22, 22), Vector2(-38, 0)], RUBBER.lightened(0.12))
	var glow := 0.75 + 0.25 * sin(_time * 4.0)
	for side: float in [-1.0, 1.0]:
		_ring(Vector2(16 * side, -14), 12, STEEL, 4)
		draw_circle(Vector2(16 * side, -14), 11, Color(c, glow))
		draw_arc(Vector2(16 * side - 3, -17), 6, PI * 1.1, PI * 1.6, 6, Color(1, 1, 1, 0.7), 2)
	for side: float in [-1.0, 1.0]:  # hoses
		var pts := PackedVector2Array()
		for i in 8:
			var t := i / 7.0
			pts.append(Vector2(lerpf(8, 38, t) * side, 18 + t * 26 + sin(t * 9.0 + _time * 3.0) * 3.0))
		draw_polyline(pts, OUTLINE, 9)
		draw_polyline(pts, RUBBER.lightened(0.25), 5)
	_poly([Vector2(-13, 8), Vector2(13, 8), Vector2(15, 34), Vector2(-15, 34)], STEEL)
	W.hazard_stripes(self, Rect2(-13, 22, 26, 7), 5.0, 0.0)
	for i in 3:
		draw_circle(Vector2(-7 + i * 7, 15), 2, OUTLINE)


## Spiked welding goggles on a leather strap; one lens cracked.
func _goggles(c: Color) -> void:
	var strap := PackedVector2Array()
	for i in 11:
		var t := i / 10.0
		strap.append(Vector2(lerpf(-50, 50, t), 6 - sin(t * PI) * 14.0))
	draw_polyline(strap, OUTLINE, 14)
	draw_polyline(strap, LEATHER, 9)
	for side: float in [-1.0, 1.0]:
		var at := Vector2(20 * side, -6)
		_spikes(at, 18, 26, 8, STEEL, _time * 0.5 * side)
		_disc(at, 19, W.RUST.lightened(0.15))
		draw_circle(at, 14, c.darkened(0.2))
		draw_circle(at, 11, c)
		draw_arc(at + Vector2(-3, -3), 7, PI * 1.05, PI * 1.6, 8, Color(1, 1, 1, 0.7), 3)
		for k in 4:
			W.rivet(self, at + Vector2.from_angle(TAU * k / 4.0 + 0.8) * 16.5, 2.0)
	_poly([Vector2(-4, -10), Vector2(4, -10), Vector2(6, -2), Vector2(-6, -2)], W.RUST.lightened(0.15))
	draw_polyline(PackedVector2Array([Vector2(14, -14), Vector2(20, -6), Vector2(17, 0), Vector2(26, 4)]), Color(1, 1, 1, 0.8), 1.5)


## A chain steering wheel with spikes, a skull hub and a gem.
func _steering_wheel(c: Color) -> void:
	var turn := sin(_time * 1.5) * 0.35
	for i in 3:
		var a := turn + PI / 2.0 + TAU * i / 3.0
		draw_line(Vector2.ZERO, Vector2.from_angle(a) * 34.0, OUTLINE, 9)
		draw_line(Vector2.ZERO, Vector2.from_angle(a) * 34.0, STEEL, 5)
	_spikes(Vector2.ZERO, 40, 50, 10, STEEL.lightened(0.1), turn, 0.12)
	for i in 22:  # chain links
		var p := Vector2.from_angle(turn + TAU * i / 22.0) * 37.0
		draw_circle(p, 6.5, OUTLINE)
		draw_circle(p, 4.5, STEEL if i % 2 else STEEL.darkened(0.25))
		draw_circle(p, 2.0, OUTLINE)
	_disc(Vector2(0, -2), 14, BONE)
	for side: float in [-5.0, 5.0]:
		draw_circle(Vector2(side, -4), 3.5, OUTLINE)
	draw_rect(Rect2(-6, 6, 12, 5), BONE.darkened(0.2))
	_gem(Vector2(0, 18), 7, c)


## A pumping piston with a gem in its crown, welded spikes and fire.
func _piston(c: Color) -> void:
	var top := -30.0 + sin(_time * 5.0) * 4.0
	_poly([Vector2(-8, top + 30), Vector2(8, top + 30), Vector2(6, 30), Vector2(-6, 30)], STEEL.darkened(0.2))
	_ring(Vector2(0, 34), 12, STEEL, 6)
	draw_circle(Vector2(0, 34), 5, OUTLINE)
	for k in 4:
		_spike(Vector2(-18 + k * 12, top), Vector2.UP, 12, 4, W.CHROME.darkened(0.15))
	_poly([Vector2(-24, top), Vector2(24, top), Vector2(24, top + 30), Vector2(-24, top + 30)], W.CHROME)
	for k in 3:
		draw_line(Vector2(-24, top + 5 + k * 5), Vector2(24, top + 5 + k * 5), STEEL.darkened(0.35), 2)
	_gem(Vector2(0, top + 15), 9, c)
	_flame(Vector2(-26, top + 6), Vector2(-0.6, -0.8), 8, 16, 1.0)
	_flame(Vector2(26, top + 6), Vector2(0.6, -0.8), 8, 16, 2.0)


## A spinning circular saw blade with gem-tipped teeth, throwing sparks.
func _saw_blade(c: Color) -> void:
	var turn := _time * 4.0
	var pts := []
	for i in 16:
		var a := turn + TAU * i / 16.0
		pts.append(Vector2.from_angle(a) * 32.0)
		pts.append(Vector2.from_angle(a + 0.12) * 46.0)
		pts.append(Vector2.from_angle(a + 0.28) * 36.0)
	_poly(pts, STEEL)
	for i in 16:
		draw_circle(Vector2.from_angle(turn + TAU * i / 16.0 + 0.12) * 43.0, 3.0, c)
	draw_circle(Vector2.ZERO, 30, STEEL.lightened(0.15))
	for i in 3:
		var a := turn + TAU * i / 3.0
		draw_line(Vector2.from_angle(a) * 14.0, Vector2.from_angle(a + 0.4) * 24.0, OUTLINE, 4)
	_disc(Vector2.ZERO, 11, W.HAZARD)
	for i in 4:
		var a := turn + TAU * i / 4.0
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a) * 11.0, Vector2.from_angle(a + 0.78) * 11.0]), OUTLINE)
	_gem(Vector2.ZERO, 6, c)
	for i in 5:
		var t := fposmod(_time * 2.5 + i * 0.2, 1.0)
		var p := Vector2(34, 26) + Vector2(t * 16.0, t * t * 20.0 - t * 6.0) + Vector2(0, i * 2)
		draw_line(p, p + Vector2(5, 1), Color(W.BLAZE, 1.0 - t), 2)


## A spinning spiked hubcap with an opal dome.
func _hubcap(c: Color) -> void:
	var turn := _time * 1.4
	_spikes(Vector2.ZERO, 34, 50, 8, STEEL.lightened(0.1), turn, 0.18)
	_disc(Vector2.ZERO, 36, W.CHROME)
	for i in 8:
		var a := turn + TAU * i / 8.0 + PI / 8.0
		draw_line(Vector2.from_angle(a) * 18.0, Vector2.from_angle(a) * 33.0, W.CHROME.darkened(0.3), 3)
	_disc(Vector2.ZERO, 17, c)
	var flecks: Array[Color] = [Color(0.3, 1, 0.8), Color(1, 0.4, 0.8), Color(0.5, 0.8, 1), Color(0.9, 1, 0.4)]
	for i in 8:
		draw_circle(Vector2.from_angle(-turn * 1.7 + i * 2.4) * (4.0 + i % 3 * 4.0), 2.5, Color(flecks[i % 4], 0.9))
	draw_arc(Vector2(-4, -5), 9, PI * 1.05, PI * 1.5, 8, Color(1, 1, 1, 0.6), 3)


# --- ore artifacts: crude war relics ---

## A cracked skull with fire roaring out of its head and ember eyes.
func _burning_skull(c: Color) -> void:
	var skull := c.lightened(0.18)
	for i in 3:
		_flame(Vector2(-14 + i * 14, -24), Vector2.UP, 22, 34 + 8 * sin(_time * 5.0 + i), i * 1.3)
	_poly([Vector2(-28, -10), Vector2(-24, -30), Vector2(0, -38), Vector2(24, -30), Vector2(28, -10), Vector2(22, 8),
			Vector2(16, 12), Vector2(16, 30), Vector2(-16, 30), Vector2(-16, 12), Vector2(-22, 8)], skull)
	var ember := 0.6 + 0.4 * sin(_time * 6.0)
	for side: float in [-1.0, 1.0]:
		draw_circle(Vector2(11 * side, -10), 8, OUTLINE)
		draw_circle(Vector2(11 * side, -10), 4, Color(W.FIRE, ember))
		draw_circle(Vector2(11 * side, -10), 2, W.BLAZE)
	_poly([Vector2(0, 0), Vector2(-4, 8), Vector2(4, 8)], OUTLINE, false)
	for i in 4:
		draw_line(Vector2(-10 + i * 7, 16), Vector2(-10 + i * 7, 30), OUTLINE, 2)
	draw_polyline(PackedVector2Array([Vector2(-6, -36), Vector2(-2, -26), Vector2(-9, -20), Vector2(-5, -14)]), Color(W.FIRE, 0.9), 2)


## A crown of twisted wire, bent nails and bottle caps.
func _wire_crown(c: Color) -> void:
	for k in 5:  # nails
		var x := -28.0 + k * 14.0
		var tip := Vector2(x + sin(k * 3.1) * 6.0, -40 - (k % 2) * 8)
		draw_line(Vector2(x, -8), tip, OUTLINE, 6)
		draw_line(Vector2(x, -8), tip, STEEL, 3)
		draw_line(tip + Vector2(-4, 1), tip + Vector2(4, -1), STEEL, 3)
	for k in 3:  # twisted wire
		var pts := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			pts.append(Vector2(lerpf(-40, 40, t), 4 + k * 7 + sin(t * TAU * 3.0 + k * 2.0 + _time * 2.0) * 4.0))
		draw_polyline(pts, OUTLINE, 7)
		draw_polyline(pts, c if k != 1 else c.lightened(0.25), 4)
	var caps: Array[Color] = [W.BLOOD, W.HAZARD, W.CHROME, W.NEON_CYAN]
	for i in 4:
		var at := Vector2(-27 + i * 18, 10 + (i % 2) * 4)
		_spikes(at, 6, 8.5, 10, caps[i].darkened(0.2), 0.0, 0.2)
		_disc(at, 6, caps[i])
		draw_circle(at, 2.5, caps[i].darkened(0.3))
	_rust(Vector2(0, 14), 26)


## A spiked ball on a chain, swinging from a taped handle.
func _flail(c: Color) -> void:
	var swing := sin(_time * 2.2) * 0.25
	var grip := Vector2(-30, 38)
	var pivot := Vector2(-18, 16)
	draw_line(grip, pivot, OUTLINE, 14)
	draw_line(grip, pivot, LEATHER, 9)
	for i in 3:
		var p := grip.lerp(pivot, (i + 0.5) / 3.0)
		draw_line(p + Vector2(-5, -2), p + Vector2(5, 2), LEATHER.darkened(0.4), 2)
	var ball := pivot + Vector2.from_angle(-0.9 + swing) * 44.0
	for i in 6:
		var p := pivot.lerp(ball, (i + 0.5) / 6.0)
		draw_circle(p, 4.5, OUTLINE)
		draw_circle(p, 3.0, STEEL)
	_spikes(ball, 14, 26, 9, STEEL.lightened(0.15), _time * 0.8, 0.25)
	_disc(ball, 15, c.lightened(0.15))
	_rust(ball, 7, 3)
	draw_arc(ball + Vector2(-4, -4), 6, PI * 1.05, PI * 1.6, 6, Color(1, 1, 1, 0.5), 2)


## A battered lighter, lid flipped open, with a big flame.
func _lighter(c: Color) -> void:
	_flame(Vector2(4, -24), Vector2.UP, 20, 34 + 6 * sin(_time * 6.0), 0.5)
	_poly([Vector2(-6, -24), Vector2(14, -24), Vector2(14, -10), Vector2(-6, -10)], c.darkened(0.1))
	for i in 3:
		draw_circle(Vector2(i * 6, -17), 1.8, OUTLINE)
	_poly([Vector2(-22, -26), Vector2(-8, -26), Vector2(-8, -8), Vector2(-22, -8)], c)
	_poly([Vector2(-22, -8), Vector2(22, -8), Vector2(22, 40), Vector2(-22, 40)], c)
	draw_line(Vector2(-22, 2), Vector2(22, 2), _shade(c), 2)
	draw_circle(Vector2(0, 18), 8, _shade(c))
	draw_rect(Rect2(-4, 24, 8, 5), _shade(c))
	for side: float in [-3.0, 3.0]:
		draw_circle(Vector2(side, 18), 2, c.lightened(0.2))
	draw_line(Vector2(-18, 30), Vector2(-12, 36), c.lightened(0.35), 2)
	draw_line(Vector2(12, 6), Vector2(18, 10), _shade(c), 2)


## A war helmet with a mohawk of spikes, a visor slit and rivets.
func _spiked_helmet(c: Color) -> void:
	for i in 7:
		var a := PI * (1.12 + 0.76 * i / 6.0)
		var length := 16.0 + (6.0 if i == 3 else 0.0) + sin(_time * 6.0 + i) * 1.5
		_spike(Vector2(0, 8) + Vector2.from_angle(a) * 34.0, Vector2.from_angle(a), length, 5, STEEL.lightened(0.1))
	var dome := []
	for i in 17:
		dome.append(Vector2(0, 8) + Vector2.from_angle(PI + PI * i / 16.0) * 36.0)
	dome.append(Vector2(36, 30))
	dome.append(Vector2(-36, 30))
	_poly(dome, c)
	draw_arc(Vector2(-6, 2), 26, PI * 1.15, PI * 1.45, 8, c.lightened(0.35), 4)
	_poly([Vector2(-26, 12), Vector2(26, 12), Vector2(22, 20), Vector2(-22, 20)], OUTLINE, false)
	draw_rect(Rect2(-20, 15, 40 * (0.5 + 0.5 * sin(_time * 2.0)), 2), Color(W.FIRE, 0.8))
	draw_line(Vector2(-38, 30), Vector2(38, 30), _shade(c), 5)
	for i in 5:
		W.rivet(self, Vector2(-28 + i * 14, 26), 2.4)
	draw_polyline(PackedVector2Array([Vector2(14, -18), Vector2(18, -8), Vector2(14, 0)]), _shade(c), 2)


## A turbocharger: snail housing, outlet pipe, spinning compressor wheel.
func _turbo(c: Color) -> void:
	var hub := Vector2(-4, 6)
	_poly([Vector2(10, -38), Vector2(46, -38), Vector2(46, -20), Vector2(10, -20)], c.darkened(0.15))
	var shell := []
	for i in 25:
		shell.append(hub + Vector2.from_angle(PI * 1.5 + TAU * i / 24.0) * lerpf(30.0, 40.0, i / 24.0))
	shell.append(Vector2(14, -38))
	_poly(shell, c)
	_ring(hub, 22, c.darkened(0.25), 4)
	draw_circle(hub, 20, OUTLINE)
	var turn := _time * 12.0
	for i in 8:
		var a := turn + TAU * i / 8.0
		_poly([hub, hub + Vector2.from_angle(a) * 18.0, hub + Vector2.from_angle(a + 0.45) * 14.0], STEEL.lightened(0.2), false)
	_disc(hub, 5, W.CHROME)
	for i in 4:
		W.rivet(self, hub + Vector2.from_angle(PI * 0.3 + i * 0.5) * 34.0, 2.4)
	for i in 3:  # heat shimmer
		var y := -fposmod(_time * 30.0 + i * 10.0, 30.0)
		draw_line(Vector2(-30 + i * 10, y - 26), Vector2(-26 + i * 10, y - 32), Color(W.FIRE, 0.5), 2)


# --- rare & legendary ---

## A junk totem: tyre base, striped oil barrel, horned skull with crackling
## eyes, exhausts belching fire.
func _junk_totem() -> void:
	for side: float in [-1.0, 1.0]:
		draw_line(Vector2(14 * side, 10), Vector2(30 * side, -28), OUTLINE, 10)
		draw_line(Vector2(14 * side, 10), Vector2(30 * side, -28), W.CHROME.darkened(0.2), 6)
		_flame(Vector2(31 * side, -31), Vector2(0.4 * side, -1).normalized(), 12, 20 + 6 * sin(_time * 8.0 + side), side + 2.0)
	_ring(Vector2(0, 36), 15, RUBBER.lightened(0.15), 9)
	for i in 8:
		var a := TAU * i / 8.0
		draw_line(Vector2(0, 36) + Vector2.from_angle(a) * 12.0, Vector2(0, 36) + Vector2.from_angle(a) * 19.0, OUTLINE, 2)
	_poly([Vector2(-16, -6), Vector2(16, -6), Vector2(16, 24), Vector2(-16, 24)], Items.color(&"copper").darkened(0.2))
	W.hazard_stripes(self, Rect2(-16, 6, 32, 7), 6.0, _time * 12.0)
	draw_line(Vector2(-16, 0), Vector2(16, 0), OUTLINE, 2)
	draw_line(Vector2(-16, 19), Vector2(16, 19), OUTLINE, 2)
	_rust(Vector2(0, 2), 10, 3)
	_spike(Vector2(-12, -26), Vector2(-0.6, -0.8), 18, 5, BONE.darkened(0.1))
	_spike(Vector2(12, -26), Vector2(0.6, -0.8), 18, 5, BONE.darkened(0.1))
	_disc(Vector2(0, -22), 15, Items.color(&"iron").lightened(0.25))
	var glow := 0.5 + 0.5 * sin(_time * 5.0)
	for side: float in [-6.0, 6.0]:
		draw_circle(Vector2(side, -23), 4, OUTLINE)
		draw_circle(Vector2(side, -23), 2.5, Color(W.NEON_CYAN, 0.5 + 0.5 * glow))
	for i in 3:
		draw_line(Vector2(-5 + i * 5, -12), Vector2(-5 + i * 5, -8), OUTLINE, 2)
	_bolt(Vector2(-6, -23), Vector2(6, -23), W.NEON_CYAN, 1.5, 3)


## A dented fuel can split open by glowing crystals.
## A dusty pickling jar crammed with glowing crystal shards, a rusty lid
## wired shut, a glowing drip from the cracked bottom.
func _crystal_jar() -> void:
	_poly([Vector2(-30, -28), Vector2(30, -28), Vector2(34, -18), Vector2(34, 36), Vector2(28, 42), Vector2(-28, 42),
			Vector2(-34, 36), Vector2(-34, -18)], Color(0.25, 0.3, 0.35))
	var shards := [
		[Vector2(14, 34), 30.0, -0.5, &"emerald"],
		[Vector2(4, 36), 30.0, -0.1, &"sapphire"],
		[Vector2(-10, 36), 26.0, 0.3, &"amethyst"],
		[Vector2(-22, 36), 22.0, 0.4, &"ruby"],
		[Vector2(22, 34), 22.0, -0.3, &"diamond"],
	]
	for shard: Array in shards:
		var base: Vector2 = shard[0]
		var dir := Vector2.UP.rotated(shard[2])
		var side := dir.orthogonal() * 6.0
		var length: float = shard[1] + 2.0 * sin(_time * 2.0 + base.x)
		var color := Items.color(shard[3])
		draw_circle(base + dir * length * 0.6, length * 0.6, Color(color, 0.12 + 0.06 * sin(_time * 3.0 + base.y)))
		_poly([base - side, base + side, base + side + dir * length, base + dir * (length + 9.0), base - side + dir * length], color)
		draw_line(base, base + dir * (length + 9.0), color.lightened(0.4), 2)
	# Glass over them: a tint and a glare.
	draw_colored_polygon(PackedVector2Array([Vector2(-34, -18), Vector2(34, -18), Vector2(34, 36), Vector2(-34, 36)]), Color(0.7, 0.9, 1.0, 0.12))
	draw_line(Vector2(-26, -12), Vector2(-26, 28), Color(1, 1, 1, 0.45), 4)
	# Lid wired shut.
	_poly([Vector2(-32, -40), Vector2(32, -40), Vector2(32, -28), Vector2(-32, -28)], W.RUST)
	_rust(Vector2(0, -34), 18, 3)
	draw_line(Vector2(-36, -32), Vector2(36, -26), STEEL, 2)
	var t := fposmod(_time * 0.8, 1.0)  # glowing drip
	draw_circle(Vector2(20, 44 + t * 8.0), 3.0 * (1.0 - t), Color(W.NEON_CYAN, 1.0 - t))


## A shaking engine with a supercharger blower, a gold skull scoop, a
## glowing core and exhausts shooting fire both ways.
func _blower() -> void:
	var shake := Vector2(sin(_time * 40.0), cos(_time * 37.0)) * 0.8
	for side: float in [-1.0, 1.0]:
		for k in 2:
			var start := Vector2(26 * side, 10 + k * 10) + shake
			var end := Vector2(42 * side, 4 + k * 10) + shake
			draw_line(start, end, OUTLINE, 8)
			draw_line(start, end, W.CHROME.darkened(0.25), 5)
			_flame(end, Vector2(side, -0.25).normalized(), 9, 16 + 6 * sin(_time * 11.0 + k + side), k + side * 3.0)
	var block := [Vector2(-26, 2), Vector2(26, 2), Vector2(30, 40), Vector2(-30, 40)]
	_poly(block.map(func(p: Vector2) -> Vector2: return p + shake), STEEL.darkened(0.25))
	for i in 4:
		draw_line(Vector2(-22 + i * 14, 8) + shake, Vector2(-22 + i * 14, 26) + shake, STEEL.darkened(0.5), 2)
	W.hazard_stripes(self, Rect2(Vector2(-26, 30) + shake, Vector2(52, 6)), 6.0, _time * 20.0)
	var blower := [Vector2(-20, -24), Vector2(20, -24), Vector2(22, 2), Vector2(-22, 2)]
	_poly(blower.map(func(p: Vector2) -> Vector2: return p + shake), W.CHROME)
	for i in 4:
		draw_line(Vector2(-18, -18 + i * 5) + shake, Vector2(18, -18 + i * 5) + shake, W.CHROME.darkened(0.3), 2)
	_ring(Vector2(-27, -6) + shake, 7, RUBBER.lightened(0.2), 3)
	draw_line(Vector2(-27, -6) + shake, Vector2(-27, -6) + shake + Vector2.from_angle(_time * 15.0) * 7.0, STEEL, 2)
	var scoop := [Vector2(-14, -24), Vector2(14, -24), Vector2(10, -42), Vector2(-10, -42)]
	_poly(scoop.map(func(p: Vector2) -> Vector2: return p + shake), STEEL.darkened(0.1))
	_disc(Vector2(0, -32) + shake, 9, GOLD)
	for side: float in [-3.5, 3.5]:
		draw_circle(Vector2(side, -33) + shake, 2.4, W.FIRE)
	_spike(Vector2(-10, -42) + shake, Vector2(-0.4, -1).normalized(), 12, 4, GOLD)
	_spike(Vector2(10, -42) + shake, Vector2(0.4, -1).normalized(), 12, 4, GOLD)
	var beat := 0.7 + 0.3 * maxf(0.0, sin(_time * 6.0))
	draw_circle(Vector2(0, 16) + shake, 9, Color(W.BLAZE, beat))
	_gem(Vector2(0, 16) + shake, 6, Items.color(&"diamond"))


# --- fuel relics ---

## Two fuel barrels chained together with a hand pump on top, sloshing,
## fuel spurting out of the pump.
func _twin_tanks(c: Color) -> void:
	var slosh := sin(_time * 4.0) * 3.0
	for side: float in [-1.0, 1.0]:
		var x := 17.0 * side
		_poly([Vector2(x - 15, -22), Vector2(x + 15, -22), Vector2(x + 16, 40), Vector2(x - 16, 40)], c)
		draw_line(Vector2(x - 15, -6), Vector2(x + 15, -6), _shade(c), 3)
		draw_line(Vector2(x - 16, 22), Vector2(x + 16, 22), _shade(c), 3)
		# Fuel gauge window.
		draw_rect(Rect2(x - 4, 0, 8, 18), OUTLINE)
		draw_rect(Rect2(x - 3, 9 + slosh * side, 6, 9 - slosh * side), W.BLAZE)
		_rust(Vector2(x, 30), 8, 2)
		W.rivet(self, Vector2(x - 11, -17), 2.0)
		W.rivet(self, Vector2(x + 11, -17), 2.0)
	for k in 2:  # chains round both
		var y := -12.0 + k * 40.0
		for i in 9:
			draw_circle(Vector2(-32 + i * 8, y), 3.5, OUTLINE)
			draw_circle(Vector2(-32 + i * 8, y), 2.2, STEEL)
	# Pump: pipe, handle pumping up and down, spout.
	var pump := sin(_time * 6.0) * 5.0
	_poly([Vector2(-5, -38), Vector2(5, -38), Vector2(5, -22), Vector2(-5, -22)], W.CHROME.darkened(0.15))
	draw_line(Vector2(0, -38), Vector2(-20, -44 + pump), OUTLINE, 6)
	draw_line(Vector2(0, -38), Vector2(-20, -44 + pump), W.CHROME, 3)
	draw_line(Vector2(5, -34), Vector2(22, -34), OUTLINE, 7)
	draw_line(Vector2(5, -34), Vector2(22, -34), W.CHROME.darkened(0.15), 4)
	for i in 4:  # spurting fuel
		var t := fposmod(_time * 2.0 + i * 0.25, 1.0)
		draw_circle(Vector2(24 + t * 18.0, -34 + t * t * 30.0), 3.0 * (1.0 - t * 0.5), Color(W.BLAZE, 1.0 - t))


## A gold-plated pump nozzle on a hose, dripping gold coins.
func _golden_nozzle(c: Color) -> void:
	var hose := PackedVector2Array()
	for i in 10:
		var t := i / 9.0
		hose.append(Vector2(lerpf(-46, -16, t), lerpf(40, -4, t) + sin(t * 6.0 + _time * 2.0) * 4.0))
	draw_polyline(hose, OUTLINE, 12)
	draw_polyline(hose, RUBBER.lightened(0.2), 7)
	# Body, trigger guard and the spout.
	_poly([Vector2(-20, -14), Vector2(10, -24), Vector2(18, -6), Vector2(-12, 6)], c)
	draw_arc(Vector2(-2, 6), 11, 0.1, PI - 0.3, 10, OUTLINE, 6)
	draw_arc(Vector2(-2, 6), 11, 0.1, PI - 0.3, 10, c.darkened(0.2), 3)
	draw_line(Vector2(-4, -2), Vector2(-2, 10), STEEL, 3)  # trigger
	draw_line(Vector2(12, -18), Vector2(40, -26), OUTLINE, 9)
	draw_line(Vector2(12, -18), Vector2(40, -26), c.lightened(0.15), 5)
	draw_line(Vector2(40, -26), Vector2(44, -20), OUTLINE, 6)
	draw_arc(Vector2(-6, -12), 8, PI * 1.1, PI * 1.6, 6, c.lightened(0.45), 3)
	W.rivet(self, Vector2(-12, -6), 2.2)
	# Coins dropping out of the spout and spinning.
	for i in 3:
		var t := fposmod(_time * 1.2 + i / 3.0, 1.0)
		var p := Vector2(45, -16 + t * 62.0)
		var spin := absf(cos(_time * 8.0 + i * 2.0))
		_coin(p, 6.0 * maxf(spin, 0.15), 6.0, Color(GOLD, 1.0 - t * 0.6))
	# Pile of coins at the bottom.
	for i in 5:
		_coin(Vector2(26 + (i % 3) * 9, 40 - (i / 3) * 5), 6.0, 6.0, GOLD)


func _coin(at: Vector2, half_width: float, half_height: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(at + Vector2(cos(a) * half_width, sin(a) * half_height))
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, OUTLINE, 2.0)
	if half_width > 2.5:
		draw_line(at + Vector2(0, -half_height * 0.5), at + Vector2(0, half_height * 0.5), Color(color.darkened(0.3), color.a), 1.5)


# --- digging relics ---

## A rusty spiked shovel with a skull lashed to the shaft, flicking dirt
## that turns to coins.
func _gravedigger_shovel(c: Color) -> void:
	var dig := sin(_time * 3.0) * 0.12
	var top := Vector2(-28, -42)
	var neck := top + Vector2(0.55, 0.85).rotated(dig) * 56.0
	draw_line(top, neck, OUTLINE, 10)
	draw_line(top, neck, LEATHER, 6)
	draw_line(top + Vector2(-9, -2), top + Vector2(9, 2), OUTLINE, 9)  # T-grip
	draw_line(top + Vector2(-9, -2), top + Vector2(9, 2), STEEL, 5)
	var dir := (neck - top).normalized()
	var side := dir.orthogonal()
	var blade := [neck - side * 14.0, neck + side * 14.0, neck + side * 12.0 + dir * 22.0,
			neck + dir * 32.0, neck - side * 12.0 + dir * 22.0]
	_poly(blade, STEEL.darkened(0.15))
	_rust(neck + dir * 12.0, 7, 3)
	for k in 3:  # serrated teeth
		var base: Vector2 = (neck + side * (-8.0 + k * 8.0)) + dir * 22.0
		_spike(base, dir, 10, 3, STEEL)
	# Skull lashed to the shaft.
	var mid := top.lerp(neck, 0.45)
	_disc(mid, 9, BONE)
	for k in 2:
		draw_circle(mid + Vector2(-3 + k * 6, -1), 2.2, OUTLINE)
	draw_line(mid + Vector2(-10, 6), mid + Vector2(10, -6), LEATHER.darkened(0.3), 3)
	# Dirt clods flying off and turning into coins.
	for i in 4:
		var t := fposmod(_time * 1.5 + i * 0.25, 1.0)
		var p := neck + dir * 30.0 + Vector2(t * 30.0, -t * 26.0 + t * t * 34.0)
		if t < 0.5:
			draw_circle(p, 4.0, c)
		else:
			_coin(p, 4.5 * absf(cos(_time * 9.0 + i)) + 1.0, 4.5, GOLD)


## Steel crusher jaws biting a rock to bits, chips and coins spitting out.
## A cracked rear-view mirror with a pair of spiked dice swinging under it
## on a chain, flashing gold.
func _lucky_dice(c: Color) -> void:
	# Mirror: rusty arm and a cracked glass.
	draw_line(Vector2(-46, -40), Vector2(-20, -34), OUTLINE, 7)
	draw_line(Vector2(-46, -40), Vector2(-20, -34), STEEL.darkened(0.2), 4)
	_poly([Vector2(-20, -46), Vector2(36, -46), Vector2(40, -26), Vector2(-16, -26)], STEEL.darkened(0.35))
	_poly([Vector2(-15, -42), Vector2(32, -42), Vector2(35, -30), Vector2(-12, -30)], Color(0.45, 0.6, 0.7))
	_bolt(Vector2(4, -42), Vector2(14, -30), Color(0.9, 0.95, 1.0, 0.8), 1.5, 3)
	W.rivet(self, Vector2(-20, -34), 2.6)
	# Two dice on chains, swinging out of step.
	for i in 2:
		var swing := sin(_time * 2.6 + i * 1.3) * 0.35
		var top := Vector2(-2 + i * 22, -26)
		var hang := top + Vector2.from_angle(PI / 2.0 + swing) * (28.0 + i * 10.0)
		for k in 4:
			draw_circle(top.lerp(hang, k / 4.0), 1.6, W.CHROME.darkened(0.2))
		var turn := swing * 1.4 + i * 0.4
		var corners: Array = []
		for k in 4:
			corners.append(hang + Vector2.from_angle(turn + PI / 4.0 + k * PI / 2.0) * 17.0)
		_poly(corners, c if i == 0 else W.BLOOD)
		# Corner spikes.
		for k in 4:
			var out := Vector2.from_angle(turn + PI / 4.0 + k * PI / 2.0)
			_spike(hang + out * 15.0, out, 7, 3, W.CHROME)
		# Pips: a five and a three.
		var pip := (OUTLINE if i == 0 else c)
		var pips: Array = [Vector2(-6, -6), Vector2(6, -6), Vector2(0, 0), Vector2(-6, 6), Vector2(6, 6)] if i == 0 else [Vector2(-6, -6), Vector2(0, 0), Vector2(6, 6)]
		for p: Vector2 in pips:
			draw_circle(hang + p.rotated(turn), 2.4, pip)
	# A gold flash now and then: the jackpot.
	var flash := maxf(0.0, sin(_time * 1.7)) ** 8
	if flash > 0.05:
		_spikes(Vector2(30, 20), 6.0, 20.0 * flash + 6.0, 8, Color(GOLD, flash), _time)
		_coin(Vector2(30, 20), 7.0 * absf(cos(_time * 6.0)) + 1.0, 7.0, GOLD)


## A brass balance scale on a spiked post: a gem on one pan, a small skull
## on the other, rocking; now and then a second gem pops up beside the first.
func _idol_scale(c: Color) -> void:
	var tilt := sin(_time * 1.8) * 0.22
	# Post on a rusty base, spike on top.
	_poly([Vector2(-26, 50), Vector2(26, 50), Vector2(18, 40), Vector2(-18, 40)], STEEL.darkened(0.3))
	_rust(Vector2(0, 45), 16.0)
	draw_line(Vector2(0, 40), Vector2(0, -34), OUTLINE, 9)
	draw_line(Vector2(0, 40), Vector2(0, -34), c, 5)
	_spike(Vector2(0, -36), Vector2.UP, 14, 5, W.CHROME)
	# Beam.
	var arm := Vector2.from_angle(tilt) * 44.0
	var pivot := Vector2(0, -30)
	draw_line(pivot - arm, pivot + arm, OUTLINE, 8)
	draw_line(pivot - arm, pivot + arm, c.lightened(0.15), 4)
	W.rivet(self, pivot, 3.5)
	# Pans on chains.
	for side: float in [-1.0, 1.0]:
		var hook := pivot + arm * side
		var pan := hook + Vector2(0, 34)
		draw_line(hook, pan + Vector2(-14, 0), c.darkened(0.3), 1.5)
		draw_line(hook, pan + Vector2(14, 0), c.darkened(0.3), 1.5)
		_poly([pan + Vector2(-18, 0), pan + Vector2(18, 0), pan + Vector2(12, 7), pan + Vector2(-12, 7)], c)
		if side < 0.0:
			_gem(pan + Vector2(-4, -8), 8.0, Color(0.3, 0.9, 0.5))
			var pop := fposmod(_time * 0.6, 1.0)
			if pop > 0.05 and pop < 0.5:  # (a zero-size gem can't be drawn)
				_gem(pan + Vector2(8, -8 - pop * 6.0), 6.0 * minf(1.0, pop * 6.0), Color(0.3, 0.9, 0.5))
		else:
			_disc(pan + Vector2(0, -7), 8.0, BONE)
			draw_circle(pan + Vector2(-3, -8), 2.0, OUTLINE)
			draw_circle(pan + Vector2(3, -8), 2.0, OUTLINE)


func _rock_crusher(c: Color) -> void:
	var bite := (0.5 + 0.5 * sin(_time * 5.0)) * 8.0
	# The rock being crushed.
	_poly([Vector2(-16, -10), Vector2(6, -16), Vector2(18, -4), Vector2(14, 12), Vector2(-6, 16), Vector2(-18, 6)], c)
	draw_line(Vector2(-6, -8), Vector2(2, 4), c.darkened(0.4), 2)
	draw_line(Vector2(2, 4), Vector2(-4, 12), c.darkened(0.4), 2)
	# Upper and lower jaw with teeth.
	for side: float in [-1.0, 1.0]:
		var y := (22.0 + bite) * side
		var jaw := [Vector2(-40, y), Vector2(40, y), Vector2(44, y + 16 * side), Vector2(-44, y + 16 * side)]
		_poly(jaw, STEEL.darkened(0.2))
		W.hazard_stripes(self, Rect2(-36, minf(y + 5 * side, y + 11 * side), 72, 6), 6.0, _time * 10.0 * side)
		for k in 6:
			_spike(Vector2(-35 + k * 14, y), Vector2(0, -side), 10, 5, W.CHROME)
		W.rivet(self, Vector2(-38, y + 8 * side), 2.4)
		W.rivet(self, Vector2(38, y + 8 * side), 2.4)
	# Hydraulic rams on the sides.
	for x: float in [-48.0, 48.0]:
		draw_line(Vector2(x, -30 - bite), Vector2(x, 30 + bite), OUTLINE, 7)
		draw_line(Vector2(x, -30 - bite), Vector2(x, 30 + bite), W.CHROME.darkened(0.1), 4)
	# Chips and coins spitting out sideways.
	for i in 4:
		var t := fposmod(_time * 1.8 + i * 0.25, 1.0)
		var dir := 1.0 if i % 2 else -1.0
		var p := Vector2(dir * (18.0 + t * 24.0), -4 - t * 18.0 + t * t * 30.0)
		if i < 2:
			draw_rect(Rect2(p, Vector2(4, 4)), c.lightened(0.2))
		else:
			_coin(p, 4.0 * absf(cos(_time * 9.0 + i)) + 1.0, 4.0, GOLD)


# --- Miner's gifts ---

## A chunk of ore or a gem (item drawing): gems are cut, ores lumpy.
func _nugget(at: Vector2, r: float, c: Color, gem: bool) -> void:
	if gem:
		_gem(at, r, c)
		return
	_poly([at + Vector2(-r, -r * 0.3), at + Vector2(-r * 0.3, -r), at + Vector2(r * 0.7, -r * 0.7),
			at + Vector2(r, r * 0.2), at + Vector2(r * 0.3, r), at + Vector2(-r * 0.8, r * 0.6)], c)
	draw_circle(at + Vector2(-r * 0.3, -r * 0.35), r * 0.22, c.lightened(0.4))


## A dented brass bulb horn with a red rubber squeeze ball, honking (the
## ball squashes, sound waves and a "$" puff out of the bell), a price tag
## hanging off it with the price slashed.
func _hagglers_horn(c: Color) -> void:
	var squeeze := maxf(0.0, sin(_time * 3.0))
	# Bell and tube.
	_poly([Vector2(-14, -6), Vector2(14, -16), Vector2(40, -34), Vector2(40, 26), Vector2(14, 8), Vector2(-14, 4)], c)
	draw_line(Vector2(40, -34), Vector2(40, 26), OUTLINE, 5)
	draw_line(Vector2(18, -14), Vector2(36, -26), Color(1, 1, 1, 0.45), 3)
	_rust(Vector2(24, 10), 5, 2)
	# Squeeze ball.
	draw_circle(Vector2(-28, -1), 16 - squeeze * 4, OUTLINE)
	draw_circle(Vector2(-28, -1), 14 - squeeze * 4, W.BLOOD)
	draw_circle(Vector2(-32, -6), 4, Color(1, 1, 1, 0.35))
	# Honk.
	if squeeze > 0.3:
		for k in 2:
			draw_arc(Vector2(44, -4), 10.0 + k * 8.0, -0.7, 0.7, 6, BONE, 2.5)
		draw_string(W.title_font(), Vector2(46, -24), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.5, 1, 0.55))
	# Price tag with the price slashed.
	draw_line(Vector2(-6, 6), Vector2(-14, 30), BONE, 1.5)
	_poly([Vector2(-26, 28), Vector2(-2, 28), Vector2(-2, 46), Vector2(-26, 46)], BONE)
	draw_string(W.body_font(), Vector2(-24, 42), "$$", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, OUTLINE)
	draw_line(Vector2(-26, 44), Vector2(-2, 30), W.BLOOD, 3)


## A scrap crusher press squashing a cube of crystals: a steel frame, a
## piston plate thumping down on a glittering block of packed gems.
func _cargo_compactor(c: Color) -> void:
	var thump := absf(sin(_time * 2.5))
	# Frame.
	_poly([Vector2(-40, -48), Vector2(40, -48), Vector2(40, -38), Vector2(-40, -38)], STEEL.darkened(0.2))
	for x: float in [-38.0, 30.0]:
		_poly([Vector2(x, -38), Vector2(x + 8, -38), Vector2(x + 8, 44), Vector2(x, 44)], STEEL.darkened(0.3))
	_poly([Vector2(-44, 40), Vector2(44, 40), Vector2(44, 48), Vector2(-44, 48)], STEEL.darkened(0.45))
	# Piston.
	var plate_y := -26.0 + thump * 14.0
	draw_line(Vector2(0, -38), Vector2(0, plate_y), OUTLINE, 9)
	draw_line(Vector2(0, -38), Vector2(0, plate_y), W.CHROME, 5)
	_poly([Vector2(-26, plate_y), Vector2(26, plate_y), Vector2(26, plate_y + 8), Vector2(-26, plate_y + 8)], W.HAZARD)
	W.hazard_stripes(self, Rect2(-24, plate_y + 1, 48, 6), 6.0)
	# Packed crystal cube.
	var top := plate_y + 8.0
	_poly([Vector2(-22, top), Vector2(22, top), Vector2(22, 40), Vector2(-22, 40)], c.darkened(0.3))
	for i in 6:
		var gem := Vector2(-14 + (i % 3) * 14, top + 8 + (i / 3) * ((40.0 - top) / 2.0))
		_gem(gem, 5.0, c.lightened(0.1 * (i % 2)))
	if thump > 0.9:
		for k in 4:
			var a := -PI * 0.9 + k * 0.6
			draw_line(Vector2(0, 40) + Vector2.from_angle(a) * 28, Vector2(0, 40) + Vector2.from_angle(a) * 36, BONE, 2)


## A battered red first-aid box with a white cross, its lid flapping open,
## a roll of duct tape and a wrench poking out.
func _emergency_kit(c: Color) -> void:
	var flap := absf(sin(_time * 2.0)) * 0.5
	# Lid, hinged at the back.
	_xform(-flap, Vector2(-34, -16))
	_poly([Vector2(0, 0), Vector2(68, 0), Vector2(68, -12), Vector2(0, -12)], c.darkened(0.15))
	_xform()
	# Things poking out.
	draw_line(Vector2(16, -14), Vector2(28, -40), OUTLINE, 7)
	draw_line(Vector2(16, -14), Vector2(28, -40), STEEL, 4)
	draw_circle(Vector2(29, -42), 6, STEEL)
	draw_circle(Vector2(29, -45), 3, Color(0.14, 0.11, 0.09))
	draw_circle(Vector2(-12, -18), 11, OUTLINE)
	draw_circle(Vector2(-12, -18), 9, Color(0.65, 0.67, 0.7))
	draw_circle(Vector2(-12, -18), 4, OUTLINE)
	# Box.
	_poly([Vector2(-36, -16), Vector2(36, -16), Vector2(36, 36), Vector2(-36, 36)], c)
	_poly([Vector2(-6, -6), Vector2(6, -6), Vector2(6, 6), Vector2(18, 6), Vector2(18, 18), Vector2(6, 18),
			Vector2(6, 30), Vector2(-6, 30), Vector2(-6, 18), Vector2(-18, 18), Vector2(-18, 6), Vector2(-6, 6)], BONE)
	draw_rect(Rect2(-8, 36, 16, 6), OUTLINE)  # latch
	_rust(Vector2(-26, 26), 6, 3)


## A greasy plastic gas card, bent at one corner, a fuel-drop logo and a
## chip; it glints, and a drop of fuel drips from it now and then.
func _gas_card(c: Color) -> void:
	var tilt := sin(_time * 1.4) * 0.08
	_xform(-0.2 + tilt)
	_poly([Vector2(-48, -30), Vector2(48, -30), Vector2(48, 22), Vector2(36, 32), Vector2(-48, 32)], OUTLINE)
	_poly([Vector2(-44, -26), Vector2(44, -26), Vector2(44, 20), Vector2(34, 28), Vector2(-44, 28)], c)
	draw_rect(Rect2(-44, -14, 88, 10), OUTLINE)
	draw_rect(Rect2(-34, 4, 16, 12), GOLD)
	draw_rect(Rect2(-34, 4, 16, 12), OUTLINE, false, 1.5)
	# Fuel-drop logo.
	_poly([Vector2(22, -2), Vector2(30, 12), Vector2(22, 20), Vector2(14, 12)], Color(1, 0.95, 0.85))
	draw_string(W.title_font(), Vector2(-10, 24), "GAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, OUTLINE)
	var glint := fmod(_time * 0.7, 1.0)
	draw_line(Vector2(-44 + glint * 88, -26), Vector2(-54 + glint * 88, 28), Color(1, 1, 1, 0.35), 4)
	_xform()
	var drip := fmod(_time * 0.9, 1.0)
	draw_circle(Vector2(30, 34 + drip * 16), 3.5 * (1.0 - drip * 0.4), Color(1, 0.6, 0.15, 1.0 - drip))


## A rolled-up warranty certificate tied with red tape and a wax seal, a
## wrench crossed behind it.
func _warranty(c: Color) -> void:
	_xform(0.6)
	draw_rect(Rect2(-6, -48, 12, 96), OUTLINE)
	draw_rect(Rect2(-4, -46, 8, 92), STEEL)
	draw_circle(Vector2(0, -48), 12, OUTLINE)
	draw_circle(Vector2(0, -48), 9, STEEL)
	draw_circle(Vector2(0, -54), 6, Color(0.14, 0.11, 0.09))
	_xform()
	_poly([Vector2(-40, -22), Vector2(40, -22), Vector2(40, 22), Vector2(-40, 22)], BONE)
	for y in [-10.0, -2.0, 6.0]:
		draw_line(Vector2(-30, y), Vector2(20, y), Color(0.45, 0.4, 0.35), 2)
	draw_string(W.title_font(), Vector2(-30, -12), "5 YEARS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, c.darkened(0.5))
	draw_line(Vector2(-40, 0), Vector2(40, 0), W.BLOOD, 4)
	var pulse := 1.0 + 0.06 * sin(_time * 3.0)
	draw_circle(Vector2(26, 12), 13 * pulse, OUTLINE)
	draw_circle(Vector2(26, 12), 11 * pulse, W.BLOOD)
	draw_circle(Vector2(26, 12), 5, W.BLOOD.lightened(0.25))


## A dented brass bell on a bracket, swinging and ringing (sound lines), a
## pickaxe-shaped clapper.
func _miners_bell(c: Color) -> void:
	draw_line(Vector2(-30, -46), Vector2(30, -46), OUTLINE, 7)
	draw_line(Vector2(-30, -46), Vector2(30, -46), LEATHER, 4)
	var swing := sin(_time * 4.0) * 0.35
	_xform(swing, Vector2(0, -44))
	_poly([Vector2(-10, 4), Vector2(10, 4), Vector2(16, 26), Vector2(30, 56), Vector2(-30, 56), Vector2(-16, 26)], c)
	draw_line(Vector2(-30, 56), Vector2(30, 56), OUTLINE, 5)
	draw_line(Vector2(-8, 20), Vector2(-14, 48), Color(1, 1, 1, 0.45), 3)
	_rust(Vector2(14, 40), 6, 2)
	draw_line(Vector2(0, 50), Vector2(0, 62), OUTLINE, 3)
	_poly([Vector2(-8, 60), Vector2(8, 60), Vector2(0, 66)], STEEL)
	_xform()
	if absf(swing) > 0.25:  # ding
		var side := signf(swing)
		for i in 2:
			draw_arc(Vector2(side * 36, 6), 8.0 + i * 7.0, -0.7 if side > 0 else PI - 0.7, 0.7 if side > 0 else PI + 0.7, 6, BONE, 2.5)


## A punched loyalty card on a chain: a row of skull stamps, the last hole
## glowing as it gets punched, a pink "CRAZY" logo.
func _loyalty_card(c: Color) -> void:
	for k in 4:
		draw_circle(Vector2(0, -48 + k * 6), 2.2, W.CHROME.darkened(0.2))
	_poly([Vector2(-46, -26), Vector2(46, -26), Vector2(46, 30), Vector2(-46, 30)], OUTLINE)
	_poly([Vector2(-42, -22), Vector2(42, -22), Vector2(42, 26), Vector2(-42, 26)], Color(0.15, 0.1, 0.13))
	draw_string(W.title_font(), Vector2(-36, -4), "CRAZY", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c)
	for i in 5:
		var at := Vector2(-30 + i * 15, 14)
		if i < 4:
			draw_circle(at, 6, BONE)
			draw_circle(at + Vector2(-2, -1), 1.4, OUTLINE)
			draw_circle(at + Vector2(2, -1), 1.4, OUTLINE)
		else:
			var glow := 0.5 + 0.5 * sin(_time * 5.0)
			draw_circle(at, 6 + glow * 2.0, Color(c, 0.4 * glow))
			draw_circle(at, 5, OUTLINE)


## A rusty birdcage on a hook: a yellow canary hopping on its perch,
## chirping, a lump of coal glinting on the cage floor.
func _canary_cage(c: Color) -> void:
	var swing := sin(_time * 1.8) * 0.08
	_xform(swing, Vector2(0, -46))
	# Hook and ring.
	draw_arc(Vector2(0, -6), 6, PI, TAU, 8, OUTLINE, 5)
	draw_arc(Vector2(0, -6), 6, PI, TAU, 8, STEEL, 2.5)
	# Dome and bars.
	var top := Vector2(0, 4)
	var floor_y := 84.0
	for i in 7:
		var x := -30.0 + i * 10.0
		var bar_top := top + Vector2(x * 0.55, 14.0 - absf(x) * 0.25)
		draw_line(bar_top, Vector2(x, floor_y), OUTLINE, 5)
		draw_line(bar_top, Vector2(x, floor_y), W.RUST.lightened(0.1), 2.5)
	draw_arc(top + Vector2(0, 22), 18, PI, TAU, 12, OUTLINE, 6)
	draw_arc(top + Vector2(0, 22), 18, PI, TAU, 12, W.RUST, 3)
	# Coal lump on the floor, glinting.
	_poly([Vector2(-16, floor_y - 2), Vector2(-10, floor_y - 14), Vector2(2, floor_y - 17), Vector2(14, floor_y - 10),
			Vector2(16, floor_y - 2)], c)
	var glint := maxf(0.0, sin(_time * 2.3)) ** 6
	draw_circle(Vector2(4, floor_y - 12), 2.5, Color(0.8, 0.85, 1.0, 0.3 + 0.7 * glint))
	# Floor tray.
	_poly([Vector2(-36, floor_y - 2), Vector2(36, floor_y - 2), Vector2(32, floor_y + 6), Vector2(-32, floor_y + 6)], STEEL.darkened(0.3))
	# Perch and the canary hopping on it.
	draw_line(Vector2(-22, 52), Vector2(22, 52), OUTLINE, 5)
	draw_line(Vector2(-22, 52), Vector2(22, 52), LEATHER, 3)
	var hop := absf(sin(_time * 5.0)) * 5.0
	var bird := Vector2(2, 42 - hop)
	draw_circle(bird, 10, OUTLINE)
	draw_circle(bird, 8.5, Color(1.0, 0.85, 0.2))
	draw_circle(bird + Vector2(6, -9), 7, OUTLINE)
	draw_circle(bird + Vector2(6, -9), 5.5, Color(1.0, 0.88, 0.3))
	draw_circle(bird + Vector2(8, -10), 1.5, OUTLINE)
	_poly([bird + Vector2(11, -9), bird + Vector2(17, -7), bird + Vector2(11, -6)], W.FIRE)
	_poly([bird + Vector2(-7, 0), bird + Vector2(-17, 6), bird + Vector2(-8, 5)], Color(0.9, 0.7, 0.15))
	if fmod(_time, 2.0) < 0.5:  # chirp
		draw_arc(bird + Vector2(18, -14), 5, -0.8, 0.8, 6, BONE, 2)
		draw_arc(bird + Vector2(18, -14), 9, -0.8, 0.8, 6, BONE, 2)
	_xform()


## A dented carbide miner's lamp in a scrap cage, its flame throwing light
## over a heap of ore nuggets.
func _miners_lamp(c: Color) -> void:
	var glow := 0.8 + 0.2 * sin(_time * 13.0) * sin(_time * 5.0)
	for i in 3:
		draw_circle(Vector2(0, -6), (44.0 - i * 10.0) * glow, Color(W.BLAZE, 0.07 + i * 0.03))
	# Ore heap at its foot.
	var ores: Array[Color] = [c, Items.color(&"iron"), Items.color(&"gold"), Items.color(&"silver"), Items.color(&"coal")]
	for i in ores.size():
		_nugget(Vector2(-34 + i * 17, 40 + (i % 2) * 4), 9, ores[i], false)
	# Body: a tank with a reflector dish.
	_poly([Vector2(-16, 34), Vector2(16, 34), Vector2(13, 4), Vector2(-13, 4)], STEEL.darkened(0.2))
	_rust(Vector2(0, 20), 9)
	_poly([Vector2(-22, 4), Vector2(22, 4), Vector2(18, -2), Vector2(-18, -2)], GOLD.darkened(0.15))
	# Cage and glass with the flame.
	_poly([Vector2(-12, -2), Vector2(12, -2), Vector2(10, -34), Vector2(-10, -34)], Color(1, 0.9, 0.6, 0.35))
	_flame(Vector2(0, -6), Vector2.UP, 12, 24, 1.0)
	for x: float in [-11.0, 0.0, 11.0]:
		draw_line(Vector2(x, -2), Vector2(x * 0.85, -34), OUTLINE, 3)
		draw_line(Vector2(x, -2), Vector2(x * 0.85, -34), STEEL, 1.5)
	_poly([Vector2(-14, -34), Vector2(14, -34), Vector2(6, -42), Vector2(-6, -42)], STEEL.darkened(0.2))
	# Bail handle, swinging a little.
	var sway := sin(_time * 1.8) * 4.0
	draw_arc(Vector2(sway * 0.3, -42), 14, PI, TAU, 12, OUTLINE, 5)
	draw_arc(Vector2(sway * 0.3, -42), 14, PI, TAU, 12, W.CHROME.darkened(0.15), 2.5)


## A jeweller's loupe the size of a fist, a gem magnified huge behind the
## lens, sparkling; a tiny chipped gem beside it.
func _cutters_loupe(c: Color) -> void:
	var at := Vector2(-6, -6)
	# Handle.
	draw_line(at + Vector2(24, 24), Vector2(44, 44), OUTLINE, 13)
	draw_line(at + Vector2(24, 24), Vector2(44, 44), LEATHER, 8)
	W.rivet(self, at + Vector2(28, 28), 3)
	# The gem behind the lens, big; a small one outside.
	_gem(Vector2(30, -34), 8, c)
	draw_circle(at, 34, Color(0.75, 0.9, 1.0, 0.25))
	_gem(at + Vector2(0, 2), 22 + sin(_time * 2.0) * 1.5, c)
	# Lens glare and the brass rim.
	draw_arc(at, 26, -2.6, -1.6, 10, Color(1, 1, 1, 0.55), 4)
	_ring(at, 34, GOLD, 6)
	for i in 6:
		W.rivet(self, at + Vector2.from_angle(TAU * i / 6.0 + 0.3) * 34.0, 2.2)
	var twinkle := maxf(0.0, sin(_time * 2.3)) ** 6
	if twinkle > 0.05:
		_spikes(at + Vector2(10, -10), 2.0, 4.0 + 12.0 * twinkle, 4, Color(1, 1, 1, twinkle), 0.0, 0.3)


## A scorched scrap of map with a dashed trail from a skull to a red X
## over a hoard of gems and ore.
func _lode_map(c: Color) -> void:
	var curl := sin(_time * 1.5) * 2.0
	_poly([Vector2(-44, -36 + curl), Vector2(40, -40), Vector2(46, 34 - curl), Vector2(-40, 38)], c)
	# Burnt, ragged edges.
	for i in 7:
		draw_circle(Vector2(-44 + i * 14, -38 + curl * (1.0 - i / 6.0)), 3.5, W.RUST_DARK)
		draw_circle(Vector2(-40 + i * 14, 37 - curl * i / 6.0), 3.0, W.RUST_DARK)
	draw_line(Vector2(-30, -20), Vector2(-8, -24), c.darkened(0.35), 2)  # ridges
	draw_line(Vector2(-14, 10), Vector2(8, 6), c.darkened(0.35), 2)
	# Skull start and dashed trail to the X.
	_disc(Vector2(-28, 20), 7, BONE)
	draw_circle(Vector2(-30, 19), 1.6, OUTLINE)
	draw_circle(Vector2(-26, 19), 1.6, OUTLINE)
	var trail: Array[Vector2] = [Vector2(-20, 14), Vector2(-6, 0), Vector2(-14, -14), Vector2(6, -18), Vector2(22, -6)]
	var lit := int(_time * 4.0) % 8
	for i in trail.size() - 1:
		for k in 3:
			var a := trail[i].lerp(trail[i + 1], k / 3.0)
			var b := trail[i].lerp(trail[i + 1], (k + 0.5) / 3.0)
			draw_line(a, b, W.BLOOD if (i * 3 + k) % 8 == lit else c.darkened(0.55), 2.5)
	var x := Vector2(24, -6)
	draw_line(x + Vector2(-7, -7), x + Vector2(7, 7), W.BLOOD, 4)
	draw_line(x + Vector2(-7, 7), x + Vector2(7, -7), W.BLOOD, 4)
	# The hoard spilling over the bottom corner.
	_gem(Vector2(30, 28), 8, Items.color(&"ruby"))
	_gem(Vector2(16, 34), 7, Items.color(&"emerald"))
	_nugget(Vector2(40, 40), 7, Items.color(&"gold"), false)
	_coin(Vector2(26, 42), 5.0 * absf(cos(_time * 5.0)) + 1.0, 5.0, GOLD)


# --- the full relic set: shared commons, rares, legendaries ---

## A welding torch spitting a blue flame over a glowing seam on a plate,
## sparks flying.
func _welding_torch(c: Color) -> void:
	_poly([Vector2(-44, 22), Vector2(44, 22), Vector2(44, 44), Vector2(-44, 44)], STEEL.darkened(0.25))
	draw_line(Vector2(-40, 26), Vector2(8, 26), Color(1.0, 0.55, 0.2, 0.8 + 0.2 * sin(_time * 9.0)), 4)
	draw_line(Vector2(-40, 26), Vector2(8, 26), Color(1, 0.9, 0.6), 1.5)
	W.rivet(self, Vector2(-36, 36), 2.5)
	W.rivet(self, Vector2(36, 36), 2.5)
	var tip := Vector2(10 + sin(_time * 1.5) * 4.0, 16)
	for i in 3:
		draw_circle(tip, 10.0 - i * 3.0, Color(c, 0.25 + i * 0.25))
	for i in 6:
		var t := fposmod(_time * 1.6 + i / 6.0, 1.0)
		var dir := Vector2.from_angle(-PI * 0.15 - i * 0.45)
		draw_line(tip + dir * (6 + t * 30), tip + dir * (10 + t * 30), Color(W.BLAZE, 1.0 - t), 2.5)
	_xform(-0.9, tip + Vector2(8, -6))
	_poly([Vector2(-4, 0), Vector2(4, 0), Vector2(5, -22), Vector2(-5, -22)], W.CHROME.darkened(0.1))
	_poly([Vector2(-8, -22), Vector2(8, -22), Vector2(8, -44), Vector2(-8, -44)], W.BLOOD)
	draw_line(Vector2(0, -44), Vector2(10, -56), OUTLINE, 6)
	draw_line(Vector2(0, -44), Vector2(10, -56), RUBBER.lightened(0.2), 3)
	_xform()


## A patched leather satchel bursting with ore and scrap, its strap swaying.
func _scrap_satchel(c: Color) -> void:
	var sway := sin(_time * 2.0) * 3.0
	draw_arc(Vector2(sway, -14), 34, PI * 1.05, TAU - 0.05, 14, OUTLINE, 8)
	draw_arc(Vector2(sway, -14), 34, PI * 1.05, TAU - 0.05, 14, c.darkened(0.2), 4)
	_nugget(Vector2(-14, -16), 10, Items.color(&"iron"), false)
	_nugget(Vector2(10, -20), 9, Items.color(&"gold"), false)
	_gem(Vector2(0, -24), 8, Items.color(&"emerald"))
	_poly([Vector2(-36, -12), Vector2(36, -12), Vector2(40, 40), Vector2(-40, 40)], c)
	_poly([Vector2(-36, -12), Vector2(36, -12), Vector2(30, 10), Vector2(-30, 10)], c.darkened(0.15))
	_poly([Vector2(-6, 6), Vector2(6, 6), Vector2(6, 16), Vector2(-6, 16)], GOLD.darkened(0.2))
	_poly([Vector2(14, 20), Vector2(30, 20), Vector2(30, 34), Vector2(14, 34)], W.RUST)
	for i in 4:
		draw_line(Vector2(15 + i * 4, 19), Vector2(15 + i * 4, 35), BONE, 1.2)
	_rust(Vector2(-18, 26), 8, 3)


## A dented red crash helmet with a cracked visor, bouncing off the ground
## and squashing on each landing.
func _crash_helmet(c: Color) -> void:
	var t := fposmod(_time * 1.6, 1.0)
	var hop := sin(t * PI) * 18.0
	var squash := 1.0 - maxf(0.0, 0.15 - t) * 1.5
	draw_line(Vector2(-30, 44), Vector2(30, 44), Color(0, 0, 0, 0.4), 6)
	_xform(0.0, Vector2(0, 20 - hop), 1.0)
	draw_set_transform(size / 2.0 + Vector2(0, 20 - hop) * minf(size.x, size.y) / 100.0, 0.0,
			Vector2(1.0 / squash, squash) * minf(size.x, size.y) / 100.0)
	var dome := PackedVector2Array()
	for i in 17:
		dome.append(Vector2.from_angle(PI + PI * i / 16.0) * Vector2(38, 40))
	dome.append(Vector2(38, 10))
	dome.append(Vector2(-38, 10))
	_poly(Array(dome), c)
	draw_arc(Vector2.ZERO, 30, PI * 1.15, PI * 1.45, 8, Color(1, 1, 1, 0.5), 4)
	_poly([Vector2(-2, -8), Vector2(38, -8), Vector2(40, 8), Vector2(0, 10)], Color(0.15, 0.2, 0.25))
	draw_line(Vector2(10, -6), Vector2(18, 2), Color(0.8, 0.9, 1.0, 0.7), 1.5)
	draw_line(Vector2(18, 2), Vector2(14, 8), Color(0.8, 0.9, 1.0, 0.7), 1.5)
	draw_line(Vector2(-30, -22), Vector2(-6, -36), Color(1, 1, 1, 0.85), 5)
	draw_line(Vector2(-30, -22), Vector2(-6, -36), W.HAZARD, 3)
	_rust(Vector2(-18, -4), 6, 2)
	_xform()


## A torn raffle ticket with perforated edges and a flashing "x2".
func _raffle_ticket(c: Color) -> void:
	_xform(sin(_time * 1.5) * 0.08 - 0.15)
	_poly([Vector2(-44, -24), Vector2(44, -24), Vector2(44, 24), Vector2(-44, 24)], c)
	for i in 5:
		draw_circle(Vector2(-44, -18 + i * 9), 3, OUTLINE)
		draw_circle(Vector2(44, -18 + i * 9), 3, OUTLINE)
	for i in 6:
		draw_line(Vector2(-18, -20 + i * 7), Vector2(-18, -17 + i * 7), OUTLINE, 2)
	draw_string(W.title_font(), Vector2(-40, 6), "NO", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, OUTLINE)
	draw_string(W.title_font(), Vector2(-40, 18), "0042", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, OUTLINE)
	var flash := 0.6 + 0.4 * sin(_time * 7.0)
	draw_string(W.title_font(), Vector2(-12, 14), "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(W.HAZARD, flash))
	_xform()


## A brass token stamped with two chasing arrows, spinning on its edge.
func _restock_token(c: Color) -> void:
	var w := absf(cos(_time * 2.0))
	draw_set_transform(size / 2.0, 0.0, Vector2(maxf(0.08, w), 1.0) * minf(size.x, size.y) / 100.0)
	_disc(Vector2.ZERO, 38, GOLD.darkened(0.1))
	_ring(Vector2.ZERO, 32, GOLD.lightened(0.2), 3)
	draw_arc(Vector2.ZERO, 20, 0.3, PI - 0.3, 10, c, 5)
	draw_arc(Vector2.ZERO, 20, PI + 0.3, TAU - 0.3, 10, c, 5)
	_poly([Vector2(-26, -6), Vector2(-14, -6), Vector2(-20, 4)], c)
	_poly([Vector2(26, 6), Vector2(14, 6), Vector2(20, -4)], c)
	_xform()


## A cracked glass tip jar with a "TIPS" label, coins dropping in.
func _tip_jar(c: Color) -> void:
	for i in 3:
		var t := fposmod(_time * 0.9 + i / 3.0, 1.0)
		_coin(Vector2(-10 + i * 10, -54 + t * 60), 6.0 * absf(cos(_time * 6.0 + i)) + 1.0, 6.0, Color(GOLD, 1.0 - t * 0.6))
	_coin(Vector2(-12, 36), 9, 4, GOLD)
	_coin(Vector2(8, 34), 9, 4, GOLD.darkened(0.1))
	_coin(Vector2(-2, 28), 9, 4, GOLD)
	_poly([Vector2(-30, -14), Vector2(30, -14), Vector2(34, 42), Vector2(-34, 42)], Color(0.7, 0.9, 1.0, 0.22))
	_poly([Vector2(-34, -20), Vector2(34, -20), Vector2(34, -12), Vector2(-34, -12)], Color(0.7, 0.9, 1.0, 0.35))
	_poly([Vector2(-24, 2), Vector2(24, 2), Vector2(24, 20), Vector2(-24, 20)], BONE)
	draw_string(W.title_font(), Vector2(-20, 18), "TIPS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c.darkened(0.4))
	draw_line(Vector2(22, -8), Vector2(28, 10), Color(1, 1, 1, 0.6), 1.5)


## A little prize wheel with a lead weight bolted on, always stopping with
## the pink jackpot wedge under the pointer.
func _rigged_wheel(c: Color) -> void:
	var wobble := sin(_time * 3.0) * 0.4 * (1.0 - fposmod(_time * 0.5, 1.0))
	var colors: Array[Color] = [c, W.RUST, STEEL, W.FIRE, BONE, W.RUST, STEEL, W.FIRE]
	_xform(wobble - PI / 2.0 - TAU / 16.0)
	draw_circle(Vector2.ZERO, 40, OUTLINE)
	for i in 8:
		var pts := PackedVector2Array([Vector2.ZERO])
		for k in 5:
			pts.append(Vector2.from_angle(TAU * (i + k / 4.0) / 8.0) * 37.0)
		draw_colored_polygon(pts, colors[i])
	_disc(Vector2.from_angle(TAU * 4.5 / 8.0) * 26.0, 6, Color(0.3, 0.3, 0.32))  # the lead weight
	_xform()
	_disc(Vector2.ZERO, 7, GOLD)
	_poly([Vector2(-8, -52), Vector2(8, -52), Vector2(0, -36)], W.BLOOD)
	if fposmod(_time * 0.5, 1.0) > 0.8:
		draw_string(W.title_font(), Vector2(-26, 54), "JACKPOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)


## Welding goggles with green X-ray lenses, scan lines sweeping through them.
func _xray_goggles(c: Color) -> void:
	draw_line(Vector2(-48, -4), Vector2(48, -4), OUTLINE, 9)
	draw_line(Vector2(-48, -4), Vector2(48, -4), LEATHER, 5)
	for x: float in [-22.0, 22.0]:
		_disc(Vector2(x, 0), 20, STEEL.darkened(0.2))
		draw_circle(Vector2(x, 0), 15, Color(0.05, 0.2, 0.08))
		draw_circle(Vector2(x, 0), 15, Color(c, 0.35 + 0.15 * sin(_time * 4.0)))
		var scan := fposmod(_time * 1.2, 1.0) * 30.0 - 15.0
		var half := sqrt(maxf(0.0, 225.0 - scan * scan))
		draw_line(Vector2(x - half, scan), Vector2(x + half, scan), c.lightened(0.4), 2)
		draw_circle(Vector2(x - 6, -6), 3, Color(1, 1, 1, 0.6))
	# A nugget seen through the right lens.
	_nugget(Vector2(22, 4), 6, Color(c.lightened(0.3), 0.7), false)
	_poly([Vector2(-4, -6), Vector2(4, -6), Vector2(6, 4), Vector2(-6, 4)], STEEL)


## An old miner's pickaxe, its head shimmering in rainbow foil.
func _miners_pick(c: Color) -> void:
	_xform(-0.6 + sin(_time * 1.2) * 0.08)
	_poly([Vector2(-5, -30), Vector2(5, -30), Vector2(6, 50), Vector2(-6, 50)], LEATHER)
	for i in 3:
		draw_line(Vector2(-6, 30 + i * 6), Vector2(6, 34 + i * 6), OUTLINE, 2)
	var head := Color.from_hsv(fposmod(_time * 0.3, 1.0), 0.55, 1.0)
	_poly([Vector2(-48, -26), Vector2(-20, -40), Vector2(0, -42), Vector2(20, -40), Vector2(48, -26),
			Vector2(20, -30), Vector2(0, -30), Vector2(-20, -30)], head)
	var shine := fposmod(_time * 0.8, 1.6) - 0.3
	if shine < 1.0:
		var x := lerpf(-44.0, 44.0, shine)
		draw_line(Vector2(x - 4, -38), Vector2(x + 4, -28), Color(1, 1, 1, 0.8), 3)
	_poly([Vector2(-8, -42), Vector2(8, -42), Vector2(8, -28), Vector2(-8, -28)], c.darkened(0.2))
	W.rivet(self, Vector2(0, -35), 2.5)
	_xform()


## The great eye in a carved stone triangle, rays turning behind it, its
## pupil darting around.
func _all_seeing_eye(c: Color) -> void:
	for i in 12:
		var a := _time * 0.4 + TAU * i / 12.0
		draw_line(Vector2.from_angle(a) * 30.0, Vector2.from_angle(a) * (46.0 + 4.0 * sin(_time * 3.0 + i)), Color(c, 0.5), 3)
	_poly([Vector2(0, -44), Vector2(42, 32), Vector2(-42, 32)], Color(0.4, 0.37, 0.34))
	_poly([Vector2(0, -32), Vector2(32, 24), Vector2(-32, 24)], Color(0.3, 0.27, 0.25), false)
	var open := clampf(absf(sin(_time * 0.7)) * 3.0, 0.15, 1.0)
	var lid := PackedVector2Array()
	for i in 9:
		lid.append(Vector2(-22 + i * 5.5, 6 - sin(PI * i / 8.0) * 12.0 * open))
	for i in 9:
		lid.append(Vector2(22 - i * 5.5, 6 + sin(PI * i / 8.0) * 12.0 * open))
	draw_colored_polygon(lid, BONE)
	var look := Vector2(sin(_time * 1.3) * 7.0, cos(_time * 0.9) * 2.0) * open
	draw_circle(Vector2(0, 6) + look, 8 * open + 1.0, c)
	draw_circle(Vector2(0, 6) + look, 4 * open, OUTLINE)
	lid.append(lid[0])
	draw_polyline(lid, OUTLINE, 3)


## A burning phoenix feather drifting upward, embers falling off it.
func _phoenix_feather(c: Color) -> void:
	var drift := sin(_time * 1.3) * 5.0
	for i in 5:
		var t := fposmod(_time * 0.7 + i / 5.0, 1.0)
		draw_circle(Vector2(sin(i * 2.1) * 20.0, 10 + t * 40.0), 3.0 * (1.0 - t), Color(W.BLAZE, 1.0 - t))
	_flame(Vector2(drift, 20), Vector2.UP, 40, 60, 2.0)
	_xform(0.35 + sin(_time * 1.3) * 0.08, Vector2(drift, 0))
	var vane := PackedVector2Array()
	for i in 9:
		vane.append(Vector2(-14 * sin(PI * i / 8.0) - 2, 40 - i * 10.0))
	for i in 9:
		vane.append(Vector2(14 * sin(PI * (8 - i) / 8.0) + 2, -40 + i * 10.0))
	draw_colored_polygon(vane, c)
	for i in 6:
		draw_line(Vector2(0, -28 + i * 10), Vector2(-12, -34 + i * 10), c.darkened(0.3), 1.5)
		draw_line(Vector2(0, -28 + i * 10), Vector2(12, -34 + i * 10), c.lightened(0.2), 1.5)
	draw_line(Vector2(0, 48), Vector2(0, -42), BONE, 3)
	_xform()


## Two scrap gift boxes stacked, bows of barbed wire, both lids popping.
func _twin_gift(c: Color) -> void:
	for k in 2:
		var at := Vector2(-14 + k * 30, 22 - k * 28)
		var w := 26.0 - k * 4.0
		var pop := maxf(0.0, sin(_time * 3.0 + k * PI)) * 8.0
		_poly([at + Vector2(-w, -w * 0.4), at + Vector2(w, -w * 0.4), at + Vector2(w, w), at + Vector2(-w, w)], c if k == 0 else W.NEON_CYAN.darkened(0.3))
		draw_line(at + Vector2(0, -w * 0.4), at + Vector2(0, w), GOLD, 5)
		_poly([at + Vector2(-w - 3, -w * 0.4 - 10 - pop), at + Vector2(w + 3, -w * 0.4 - 10 - pop),
				at + Vector2(w + 3, -w * 0.4 - pop), at + Vector2(-w - 3, -w * 0.4 - pop)], (c if k == 0 else W.NEON_CYAN.darkened(0.3)).lightened(0.15))
		draw_arc(at + Vector2(-6, -w * 0.4 - 16 - pop), 6, 0, TAU, 8, STEEL, 2.5)
		draw_arc(at + Vector2(6, -w * 0.4 - 16 - pop), 6, 0, TAU, 8, STEEL, 2.5)


# --- Basic machine relics: gold and fuel ---

## A dented prospector's pan swirling water around gold flakes.
func _gold_pan(c: Color) -> void:
	_poly([Vector2(-46, -6), Vector2(46, -6), Vector2(32, 22), Vector2(-32, 22)], STEEL.darkened(0.15))
	draw_line(Vector2(46, -6), Vector2(54, -14), OUTLINE, 6)
	draw_colored_polygon(PackedVector2Array([Vector2(-40, -2), Vector2(40, -2), Vector2(28, 16), Vector2(-28, 16)]), Color(0.3, 0.5, 0.65, 0.7))
	for i in 6:
		var a := _time * 1.5 + TAU * i / 6.0
		_nugget(Vector2(cos(a) * 20.0, 7 + sin(a) * 4.0), 4.0 + (i % 2) * 1.5, c, false)
	draw_arc(Vector2(0, 7), 26, _time * 2.0, _time * 2.0 + 1.5, 8, Color(1, 1, 1, 0.4), 2)
	_rust(Vector2(-30, 14), 6, 2)


## A coal shovel heaped with glowing coal, flames licking it.
func _coal_stoker(c: Color) -> void:
	_xform(-0.5 + sin(_time * 2.5) * 0.12)
	_poly([Vector2(-4, -50), Vector2(4, -50), Vector2(5, 6), Vector2(-5, 6)], LEATHER)
	_poly([Vector2(-26, 4), Vector2(26, 4), Vector2(30, 40), Vector2(-30, 40)], STEEL.darkened(0.25))
	_flame(Vector2(0, 8), Vector2.UP, 40, 30, 1.0)
	for i in 4:
		_nugget(Vector2(-16 + i * 11, 12 - (i % 2) * 6), 8, c.lightened(0.05), false)
		draw_circle(Vector2(-16 + i * 11, 14 - (i % 2) * 6), 2.5, Color(W.FIRE, 0.6 + 0.4 * sin(_time * 6.0 + i)))
	_xform()


## Two gold nuggets on a chain, spinning around each other.
func _twin_nugget(c: Color) -> void:
	draw_line(Vector2(0, -50), Vector2(0, -22), OUTLINE, 4)
	for i in 4:
		draw_circle(Vector2(0, -48 + i * 8), 3, STEEL)
	var a := _time * 2.0
	for k in 2:
		var at := Vector2(cos(a + k * PI) * 18.0, 8 + sin(a + k * PI) * 6.0)
		draw_line(Vector2(0, -20), at, STEEL, 2)
		_nugget(at, 16 - k * 2, c, false)
	var twinkle := maxf(0.0, sin(_time * 2.5)) ** 6
	if twinkle > 0.05:
		_spikes(Vector2(16, -6), 2.0, 4.0 + 12.0 * twinkle, 4, Color(1, 1, 1, twinkle), 0.0, 0.3)


## A rusty ore hopper (a funnel on legs), gold nuggets tumbling through it
## and vanishing out the bottom.
func _gold_hopper(c: Color) -> void:
	_poly([Vector2(-44, -30), Vector2(44, -30), Vector2(10, 14), Vector2(-10, 14)], W.RUST)
	_poly([Vector2(-10, 14), Vector2(10, 14), Vector2(8, 30), Vector2(-8, 30)], STEEL.darkened(0.2))
	for x: float in [-30.0, 30.0]:
		draw_line(Vector2(x, -10), Vector2(x * 1.2, 48), OUTLINE, 5)
		draw_line(Vector2(x, -10), Vector2(x * 1.2, 48), STEEL, 2.5)
	_rust(Vector2(-12, -14), 14, 4)
	for i in 4:
		var t := fposmod(_time * 0.8 + i / 4.0, 1.0)
		var at := Vector2(lerpf(-28.0 + i * 18.0, 0.0, t), -50 + t * 80.0)
		_nugget(at, 8.0 * (1.0 - t * 0.6), Color(c, 1.0 - maxf(0.0, t - 0.7) * 3.0), false)


## A jerrycan with a glass window full of molten gold, a nugget-shaped cap.
func _gold_reserve(c: Color) -> void:
	var can := W.BLOOD.darkened(0.1)
	_poly([Vector2(-30, -26), Vector2(10, -26), Vector2(18, -36), Vector2(28, -28), Vector2(30, 42), Vector2(-30, 42)], can)
	draw_line(Vector2(-26, -20), Vector2(26, 38), can.darkened(0.3), 4)
	draw_line(Vector2(26, -20), Vector2(-26, 38), can.darkened(0.3), 4)
	_poly([Vector2(-16, -8), Vector2(16, -8), Vector2(16, 28), Vector2(-16, 28)], OUTLINE)
	var level := 0.55 + 0.1 * sin(_time * 1.5)
	draw_rect(Rect2(-14, 26 - 34 * level, 28, 34 * level), c)
	draw_line(Vector2(-14, 26 - 34 * level), Vector2(14, 26 - 34 * level), c.lightened(0.5), 2)
	_nugget(Vector2(-14, -36), 9, c, false)
	W.rivet(self, Vector2(-24, 34), 2.2)
	W.rivet(self, Vector2(24, 34), 2.2)


## A golden hand reaching out; ore it touches turns to gold.
func _midas_touch(c: Color) -> void:
	var t := fposmod(_time * 0.5, 1.0)
	var ore_color := Items.color(&"iron").lerp(c, smoothstep(0.3, 0.6, t))
	_nugget(Vector2(26, 22), 14, ore_color, false)
	if t > 0.3 and t < 0.7:
		_spikes(Vector2(26, 22), 6.0, 22.0, 6, Color(c, 0.6), _time, 0.15)
	_poly([Vector2(-46, 30), Vector2(-20, 30), Vector2(-14, 8), Vector2(-34, 4), Vector2(-48, 14)], c.darkened(0.1))
	for i in 4:
		var y := -6.0 + i * 8.0
		_poly([Vector2(-18, y), Vector2(14 - i * 3, y - 4), Vector2(16 - i * 3, y + 3), Vector2(-16, y + 6)], c)
	_poly([Vector2(-34, 6), Vector2(-24, -14), Vector2(-18, -10), Vector2(-24, 8)], c)
	draw_line(Vector2(-30, 26), Vector2(-20, 12), Color(1, 1, 1, 0.5), 2)


## A chrome carburetor with an alchemist's flask on top, bubbling, gold
## nuggets popping out of its throat.
func _carburetor(c: Color) -> void:
	_poly([Vector2(-30, 0), Vector2(30, 0), Vector2(30, 40), Vector2(-30, 40)], W.CHROME.darkened(0.15))
	_ring(Vector2(0, 20), 12, STEEL.darkened(0.3), 4)
	draw_circle(Vector2(0, 20), 9, OUTLINE)
	for x: float in [-22.0, 22.0]:
		W.rivet(self, Vector2(x, 8), 2.2)
		W.rivet(self, Vector2(x, 32), 2.2)
	# The flask.
	_poly([Vector2(-6, -36), Vector2(6, -36), Vector2(6, -24), Vector2(20, 0), Vector2(-20, 0), Vector2(-6, -24)], Color(0.6, 0.9, 0.7, 0.4))
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -10), Vector2(14, -10), Vector2(20, 0), Vector2(-20, 0)]), Color(c, 0.9))
	for i in 3:
		var t := fposmod(_time * 1.2 + i / 3.0, 1.0)
		draw_circle(Vector2(-6 + i * 6, -8 - t * 24), 2.5 * (1.0 - t), Color(c.lightened(0.4), 1.0 - t))
	# Nuggets popping out the throat.
	var pop := fposmod(_time * 0.9, 1.0)
	_nugget(Vector2(lerpf(0.0, 38.0, pop), 20 - sin(pop * PI) * 30.0), 7, c, false)


## A dented brass bugle with an "ENCORE" banner hanging off it, blaring
## notes, the bell swinging up on each blast.
func _encore_horn(c: Color) -> void:
	var blast := maxf(0.0, sin(_time * 3.0))
	_xform(-0.25 - blast * 0.12)
	draw_line(Vector2(-40, 6), Vector2(6, 6), OUTLINE, 9)
	draw_line(Vector2(-40, 6), Vector2(6, 6), c, 5)
	draw_arc(Vector2(-12, -4), 10, PI * 0.5, PI * 1.5, 10, OUTLINE, 8)
	draw_arc(Vector2(-12, -4), 10, PI * 0.5, PI * 1.5, 10, c, 4)
	draw_line(Vector2(-12, -14), Vector2(10, -14), OUTLINE, 8)
	draw_line(Vector2(-12, -14), Vector2(10, -14), c, 4)
	_poly([Vector2(6, -18), Vector2(40, -30), Vector2(44, 0), Vector2(40, 28), Vector2(6, 10)], c)
	_poly([Vector2(36, -26), Vector2(44, -28), Vector2(46, 26), Vector2(38, 24)], c.darkened(0.3))
	_poly([Vector2(-48, 2), Vector2(-40, 0), Vector2(-40, 12), Vector2(-48, 10)], STEEL)
	_rust(Vector2(24, 6), 7, 2)
	_poly([Vector2(-30, 14), Vector2(10, 14), Vector2(8, 34), Vector2(-28, 34)], W.BLOOD)
	draw_string(W.title_font(), Vector2(-28, 30), "ENCORE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, BONE)
	_xform()
	for i in 3:
		var t := fposmod(_time * 0.8 + i / 3.0, 1.0)
		var at := Vector2(30 + t * 18.0, -30 - t * 26.0 + sin(t * 9.0 + i) * 4.0)
		draw_circle(at, 4.5, Color(BONE, 1.0 - t))
		draw_line(at + Vector2(4, 0), at + Vector2(4, -12), Color(BONE, 1.0 - t), 2)


## A squat stone idol with a ghostly copy of itself pulsing out of it
## again and again, rings of echo spreading.
func _echo_idol(c: Color) -> void:
	for i in 2:
		var t := fposmod(_time * 0.6 + i * 0.5, 1.0)
		draw_arc(Vector2(0, 2), 20.0 + t * 30.0, 0, TAU, 24, Color(c, 0.5 * (1.0 - t)), 3)
	var ghost := fposmod(_time * 0.6, 1.0)
	_idol_body(Vector2(ghost * 18.0, -ghost * 8.0), Color(c, 0.45 * (1.0 - ghost)), false)
	_idol_body(Vector2.ZERO, Color(0.5, 0.48, 0.44), true)
	var glow := 0.6 + 0.4 * sin(_time * 4.0)
	draw_circle(Vector2(-8, -12), 3.5, Color(c, glow))
	draw_circle(Vector2(8, -12), 3.5, Color(c, glow))


func _idol_body(at: Vector2, color: Color, outline: bool) -> void:
	var body := [at + Vector2(-20, -34), at + Vector2(20, -34), at + Vector2(24, -18), at + Vector2(18, 4), at + Vector2(26, 40),
			at + Vector2(-26, 40), at + Vector2(-18, 4), at + Vector2(-24, -18)]
	_poly(body, color, outline)
	if outline:
		draw_line(at + Vector2(-12, 0), at + Vector2(12, 0), color.darkened(0.4), 3)
		draw_line(at + Vector2(-10, 12), at + Vector2(10, 12), color.darkened(0.3), 2)
		_poly([at + Vector2(-6, -6), at + Vector2(6, -6), at + Vector2(0, 2)], color.darkened(0.35))
		_rust(at + Vector2(10, 24), 6, 2)


## A battered stethoscope pressed to a rusty safe dial that keeps turning;
## a click ring pulses out when it lands on the number.
func _stethoscope(c: Color) -> void:
	# The safe door and its dial.
	_poly([Vector2(-6, -40), Vector2(44, -40), Vector2(44, 38), Vector2(-6, 38)], Color(0.35, 0.33, 0.32))
	_rust(Vector2(30, 26), 8, 3)
	var dial := Vector2(19, -2)
	draw_circle(dial, 20, OUTLINE)
	draw_circle(dial, 17, STEEL)
	var turn := floorf(_time * 2.0) * 0.6 + smoothstep(0.0, 0.3, fposmod(_time * 2.0, 1.0)) * 0.6
	for k in 12:
		var a := TAU * k / 12.0 + turn
		draw_line(dial + Vector2.from_angle(a) * 12.0, dial + Vector2.from_angle(a) * 16.0, OUTLINE, 2)
	draw_circle(dial, 6, STEEL.darkened(0.35))
	draw_line(dial, dial + Vector2.from_angle(turn - PI / 2.0) * 11.0, W.BLOOD, 3)
	var click := fposmod(_time * 2.0, 1.0)
	draw_arc(dial, 20.0 + click * 16.0, 0, TAU, 24, Color(c, 0.6 * (1.0 - click)), 2)
	# Tubes: from the chest piece on the safe, round to the ear tips.
	var chest := Vector2(-2, 10)
	var tube := PackedVector2Array([chest, Vector2(-22, 16), Vector2(-38, 0), Vector2(-36, -24), Vector2(-26, -36)])
	draw_polyline(tube, OUTLINE, 8)
	draw_polyline(tube, c.darkened(0.45), 4)
	var tube2 := PackedVector2Array([Vector2(-36, -24), Vector2(-46, -36)])
	draw_polyline(tube2, OUTLINE, 8)
	draw_polyline(tube2, c.darkened(0.45), 4)
	for tip: Vector2 in [Vector2(-26, -36), Vector2(-46, -36)]:
		draw_circle(tip, 4.5, OUTLINE)
		draw_circle(tip, 3, c)
	draw_circle(chest, 10, OUTLINE)
	draw_circle(chest, 8, c)
	draw_circle(chest + Vector2(-2, -2), 3, c.lightened(0.5))


## A patched burlap loot sack with a $ stencilled on, bulging and bouncing,
## coins and a gem hopping out of its open neck and falling back in.
func _loot_sack(c: Color) -> void:
	var squash := 1.0 + sin(_time * 4.0) * 0.04
	var sack: Array = []
	for k in 20:
		var a := TAU * k / 20.0
		var r := Vector2(34.0 * squash, 30.0 / squash)
		sack.append(Vector2(0, 12) + Vector2(cos(a) * r.x, sin(a) * r.y))
	_poly(sack, Color(0.6, 0.47, 0.3), true)
	_poly([Vector2(-14, -16), Vector2(14, -16), Vector2(20, -32), Vector2(-20, -32)], Color(0.55, 0.42, 0.26), true)
	draw_line(Vector2(-16, -16), Vector2(16, -16), RUBBER, 5)
	draw_rect(Rect2(14, 18, 14, 12), Color(0.45, 0.35, 0.22))
	for k in 3:
		draw_line(Vector2(15 + k * 4, 18), Vector2(15 + k * 4, 30), OUTLINE, 1)
	draw_string(W.title_font(), Vector2(-14, 30), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.2, 0.45, 0.2))
	for k in 3:
		var life := fposmod(_time * 1.2 + k / 3.0, 1.0)
		var at := Vector2(-12 + k * 12, -32 - sin(life * PI) * 26.0)
		if k == 1:
			_poly([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)], Color(0.5, 0.95, 1.0), true)
		else:
			draw_circle(at, 6.5, OUTLINE)
			draw_circle(at, 5, c)
			draw_circle(at + Vector2(-1.5, -1.5), 1.6, c.lightened(0.6))
