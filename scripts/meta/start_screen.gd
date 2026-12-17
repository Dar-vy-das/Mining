extends Control
## Start screen: pick a machine, see records, start a dive. Loud on purpose,
## and all about the worm: its giant maw (WormArt, the in-game worm's own
## drawing) gapes behind the title, its spiked body coiling down the cave
## wall into the lava, writhing; every ROAR_EVERY seconds it roars - the
## screen shakes and rocks rain from the roof. All this
## inside a huge cavern - jagged walls with glowing crystals and glinting
## ore, stalactites dripping, party bulbs and a caged skull swinging from the
## roof, bats, and a bubbling lava river below throwing up embers. The title is drawn letter by letter,
## each one bouncing, flashing and burning. Every machine card shows its rig
## drawn live (CarVisual, drilling and spitting dirt) and its bonuses light up
## one after another (HIGHLIGHT_TIME each).

const GAME_SCENE := "res://scenes/game/game.tscn"
const W := preload("res://scripts/ui/wasteland.gd")
const TITLE := "MINING"
## Seconds each bonus line of a card stays lit.
const HIGHLIGHT_TIME := 0.9
## Seconds each tagline shows.
const TAGLINE_TIME := 3.0
const TAGLINES: Array[String] = [
	"THE SURFACE IS DEAD. THE LOOT IS DOWN.",
	"DIG FOR RELICS. OUTRUN THE WORM.",
	"NO BRAKES. NO REFUNDS. NO SURFACE.",
	"THE WORM IS HUNGRY. BE FASTER.",
	"GOLD DOWN THERE. TEETH TOO.",
	"IT HEARS YOUR DRILL.",
	"DIG FAST. IT'S RIGHT BEHIND YOU.",
]
## What glints in the cave walls, shallow to deep.
## Seconds between the worm's roars, and how long one shakes the screen.
const ROAR_EVERY := 6.0
const ROAR_TIME := 0.8
## The worm's centre line on the screen (fractions of its size), head first:
## the maw behind the title, the body down the left wall into the lava.
const WORM_PATH: Array[Vector2] = [Vector2(0.5, 0.2), Vector2(0.18, 0.33), Vector2(0.07, 0.52), Vector2(0.19, 0.72),
		Vector2(0.08, 0.9), Vector2(0.03, 1.15)]
const WORM_SEGMENTS := 22
const GLINTS: Array[StringName] = [&"copper", &"quartz", &"iron", &"topaz", &"silver", &"amethyst", &"gold", &"emerald", &"ruby", &"diamond"]

var _info: Label
var _machines: VBoxContainer
var _backdrop: Control
var _worm := WormArt.new()
## Rocks raining from the roof on a roar, over the worm.
var _debris: Control
var _title: Control
var _tagline: Label
var _start: Button
var _time := 0.0
## Bonus labels of every card, lit one at a time.
var _bonus_rows: Array[Label] = []
var _bonus_colors: Array[Color] = []
var _cars: Array[CarVisual] = []
var _previews: Array[Control] = []


func _ready() -> void:
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	Profile.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_info.text = "DEEPEST  %d m     RUNS  %d" % [Profile.best_depth, Profile.runs]
	for child in _machines.get_children():
		child.queue_free()
	_bonus_rows.clear()
	_bonus_colors.clear()
	_cars.clear()
	_previews.clear()
	var selected := Profile.selected_machine()
	for data in MachineData.load_all():
		_machines.add_child(_machine_card(data, data == selected))


func _process(delta: float) -> void:
	_time += delta
	_backdrop.queue_redraw()
	_update_worm()
	_debris.queue_redraw()
	_title.queue_redraw()
	var phase := fposmod(_time, TAGLINE_TIME)
	_tagline.text = TAGLINES[int(_time / TAGLINE_TIME) % TAGLINES.size()]
	_tagline.modulate.a = clampf(minf(phase, TAGLINE_TIME - phase) * 4.0, 0.0, 1.0)
	# The start button throbs and shakes a little.
	_start.pivot_offset = _start.size / 2.0
	_start.scale = Vector2.ONE * (1.0 + 0.05 * absf(sin(_time * 4.0)))
	_start.rotation = sin(_time * 21.0) * 0.008
	_animate_cards()


## Lights the card bonuses one by one, and keeps the rigs digging.
func _animate_cards() -> void:
	var lit := int(_time / HIGHLIGHT_TIME) % maxi(_bonus_rows.size(), 1)
	var pulse := sin(fposmod(_time, HIGHLIGHT_TIME) / HIGHLIGHT_TIME * PI)
	for i in _bonus_rows.size():
		var row := _bonus_rows[i]
		var on := i == lit
		row.pivot_offset = Vector2(0, row.size.y / 2.0)
		row.scale = Vector2.ONE * (1.0 + (0.08 * pulse if on else 0.0))
		row.add_theme_color_override(&"font_color", _bonus_colors[i].lightened(0.35) if on else Color(W.SAND, 0.5))
		row.text = ("▶ " if on else "   ") + String(row.get_meta(&"line"))
	for car in _cars:
		# Drives and drills ahead for a while, then drills down.
		var cycle := fposmod(_time, 6.0)
		car.drill_down = cycle > 3.0
		car.drilling = true
		car.driving = cycle < 3.0
	for preview in _previews:
		preview.queue_redraw()


func _machine_card(data: MachineData, selected: bool) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(640, 300)
	W.button(card, data.color.darkened(0.6 if selected else 0.8), 28)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box: StyleBoxFlat = card.get_theme_stylebox(state)
		box.border_color = data.color if selected else data.color.darkened(0.55)
		box.set_content_margin_all(18)
	card.pressed.connect(func() -> void: Profile.select_machine(data.id))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 22
	row.offset_right = -18
	row.offset_top = 16
	row.offset_bottom = -20
	row.add_theme_constant_override(&"separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(_rig_preview(data))

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override(&"separation", 6)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var name_label := Label.new()
	name_label.text = data.display_name.to_upper() + ("  ✓" if selected else "")
	text.add_child(W.title(name_label, 46, data.color))
	var description := Label.new()
	description.text = data.description
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size = Vector2(300, 0)
	text.add_child(W.text(description, 22, W.SAND))
	for ability in data.abilities():
		var bonus := Label.new()
		bonus.set_meta(&"line", ability)
		bonus.text = "   " + ability
		bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bonus.custom_minimum_size = Vector2(300, 0)
		text.add_child(W.title(bonus, 24, W.SAND))
		_bonus_rows.append(bonus)
		_bonus_colors.append(data.color)
	for child in text.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


## The machine's rig drawn big (CarVisual), digging, on a strip of ground in
## a glow of its colour.
func _rig_preview(data: MachineData) -> Control:
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(200, 240)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.clip_contents = true
	var car := CarVisual.new()
	car.body_color = data.color
	car.scale = Vector2.ONE * 2.2
	preview.draw.connect(_draw_preview.bind(preview, car, data.color))
	preview.add_child(car)
	_cars.append(car)
	_previews.append(preview)
	return preview


## Glow, ground, and dirt (and the odd ore) flying off the drill.
func _draw_preview(preview: Control, car: CarVisual, color: Color) -> void:
	var size := preview.size
	preview.draw_circle(Vector2(size.x / 2.0, 140), 120, Color(color, 0.12 + 0.05 * sin(_time * 3.0)))
	var ground := 150.0 + 28.0 * 2.2
	preview.draw_rect(Rect2(0, ground, size.x, size.y - ground), Color(0.22, 0.12, 0.06))
	preview.draw_line(Vector2(0, ground), Vector2(size.x, ground), Color(0.45, 0.25, 0.1), 4)
	car.position = Vector2(88, 150 + sin(_time * 18.0) * 1.5)
	var tip := Vector2(88, ground) if car.drill_down else Vector2(180, 150)
	for i in 9:
		var life := fposmod(_time * 1.8 + i * 0.37, 1.0)
		var dir := Vector2.from_angle(-PI / 2.0 + sin(i * 2.7) * 1.2)
		var at := tip + dir * life * 70.0 + Vector2(0, life * life * 60.0)
		var chunk := Color(0.45, 0.28, 0.12) if i % 3 else Items.color(GLINTS[i % GLINTS.size()])
		preview.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color(chunk, 1.0 - life))


## Title: every letter bounces on its own beat and flashes through fire
## colours, flames licking up behind, hot drips and sparks flying off.
func _draw_title() -> void:
	var font := W.title_font()
	var font_size := 124
	var size := _title.size
	var width := font.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := (size.x - width) / 2.0
	var base := size.y * 0.78
	for i in 7:
		W.flame(_title, Vector2(size.x * (0.18 + i * 0.11), base + 6), 40.0, 70.0 + 30.0 * sin(_time * 2.0 + i), _time, i * 1.3)
	var colors: Array[Color] = [W.BLAZE, W.FIRE, Color(1, 0.95, 0.5), W.HAZARD]
	for i in TITLE.length():
		var letter := TITLE[i]
		var advance := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var hop := -absf(sin(_time * 3.2 + i * 0.7)) * 18.0
		var at := Vector2(x, base + hop)
		var color := colors[(int(_time * 5.0) + i) % colors.size()]
		_title.draw_string_outline(font, at + Vector2(7, 9), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 26, Color(0.25, 0.04, 0.02))
		_title.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 24, Color.BLACK)
		_title.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		if i % 2 == 0:  # a hot drip
			var drip := fposmod(_time * 0.6 + i * 0.3, 1.0)
			_title.draw_circle(at + Vector2(advance * 0.45, 10 + drip * 40.0), 6.0 * (1.0 - drip), W.FIRE)
		x += advance
	for i in 14:
		var life := fposmod(_time * 0.9 + i * 0.173, 1.0)
		var from := Vector2(size.x * (0.15 + fposmod(i * 0.389, 0.7)), base - 60)
		var spark := from + Vector2(sin(i * 4.1) * 120.0, -150.0) * life + Vector2(0, life * life * 160.0)
		_title.draw_line(spark, spark - Vector2(sin(i * 4.1) * 8.0, -8.0 + life * 10.0), Color(W.BLAZE, 1.0 - life), 3.0)


## A huge cavern: jagged rock walls closing in, stalactites dripping, glowing
## crystal clusters and ore glinting in the rock, party bulbs and a caged
## skull swinging from the roof, bats flapping by, and a bubbling lava river
## along the bottom throwing up embers and lighting the cave from below.
func _draw_backdrop() -> void:
	var size := _backdrop.size
	var c := _backdrop
	# Deep dark up top, lava-lit down below.
	var shades: Array[Color] = [Color(0.04, 0.025, 0.04), Color(0.08, 0.04, 0.05), Color(0.2, 0.07, 0.04), Color(0.5, 0.14, 0.04)]
	for i in shades.size() - 1:
		var y0 := size.y * i / (shades.size() - 1)
		var y1 := size.y * (i + 1) / (shades.size() - 1) + 1
		c.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
				PackedColorArray([shades[i], shades[i], shades[i + 1], shades[i + 1]]))
	# Rock layers: the far wall, then nearer walls hugging the sides.
	_rock_layer(0.0, 0.12, Color(0.1, 0.06, 0.06), 3)
	_draw_ore_glints()
	_rock_layer(0.0, 0.2, Color(0.07, 0.04, 0.04), 11)
	_draw_crystals()
	_draw_stalactites()
	_draw_roof_party()
	_draw_bats()
	_draw_lava(size.y - 110.0)
	for i in 50:  # embers off the lava
		var life := fposmod(_time * (0.08 + (i % 7) * 0.012) + i * 0.137, 1.0)
		var x := fposmod(i * 131.0 + sin(_time + i) * 20.0, size.x)
		c.draw_circle(Vector2(x, (size.y - 90.0) * (1.0 - life)), 2.0 + i % 3,
				Color(W.FIRE.lerp(W.BLAZE, fposmod(i * 0.3, 1.0)), 0.6 * (1.0 - life)))
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))


## Seconds into the current roar (ROAR_TIME long), or -1 between roars.
func _roar_phase() -> float:
	var phase := fposmod(_time, ROAR_EVERY)
	return phase if phase < ROAR_TIME else -1.0


## Lays the worm along WORM_PATH (a smooth curve through its points,
## writhing, the head bobbing and lunging on a roar) and shakes it on a roar.
func _update_worm() -> void:
	var size := _backdrop.size
	if size.x <= 0.0:
		return
	var roar := _roar_phase()
	_worm.position = Vector2.ZERO
	if roar >= 0.0:
		var fade := 1.0 - roar / ROAR_TIME
		_worm.position = Vector2(sin(_time * 63.0) * 7.0, cos(_time * 51.0) * 5.0) * fade
	_worm.bite_radius = size.x * 0.3
	var points: Array[Vector2] = []
	for k in WORM_PATH.size():
		var at := WORM_PATH[k] * size
		if k == 0:
			at.y += sin(_time * 0.9) * size.y * 0.01 + (size.y * 0.02 * sin(roar / ROAR_TIME * PI) if roar >= 0.0 else 0.0)
		points.append(at)
	# A dense curve through the points (Catmull-Rom), then even samples along it.
	var dense: Array[Vector2] = []
	for k in points.size() - 1:
		var p0 := points[maxi(k - 1, 0)]
		var p1 := points[k]
		var p2 := points[k + 1]
		var p3 := points[mini(k + 2, points.size() - 1)]
		for step in 20:
			var t := step / 20.0
			var t2 := t * t
			var t3 := t2 * t
			dense.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	dense.append(points[-1])
	var spacing := size.x * 0.09 / WormArt.SAMPLES_PER_CELL
	var raw: Array[Vector2] = [dense[0]]
	var walked := 0.0
	var next := spacing
	for k in range(1, dense.size()):
		var a := dense[k - 1]
		var b := dense[k]
		var length := a.distance_to(b)
		while walked + length >= next and raw.size() < WormArt.points_for(WORM_SEGMENTS):
			raw.append(a.lerp(b, (next - walked) / length))
			next += spacing
		walked += length
	var tail_dir := (dense[-1] - dense[-2]).normalized()
	while raw.size() < WormArt.points_for(WORM_SEGMENTS):
		raw.append(raw[-1] + tail_dir * spacing)
	# Writhing: a slow wave sideways along the body, still at the head.
	for k in range(1, raw.size()):
		var along := (raw[mini(k + 1, raw.size() - 1)] - raw[k - 1]).normalized()
		var sway := sin(_time * 1.3 - k * 0.12) * size.x * 0.025 * minf(1.0, k / 12.0)
		raw[k] += along.orthogonal() * sway
	_worm.raw = raw
	_worm.direction = Vector2.DOWN


## Rocks and dust raining from the roof while the worm roars.
func _draw_debris() -> void:
	var roar := _roar_phase()
	if roar < 0.0:
		return
	var size := _debris.size
	for i in 26:
		var x := fposmod(i * 97.0 + i * i * 13.0, size.x)
		var fall := roar / ROAR_TIME
		var y := -20.0 + (fall * (0.7 + 0.5 * fposmod(i * 0.37, 1.0))) * size.y * 0.9
		var bit := 4.0 + (i % 4) * 3.0
		var color := Color(0.3, 0.2, 0.15, 1.0 - fall * 0.6) if i % 3 != 0 else Color(0.55, 0.45, 0.35, 0.5 * (1.0 - fall))
		_debris.draw_rect(Rect2(Vector2(x, y) - Vector2(bit, bit) / 2.0, Vector2(bit, bit)), color)


## A wall of jagged rock along both sides of the screen (inset `inset` of the
## width, reaching `depth` of it in), its edge noisy.
func _rock_layer(inset: float, depth: float, color: Color, layer_seed: int) -> void:
	var size := _backdrop.size
	var rng := RandomNumberGenerator.new()
	rng.seed = layer_seed
	for side in 2:
		var edge := PackedVector2Array()
		var x0 := 0.0 if side == 0 else size.x
		var dir := 1.0 if side == 0 else -1.0
		edge.append(Vector2(x0, 0))
		for k in 17:
			var y := size.y * k / 16.0
			var reach := size.x * (inset + depth * (0.5 + 0.5 * sin(k * 0.9 + layer_seed))) + rng.randf_range(0, 30)
			edge.append(Vector2(x0 + dir * reach, y))
		edge.append(Vector2(x0, size.y))
		_backdrop.draw_colored_polygon(edge, color)


## Ore and gems glinting in the walls (deeper, richer).
func _draw_ore_glints() -> void:
	var size := _backdrop.size
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		var left := i % 2 == 0
		var at := Vector2(rng.randf_range(8, size.x * 0.2), rng.randf_range(40, size.y - 140))
		if not left:
			at.x = size.x - at.x
		var item := GLINTS[clampi(int(at.y / size.y * GLINTS.size()), 0, GLINTS.size() - 1)]
		var r := rng.randf_range(4, 8)
		_backdrop.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]),
				Items.color(item).darkened(0.25))
		var glint := maxf(0.0, sin(_time * 2.0 + i * 1.7))
		if glint > 0.9:
			var g := (glint - 0.9) * 10.0
			_backdrop.draw_line(at + Vector2(-r * 2.0 * g, 0), at + Vector2(r * 2.0 * g, 0), Color(1, 1, 1, g), 2.0)
			_backdrop.draw_line(at + Vector2(0, -r * 2.0 * g), at + Vector2(0, r * 2.0 * g), Color(1, 1, 1, g), 2.0)


## Big crystal clusters growing out of the walls, glowing and pulsing.
func _draw_crystals() -> void:
	var size := _backdrop.size
	var spots := [[Vector2(0.03, 0.3), Color(0.3, 1.0, 0.95), 1.0], [Vector2(0.97, 0.55), Color(0.85, 0.35, 1.0), -1.0],
			[Vector2(0.05, 0.78), Color(1.0, 0.3, 0.55), 1.0], [Vector2(0.96, 0.18), Color(0.4, 1.0, 0.5), -1.0]]
	for k in spots.size():
		var at: Vector2 = spots[k][0] * size
		var color: Color = spots[k][1]
		var dir: float = spots[k][2]
		var pulse := 0.5 + 0.5 * sin(_time * 1.6 + k * 1.9)
		_backdrop.draw_circle(at, 150, Color(color, 0.05 + 0.04 * pulse))
		_backdrop.draw_circle(at, 80, Color(color, 0.08 + 0.05 * pulse))
		for i in 5:
			var angle := -0.9 + i * 0.45
			var length := 60.0 + (i % 3) * 28.0
			var axis := Vector2(cos(angle) * dir, sin(angle))
			var side := axis.orthogonal() * (9.0 + (i % 2) * 4.0)
			var tip := at + axis * length
			_backdrop.draw_colored_polygon(PackedVector2Array([at + side, tip + side * 0.6, tip + axis * 14.0, tip - side * 0.6, at - side]),
					color.darkened(0.25 + 0.1 * (i % 2)))
			_backdrop.draw_line(at + side * 0.4, tip + axis * 8.0, Color(color.lightened(0.5), 0.6 + 0.4 * pulse), 2.0)


## Stalactites along the roof, drips falling off their tips.
func _draw_stalactites() -> void:
	var size := _backdrop.size
	var rock := Color(0.09, 0.05, 0.05)
	_backdrop.draw_rect(Rect2(0, 0, size.x, 26), rock)
	for i in 14:
		var x := size.x * (i + 0.5) / 14.0 + sin(i * 3.1) * 14.0
		var length := 50.0 + fposmod(i * 37.0, 90.0)
		var half := 14.0 + fposmod(i * 11.0, 12.0)
		_backdrop.draw_colored_polygon(PackedVector2Array([Vector2(x - half, 20), Vector2(x + half, 20), Vector2(x + 2, 20 + length)]), rock)
		if i % 3 == 0:
			var fall := fposmod(_time * 0.7 + i * 0.37, 1.0)
			var drip := Vector2(x + 2, 26 + length + fall * fall * size.y * 0.6)
			_backdrop.draw_circle(drip, 3.0, Color(0.6, 0.85, 1.0, 0.7 * (1.0 - fall)))


## Party bulbs strung across the roof, blinking in a chase, and a caged
## skull swinging on a chain.
func _draw_roof_party() -> void:
	var size := _backdrop.size
	var colors: Array[Color] = [W.NEON, W.NEON_CYAN, W.HAZARD, Color(0.5, 1, 0.4), W.FIRE]
	var wire := PackedVector2Array()
	for k in 25:
		var f := k / 24.0
		wire.append(Vector2(size.x * (0.05 + f * 0.9), 40.0 + sin(f * PI * 2.0) * 34.0 + sin(_time * 1.3 + f * 4.0) * 4.0))
	_backdrop.draw_polyline(wire, Color(0.02, 0.02, 0.02), 2.0)
	for k in range(1, 24, 2):
		var on := (int(_time * 6.0) + (k >> 1)) % 3 != 0
		var color := colors[(k >> 1) % colors.size()]
		if on:
			_backdrop.draw_circle(wire[k] + Vector2(0, 7), 16, Color(color, 0.2))
		_backdrop.draw_circle(wire[k] + Vector2(0, 7), 6, color if on else color.darkened(0.7))
	var top := Vector2(size.x * 0.78, 20)
	var end := top + Vector2.from_angle(PI / 2.0 + sin(_time * 1.4) * 0.35) * 170.0
	for i in 12:
		_backdrop.draw_circle(top.lerp(end, i / 11.0), 3.5, Color(0.35, 0.33, 0.32))
	_backdrop.draw_circle(end + Vector2(0, 16), 13, Color(0.92, 0.88, 0.76))
	_backdrop.draw_rect(Rect2(end + Vector2(-7, 22), Vector2(14, 9)), Color(0.92, 0.88, 0.76))
	var eyes := 0.6 + 0.4 * sin(_time * 5.0)
	for side: float in [-1.0, 1.0]:
		_backdrop.draw_circle(end + Vector2(side * 5, 15), 4, Color(0.05, 0.02, 0.02))
		_backdrop.draw_circle(end + Vector2(side * 5, 15), 2.5, Color(1, 0.3, 0.1, eyes))
	for k in 5:
		var x := -16.0 + k * 8.0
		_backdrop.draw_line(end + Vector2(x * 0.5, 0), end + Vector2(x, 34), Color(0.4, 0.38, 0.36), 2.0)
	_backdrop.draw_arc(end + Vector2(0, 34), 16.0, 0.0, PI, 10, Color(0.4, 0.38, 0.36), 2.0)


## Bats flapping across the cave.
func _draw_bats() -> void:
	var size := _backdrop.size
	for i in 6:
		var lap := size.x + 200.0
		var x := fposmod(_time * (70.0 + i * 18.0) + i * 230.0, lap) - 100.0
		if i % 2 == 1:
			x = size.x - x
		var y := size.y * (0.12 + i * 0.07) + sin(_time * 2.0 + i) * 30.0
		var flap := sin(_time * 14.0 + i) * 9.0
		var bat := Vector2(x, y)
		var col := Color(0.02, 0.01, 0.02)
		_backdrop.draw_polyline(PackedVector2Array([bat + Vector2(-20, -flap), bat + Vector2(-9, -3), bat]), col, 4.0)
		_backdrop.draw_polyline(PackedVector2Array([bat, bat + Vector2(9, -3), bat + Vector2(20, -flap)]), col, 4.0)
		_backdrop.draw_circle(bat, 5, col)
		_backdrop.draw_circle(bat + Vector2(-2, -1), 1.2, Color(1, 0.3, 0.2))
		_backdrop.draw_circle(bat + Vector2(2, -1), 1.2, Color(1, 0.3, 0.2))


## A lava river along the bottom: glowing, rippling, bubbles popping, a
## heat glow rising off it.
func _draw_lava(top: float) -> void:
	var size := _backdrop.size
	for k in 4:
		_backdrop.draw_rect(Rect2(0, top - 60 - k * 40, size.x, 40), Color(1.0, 0.35, 0.05, 0.08 - k * 0.015))
	var surface := PackedVector2Array([Vector2(0, size.y)])
	for k in 25:
		var x := size.x * k / 24.0
		surface.append(Vector2(x, top + sin(x * 0.02 + _time * 2.0) * 6.0 + sin(x * 0.05 - _time * 3.0) * 3.0))
	surface.append(Vector2(size.x, size.y))
	_backdrop.draw_colored_polygon(surface, Color(1.0, 0.38, 0.05))
	_backdrop.draw_rect(Rect2(0, top + 24, size.x, size.y - top), Color(0.85, 0.2, 0.03))
	for k in 18:  # bright crust streaks drifting along
		var x := fposmod(k * 83.0 + _time * 30.0, size.x + 60) - 30
		var y := top + 16 + fposmod(k * 29.0, 70.0)
		_backdrop.draw_line(Vector2(x, y), Vector2(x + 26, y + 2), Color(1.0, 0.85, 0.3, 0.7), 3.0)
	for k in 7:  # bubbles swelling and popping
		var life := fposmod(_time * 0.6 + k * 0.29, 1.0)
		var at := Vector2(fposmod(k * 157.0, size.x), top + 4)
		if life < 0.8:
			_backdrop.draw_circle(at, 3.0 + life * 12.0, Color(1.0, 0.65, 0.15))
			_backdrop.draw_arc(at, 3.0 + life * 12.0, PI, TAU, 10, Color(1, 0.9, 0.5), 2.0)
		else:
			var pop := (life - 0.8) * 5.0
			for s in 5:
				var dir := Vector2.from_angle(-PI / 2.0 + (s - 2) * 0.5)
				_backdrop.draw_circle(at + dir * pop * 30.0 + Vector2(0, pop * pop * 20.0), 3.0, Color(1, 0.75, 0.2, 1.0 - pop))
	# Stalagmites standing in the lava at the edges.
	for x: float in [size.x * 0.04, size.x * 0.13, size.x * 0.88, size.x * 0.97]:
		var height := 60.0 + fposmod(x * 0.37, 70.0)
		_backdrop.draw_colored_polygon(PackedVector2Array([Vector2(x - 24, top + 20), Vector2(x + 24, top + 20), Vector2(x + 3, top - height)]),
				Color(0.08, 0.04, 0.04))


func _build() -> void:
	_backdrop = Control.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.draw.connect(_draw_backdrop)
	add_child(_backdrop)
	_worm.segments = WORM_SEGMENTS
	_worm.modulate = Color(0.86, 0.82, 0.8)  # a step back, behind the menu
	add_child(_worm)
	_debris = Control.new()
	_debris.set_anchors_preset(Control.PRESET_FULL_RECT)
	_debris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debris.draw.connect(_draw_debris)
	add_child(_debris)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 1300)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 24)
	anchor.add_child(box)

	_title = Control.new()
	_title.custom_minimum_size = Vector2(0, 230)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(_draw_title)
	box.add_child(_title)

	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override(&"panel", W.panel(W.BLOOD, Color(0.1, 0.03, 0.02)))
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tagline = Label.new()
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tagline.custom_minimum_size = Vector2(580, 0)
	_tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.add_child(W.title(_tagline, 26, W.BLAZE))
	box.add_child(banner)

	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_info, 30, Color(0.6, 1, 0.45)))

	var pick := Label.new()
	pick.text = "~ PICK YOUR RIG ~"
	pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(pick, 44, W.FIRE))

	_machines = VBoxContainer.new()
	_machines.add_theme_constant_override(&"separation", 18)
	box.add_child(_machines)

	_start = Button.new()
	_start.text = "FIRE IT UP!"
	W.action(_start, W.Role.PRIMARY)
	_start.pressed.connect(func() -> void: get_tree().change_scene_to_file(GAME_SCENE))
	box.add_child(_start)
