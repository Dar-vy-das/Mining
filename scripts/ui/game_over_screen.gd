class_name GameOverScreen
extends CanvasLayer
## Shown when the run ends: reason, stats and a restart button.

signal restart_requested
signal workshop_requested

var _reason: Label
var _stats: Label
var _restart: Button
var _workshop: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func show_result(reason: String, skill_count: int) -> void:
	_reason.text = reason
	var minutes := int(Run.elapsed) / 60
	var seconds := int(Run.elapsed) % 60
	_stats.text = "Max depth: %d m\nLevel: %d\nSkills: %d\nTime: %d:%02d\nMoney earned: $%d\n\nArtifacts found: %d" % [
		Run.max_depth, Run.level, skill_count, minutes, seconds, Run.money_earned, Run.artifacts]
	visible = true
	_restart.disabled = true
	_workshop.disabled = true
	await get_tree().create_timer(0.6, true).timeout
	_restart.disabled = false
	_workshop.disabled = false


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.02, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(600, 980)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 30)
	anchor.add_child(box)

	var title := Label.new()
	title.text = "RUN OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 72)
	title.add_theme_color_override(&"font_color", Color(1, 0.35, 0.25))
	box.add_child(title)

	_reason = Label.new()
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason.add_theme_font_size_override(&"font_size", 36)
	box.add_child(_reason)

	_stats = Label.new()
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats.add_theme_font_size_override(&"font_size", 32)
	box.add_child(_stats)

	_restart = Button.new()
	_restart.text = "DIG AGAIN"
	_restart.custom_minimum_size = Vector2(420, 120)
	_restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_restart.add_theme_font_size_override(&"font_size", 40)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.9, 0.55, 0.1)
	style.set_corner_radius_all(24)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		_restart.add_theme_stylebox_override(state, style)
	_restart.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(_restart)

	_workshop = Button.new()
	_workshop.text = "WORKSHOP"
	_workshop.custom_minimum_size = Vector2(420, 100)
	_workshop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_workshop.add_theme_font_size_override(&"font_size", 34)
	var style2 := StyleBoxFlat.new()
	style2.bg_color = Color(0.25, 0.3, 0.4)
	style2.set_corner_radius_all(24)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		_workshop.add_theme_stylebox_override(state, style2)
	_workshop.pressed.connect(func() -> void: workshop_requested.emit())
	box.add_child(_workshop)
