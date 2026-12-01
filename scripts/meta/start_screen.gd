extends Control
## Start screen: pick a machine, see records, start a dive.

const GAME_SCENE := "res://scenes/game/game.tscn"

var _info: Label
var _machines: VBoxContainer


func _ready() -> void:
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	Profile.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_info.text = "Best depth: %d m     Runs: %d" % [Profile.best_depth, Profile.runs]
	for child in _machines.get_children():
		child.queue_free()
	var selected := Profile.selected_machine()
	for data in MachineData.load_all():
		_machines.add_child(_machine_card(data, data == selected))


func _machine_card(data: MachineData, selected: bool) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(640, 0)
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_theme_font_size_override(&"font_size", 28)
	var lines := ""
	for ability in data.abilities():
		lines += "\n• " + ability
	card.text = "%s%s\n%s%s" % [data.display_name.to_upper(), "  ✓" if selected else "", data.description, lines]
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = data.color.darkened(0.55 if selected else 0.75)
		if state == &"hover":
			box.bg_color = box.bg_color.lightened(0.08)
		box.border_color = data.color if selected else data.color.darkened(0.5)
		box.set_border_width_all(6 if selected else 2)
		box.set_corner_radius_all(22)
		box.set_content_margin_all(20)
		card.add_theme_stylebox_override(state, box)
	card.pressed.connect(func() -> void: Profile.select_machine(data.id))
	return card


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.09, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1300)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 40)
	anchor.add_child(box)

	var title := Label.new()
	title.text = "MINING"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 96)
	title.add_theme_color_override(&"font_color", Color(1, 0.75, 0.3))
	box.add_child(title)

	var hint := Label.new()
	hint.text = "Dig deep, follow the trail of artifacts —\neach one grants a skill."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override(&"font_size", 28)
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)

	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override(&"font_size", 30)
	box.add_child(_info)

	var pick := Label.new()
	pick.text = "Choose your machine"
	pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick.add_theme_font_size_override(&"font_size", 36)
	pick.add_theme_color_override(&"font_color", Color(1, 0.75, 0.3))
	box.add_child(pick)

	_machines = VBoxContainer.new()
	_machines.add_theme_constant_override(&"separation", 16)
	box.add_child(_machines)

	var start := Button.new()
	start.text = "START DIVE"
	start.custom_minimum_size = Vector2(460, 130)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override(&"font_size", 44)
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.9, 0.55, 0.1) if state != &"hover" else Color(0.9, 0.55, 0.1).lightened(0.1)
		style.set_corner_radius_all(20)
		style.set_content_margin_all(14)
		start.add_theme_stylebox_override(state, style)
	start.pressed.connect(func() -> void: get_tree().change_scene_to_file(GAME_SCENE))
	box.add_child(start)
