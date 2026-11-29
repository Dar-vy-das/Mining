extends Control
## Pre-run screen: spend banked crystals on passive machine upgrades, then dive.

const GAME_SCENE := "res://scenes/game/game.tscn"

var _info: Label
var _list: VBoxContainer


func _ready() -> void:
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	Profile.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_info.text = "Crystals: %d     Best depth: %d m" % [Profile.crystals, Profile.best_depth]
	for child in _list.get_children():
		child.queue_free()
	for id: StringName in Profile.UPGRADES:
		var def: Dictionary = Profile.UPGRADES[id]
		var level := Profile.upgrade_level(id)
		var button := Button.new()
		button.custom_minimum_size = Vector2(640, 110)
		button.add_theme_font_size_override(&"font_size", 28)
		var cost_text := "MAX" if level >= def.max else "%d crystals" % Profile.upgrade_cost(id)
		button.text = "%s  %d/%d\n%s  —  %s" % [def.name, level, def.max, def.desc, cost_text]
		button.disabled = not Profile.can_buy(id)
		button.pressed.connect(func() -> void: Profile.buy(id))
		_style(button, Color(0.25, 0.3, 0.4))
		_list.add_child(button)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.09, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1200)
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

	var hint := Label.new()
	hint.text = "Passive upgrades for your machine"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override(&"font_size", 26)
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 14)
	box.add_child(_list)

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
