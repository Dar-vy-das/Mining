extends Control
## Pre-run screen: spend artifacts on relics (permanent machine upgrades), then dive.

const GAME_SCENE := "res://scenes/game/game.tscn"
const ARTIFACT_COLOR := Color(1, 0.8, 0.3)

var _info: Label
var _list: VBoxContainer


func _ready() -> void:
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	Profile.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_info.text = "◆ %d artifacts     Best: %d m" % [Profile.artifacts, Profile.best_depth]
	for child in _list.get_children():
		child.queue_free()
	_add_section("Relics", "Permanent upgrades paid with artifacts found deep in the mine", ARTIFACT_COLOR)
	for id: StringName in Profile.UPGRADES:
		_add_upgrade(id, Color(0.42, 0.3, 0.12))


func _add_section(title: String, hint: String, color: Color) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override(&"font_size", 36)
	label.add_theme_color_override(&"font_color", color)
	_list.add_child(label)
	var sub := Label.new()
	sub.text = hint
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override(&"font_size", 24)
	sub.modulate = Color(1, 1, 1, 0.7)
	_list.add_child(sub)


func _add_upgrade(id: StringName, color: Color) -> void:
	var def: Dictionary = Profile.UPGRADES[id]
	var level := Profile.upgrade_level(id)
	var button := Button.new()
	button.custom_minimum_size = Vector2(620, 100)
	button.add_theme_font_size_override(&"font_size", 28)
	var cost_text := "MAX" if level >= def.max else "◆ %d" % Profile.upgrade_cost(id)
	button.text = "%s  %d/%d\n%s  —  %s" % [def.name, level, def.max, def.desc, cost_text]
	button.disabled = not Profile.can_buy(id)
	button.pressed.connect(func() -> void: Profile.buy(id))
	_style(button, color)
	_list.add_child(button)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.09, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1320)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 24)
	anchor.add_child(box)

	var title := Label.new()
	title.text = "WORKSHOP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 72)
	title.add_theme_color_override(&"font_color", Color(1, 0.75, 0.3))
	box.add_child(title)

	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override(&"font_size", 30)
	box.add_child(_info)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 14)
	scroll.add_child(_list)

	var start := Button.new()
	start.text = "START DIVE"
	start.custom_minimum_size = Vector2(460, 130)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override(&"font_size", 44)
	_style(start, Color(0.9, 0.55, 0.1))
	start.pressed.connect(func() -> void: get_tree().change_scene_to_file(GAME_SCENE))
	box.add_child(start)


func _style(button: Button, color: Color) -> void:
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color if state != &"disabled" else color.darkened(0.6)
		if state == &"hover":
			box.bg_color = color.lightened(0.1)
		box.set_corner_radius_all(20)
		box.set_content_margin_all(14)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override(&"font_disabled_color", Color(0.55, 0.55, 0.55))
