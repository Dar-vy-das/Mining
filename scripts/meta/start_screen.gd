extends Control
## Start screen: records and the button to start a dive.

const GAME_SCENE := "res://scenes/game/game.tscn"

var _info: Label


func _ready() -> void:
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	Profile.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_info.text = "Best depth: %d m\nRuns: %d" % [Profile.best_depth, Profile.runs]


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.09, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1000)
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
	_info.add_theme_font_size_override(&"font_size", 34)
	box.add_child(_info)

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
