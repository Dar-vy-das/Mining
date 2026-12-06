extends Control
## Start screen: pick a machine, see records, start a dive. Wasteland styled:
## a burning sunset over dunes and wrecks behind scrap-panel machine cards.

const GAME_SCENE := "res://scenes/game/game.tscn"
const W := preload("res://scripts/ui/wasteland.gd")

var _info: Label
var _machines: VBoxContainer
var _backdrop: Control
var _title: Label
var _time := 0.0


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
	var selected := Profile.selected_machine()
	for data in MachineData.load_all():
		_machines.add_child(_machine_card(data, data == selected))


func _process(delta: float) -> void:
	_time += delta
	_backdrop.queue_redraw()
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = -0.04 + sin(_time * 1.7) * 0.012


func _machine_card(data: MachineData, selected: bool) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(640, 0)
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lines := ""
	for ability in data.abilities():
		lines += "\n• " + ability
	card.text = "%s%s\n%s%s" % [data.display_name.to_upper(), "  ✓" if selected else "", data.description, lines]
	W.button(card, data.color.darkened(0.55 if selected else 0.78), 28)
	card.add_theme_font_override(&"font", W.body_font())
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box: StyleBoxFlat = card.get_theme_stylebox(state)
		box.border_color = data.color if selected else data.color.darkened(0.55)
		box.set_content_margin_all(20)
	card.pressed.connect(func() -> void: Profile.select_machine(data.id))
	return card


## Sunset sky, a huge sun, dune silhouettes with wrecks and drifting dust.
func _draw_backdrop() -> void:
	var size := _backdrop.size
	var sky: Array[Color] = [Color(0.12, 0.03, 0.05), Color(0.4, 0.07, 0.06), Color(0.78, 0.22, 0.06),
			Color(0.98, 0.5, 0.12), Color(1.0, 0.75, 0.35)]
	var horizon := size.y * 0.46
	for i in sky.size() - 1:  # smooth vertical gradient
		var y0 := horizon * i / (sky.size() - 1)
		var y1 := horizon * (i + 1) / (sky.size() - 1) + 1
		_backdrop.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
				PackedColorArray([sky[i], sky[i], sky[i + 1], sky[i + 1]]))
	var sun := Vector2(size.x * 0.5, horizon - 10)
	_backdrop.draw_circle(sun, 260, Color(1, 0.8, 0.4, 0.18))
	_backdrop.draw_circle(sun, 190, Color(1, 0.82, 0.4))
	for k in 5:  # sun stripes
		var y := sun.y - 10 - k * 34
		_backdrop.draw_rect(Rect2(sun.x - 200, y, 400, 12 - k * 2), Color(0.98, 0.55, 0.15))
	# Far and near dunes, with wrecks on the ridge.
	var far := PackedVector2Array([Vector2(0, size.y)])
	var near := PackedVector2Array([Vector2(0, size.y)])
	for i in 25:
		var x := size.x * i / 24.0
		far.append(Vector2(x, horizon - 20 + sin(i * 0.9) * 25 + sin(i * 2.3) * 8))
		near.append(Vector2(x, horizon + 90 + sin(i * 0.5 + 1.0) * 45))
	far.append(Vector2(size.x, size.y))
	near.append(Vector2(size.x, size.y))
	_backdrop.draw_colored_polygon(far, Color(0.35, 0.12, 0.06))
	_backdrop.draw_colored_polygon(near, Color(0.16, 0.07, 0.04))
	_draw_wreck(Vector2(size.x * 0.12, horizon + 70), 1.0)
	_draw_wreck(Vector2(size.x * 0.85, horizon + 40), -0.8)
	# Dust blowing across.
	for i in 40:
		var x := fposmod(i * 97.0 + _time * (60.0 + i % 5 * 25.0), size.x + 40) - 20
		var y := fposmod(i * 151.0, size.y)
		_backdrop.draw_rect(Rect2(x, y, 3 + i % 3, 2), Color(W.SAND, 0.25))
	_backdrop.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))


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
	anchor.size = Vector2(640, 1300)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 34)
	anchor.add_child(box)

	_title = Label.new()
	_title.text = "MINING"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 120, W.BLAZE))

	var hint := Label.new()
	hint.text = "THE SURFACE IS DEAD. THE LOOT IS DOWN.\nDIG FOR RELICS. OUTRUN THE WORM."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.text(hint, 26, W.SAND))

	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.text(_info, 30, W.BLAZE))

	var pick := Label.new()
	pick.text = "PICK YOUR RIG"
	pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(pick, 44, W.FIRE))

	_machines = VBoxContainer.new()
	_machines.add_theme_constant_override(&"separation", 18)
	box.add_child(_machines)

	var start := Button.new()
	start.text = "FIRE IT UP"
	start.custom_minimum_size = Vector2(480, 130)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(start, W.FIRE.darkened(0.15), 48)
	start.pressed.connect(func() -> void: get_tree().change_scene_to_file(GAME_SCENE))
	box.add_child(start)
