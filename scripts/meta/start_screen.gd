extends Control
## Start screen: pick a machine, see records, start a dive. Loud on purpose:
## a burning sunset with lightning and embers, the giant worm bursting out of
## the dunes and diving back, and below the horizon a cutaway of the ground,
## ore and gems glinting in the strata. The title is drawn letter by letter,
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
]
## Strata of the cutaway (top to bottom) and what glints in them, shallow to deep.
const STRATA: Array[Color] = [Color(0.3, 0.17, 0.08), Color(0.24, 0.14, 0.08), Color(0.19, 0.12, 0.09), Color(0.13, 0.09, 0.08)]
const GLINTS: Array[StringName] = [&"copper", &"quartz", &"iron", &"topaz", &"silver", &"amethyst", &"gold", &"emerald", &"ruby", &"diamond"]

var _info: Label
var _machines: VBoxContainer
var _backdrop: Control
var _title: Control
var _tagline: Label
var _start: Button
var _time := 0.0
var _flash := 0.0
var _next_flash := 2.5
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
	# Lightning now and then: a white flash fading fast.
	_flash = maxf(0.0, _flash - delta * 3.0)
	if _time >= _next_flash:
		_flash = 1.0
		_next_flash = _time + randf_range(2.5, 6.0)
	_backdrop.queue_redraw()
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
		var shake := Vector2(randf_range(-2, 2), randf_range(-2, 2)) if _flash > 0.4 else Vector2.ZERO
		var at := Vector2(x, base + hop) + shake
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


## Burning sky with lightning and vultures, a huge striped sun, the worm
## arching out of the dunes, burning wrecks, and a cutaway of the ground
## full of ore below.
func _draw_backdrop() -> void:
	var size := _backdrop.size
	var sky: Array[Color] = [Color(0.12, 0.03, 0.05), Color(0.4, 0.07, 0.06), Color(0.78, 0.22, 0.06),
			Color(0.98, 0.5, 0.12), Color(1.0, 0.75, 0.35)]
	var horizon := size.y * 0.42
	for i in sky.size() - 1:
		var y0 := horizon * i / (sky.size() - 1)
		var y1 := horizon * (i + 1) / (sky.size() - 1) + 1
		_backdrop.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
				PackedColorArray([sky[i], sky[i], sky[i + 1], sky[i + 1]]))
	if _flash > 0.0:
		var bolt := PackedVector2Array([Vector2(size.x * 0.78, 0)])
		var rng := RandomNumberGenerator.new()
		rng.seed = int(_next_flash * 100.0)
		for k in 7:
			bolt.append(bolt[-1] + Vector2(rng.randf_range(-40, 40), horizon / 8.0))
		_backdrop.draw_polyline(bolt, Color(0.7, 0.8, 1.0, _flash * 0.5), 14.0)
		_backdrop.draw_polyline(bolt, Color(1, 1, 0.9, _flash), 5.0)
	var sun := Vector2(size.x * 0.5, horizon - 10)
	_backdrop.draw_circle(sun, 280 + sin(_time) * 10.0, Color(1, 0.8, 0.4, 0.16))
	_backdrop.draw_circle(sun, 200, Color(1, 0.82, 0.4))
	for k in 6:
		var y := sun.y - 10 - k * 32 + fposmod(_time * 12.0, 32.0)
		_backdrop.draw_rect(Rect2(sun.x - 210, y, 420, 12 - k * 1.6), Color(0.98, 0.55, 0.15))
	for i in 3:  # vultures circling
		var a := _time * 0.4 + i * TAU / 3.0
		var bird := Vector2(size.x * 0.3 + cos(a) * 140.0, horizon * 0.35 + sin(a) * 40.0)
		var flap := sin(_time * 6.0 + i) * 6.0
		_backdrop.draw_polyline(PackedVector2Array([bird + Vector2(-16, -flap), bird, bird + Vector2(16, -flap)]), Color(0.08, 0.03, 0.03), 3.0)
	var far := PackedVector2Array([Vector2(0, size.y)])
	for i in 25:
		far.append(Vector2(size.x * i / 24.0, horizon - 20 + sin(i * 0.9) * 25 + sin(i * 2.3) * 8))
	far.append(Vector2(size.x, size.y))
	_backdrop.draw_colored_polygon(far, Color(0.35, 0.12, 0.06))
	_draw_wreck(Vector2(size.x * 0.1, horizon + 8), 0.9)
	_draw_wreck(Vector2(size.x * 0.92, horizon - 6), -0.7)
	_draw_cutaway(horizon + 50.0)
	_draw_chase(size.y - 80.0)
	for i in 50:  # embers rising
		var life := fposmod(_time * (0.08 + (i % 7) * 0.012) + i * 0.137, 1.0)
		var x := fposmod(i * 131.0 + sin(_time + i) * 20.0, size.x)
		_backdrop.draw_circle(Vector2(x, size.y * (1.0 - life)), 2.0 + i % 3,
				Color(W.FIRE.lerp(W.BLAZE, fposmod(i * 0.3, 1.0)), 0.6 * (1.0 - life)))
	for i in 40:  # dust blowing across
		var x := fposmod(i * 97.0 + _time * (60.0 + i % 5 * 25.0), size.x + 40) - 20
		_backdrop.draw_rect(Rect2(x, fposmod(i * 151.0, size.y), 3 + i % 3, 2), Color(W.SAND, 0.25))
	_backdrop.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.3))
	if _flash > 0.0:
		_backdrop.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _flash * 0.25))


## A tunnel along the bottom: a little rig races through it, drill
## spinning and exhaust burning, the worm right behind it, jaws snapping;
## both loop across the screen.
func _draw_chase(y: float) -> void:
	var width := _backdrop.size.x
	_backdrop.draw_rect(Rect2(0, y - 34, width, 68), Color(0.05, 0.03, 0.02))
	_backdrop.draw_line(Vector2(0, y - 34), Vector2(width, y - 34), Color(0.4, 0.22, 0.1), 3)
	_backdrop.draw_line(Vector2(0, y + 34), Vector2(width, y + 34), Color(0.4, 0.22, 0.1), 3)
	var lap := width + 520.0
	var car_x := fposmod(_time * 150.0, lap) - 60.0
	# The worm: segments trailing behind on a wave, spikes, glowing eye, jaws.
	var body := Color(0.55, 0.22, 0.16)
	for k in range(14, -1, -1):
		var x := car_x - 90.0 - k * 22.0
		var at := Vector2(x, y + sin(x * 0.03 - _time * 2.0) * 6.0)
		var r := 22.0 - k * 0.6
		_backdrop.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, -r + 2), at + Vector2(6, -r + 2), at + Vector2(0, -r - 10)]),
				Color(0.92, 0.86, 0.72))
		_backdrop.draw_circle(at, r + 2.0, Color(0.12, 0.04, 0.03))
		_backdrop.draw_circle(at, r, body.darkened(0.18 * (k % 2)))
	var head := Vector2(car_x - 80.0, y + sin((car_x - 80.0) * 0.03 - _time * 2.0) * 6.0)
	var gape := 0.5 + 0.4 * sin(_time * 9.0)
	for side: float in [-1.0, 1.0]:
		_backdrop.draw_colored_polygon(PackedVector2Array([head, head + Vector2(40, -side * 22 * gape - 2), head + Vector2(30, 0)]), body.lightened(0.12))
		for t in 3:
			var tooth := head + Vector2(12 + t * 8, -side * (4 + t * 5) * gape)
			_backdrop.draw_colored_polygon(PackedVector2Array([tooth, tooth + Vector2(5, 0), tooth + Vector2(2, side * 8)]), Color(0.98, 0.94, 0.8))
	_backdrop.draw_circle(head + Vector2(0, -10), 5, W.FIRE)
	_backdrop.draw_circle(head + Vector2(0, -10), 2.5, Color(1, 1, 0.7))
	# The rig: armour, stripe, cab, wheels, drill, fire from the stacks.
	var car := Vector2(car_x, y + 6 + sin(_time * 30.0) * 1.0)
	W.flame(_backdrop, car + Vector2(-18, -26), 8.0, 16.0, _time, 2.0)
	_backdrop.draw_rect(Rect2(car + Vector2(-26, -20), Vector2(52, 22)), Color(0.3, 0.27, 0.24))
	_backdrop.draw_rect(Rect2(car + Vector2(-26, -13), Vector2(52, 5)), Profile.selected_machine().color)
	_backdrop.draw_rect(Rect2(car + Vector2(-22, -32), Vector2(20, 12)), Color(0.17, 0.15, 0.13))
	_backdrop.draw_rect(Rect2(car + Vector2(-19, -29), Vector2(14, 4)), Color(0.95, 0.55, 0.15))
	for wx: float in [-14.0, 14.0]:
		_backdrop.draw_circle(car + Vector2(wx, 4), 10, Color(0.09, 0.09, 0.09))
		_backdrop.draw_circle(car + Vector2(wx, 4), 4, W.CHROME.darkened(0.3))
	var spin := fposmod(_time * 10.0, 1.0)
	_backdrop.draw_colored_polygon(PackedVector2Array([car + Vector2(26, -18), car + Vector2(26, 0), car + Vector2(48, -9)]), W.CHROME)
	_backdrop.draw_line(car + Vector2(30 + spin * 12.0, -15 + spin * 5.0), car + Vector2(30 + spin * 12.0, -3 - spin * 5.0), W.CHROME.darkened(0.4), 2)
	for i in 6:  # rock chips off the drill
		var life := fposmod(_time * 3.0 + i * 0.17, 1.0)
		var chip := car + Vector2(48, -9) + Vector2(-life * 30.0, (i - 2.5) * 6.0 * life + life * life * 20.0)
		_backdrop.draw_rect(Rect2(chip, Vector2(4, 4)), Color(0.55, 0.35, 0.15, 1.0 - life))


## Cutaway of the ground below the dunes: strata bands, ore and gems (deeper,
## richer) glinting in them, and old bones.
func _draw_cutaway(top: float) -> void:
	var size := _backdrop.size
	var band := (size.y - top) / STRATA.size()
	for i in STRATA.size():
		var y := top + i * band
		var edge := PackedVector2Array([Vector2(0, size.y)])
		for k in 13:
			edge.append(Vector2(size.x * k / 12.0, y + sin(k * 1.3 + i) * 12.0))
		edge.append(Vector2(size.x, size.y))
		_backdrop.draw_colored_polygon(edge, STRATA[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 46:
		var at := Vector2(rng.randf_range(10, size.x - 10), rng.randf_range(top + 30, size.y - 10))
		var item := GLINTS[clampi(int((at.y - top) / (size.y - top) * GLINTS.size()), 0, GLINTS.size() - 1)]
		var r := rng.randf_range(5, 10)
		_backdrop.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]),
				Items.color(item).darkened(0.2))
		var glint := maxf(0.0, sin(_time * 2.0 + i * 1.7))
		if glint > 0.9:
			var g := (glint - 0.9) * 10.0
			_backdrop.draw_line(at + Vector2(-r * 2.0 * g, 0), at + Vector2(r * 2.0 * g, 0), Color(1, 1, 1, g), 2.0)
			_backdrop.draw_line(at + Vector2(0, -r * 2.0 * g), at + Vector2(0, r * 2.0 * g), Color(1, 1, 1, g), 2.0)
	var bone := Color(0.85, 0.8, 0.68, 0.7)
	for i in 5:
		var at := Vector2(rng.randf_range(20, size.x - 20), rng.randf_range(top + 60, size.y - 20))
		_backdrop.draw_line(at, at + Vector2(22, 6), bone, 4)
		_backdrop.draw_circle(at, 4, bone)
		_backdrop.draw_circle(at + Vector2(22, 6), 4, bone)


func _draw_wreck(at: Vector2, scale: float) -> void:
	var s := absf(scale)
	var d := signf(scale)
	var col := Color(0.08, 0.04, 0.03)
	_backdrop.draw_colored_polygon(PackedVector2Array([at + Vector2(-60 * d, 0) * s, at + Vector2(-50 * d, -30) * s,
			at + Vector2(10 * d, -34) * s, at + Vector2(30 * d, -60) * s, at + Vector2(60 * d, -55) * s,
			at + Vector2(70 * d, 0) * s]), col)
	_backdrop.draw_circle(at + Vector2(-35 * d, 0) * s, 18 * s, col)
	_backdrop.draw_circle(at + Vector2(45 * d, 4) * s, 18 * s, col)
	_backdrop.draw_line(at + Vector2(40 * d, -58) * s, at + Vector2(55 * d, -100) * s, col, 5 * s)
	W.flame(_backdrop, at + Vector2(55 * d, -100) * s, 14 * s, 34 * s, _time, at.x)


func _build() -> void:
	_backdrop = Control.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.draw.connect(_draw_backdrop)
	add_child(_backdrop)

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
	_start.custom_minimum_size = Vector2(500, 130)
	_start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_start, W.FIRE.darkened(0.1), 54)
	_start.pressed.connect(func() -> void: get_tree().change_scene_to_file(GAME_SCENE))
	box.add_child(_start)
