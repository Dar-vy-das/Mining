class_name EventDialog
extends CanvasLayer
## Modal dialog for events: title, text and option buttons. Pauses the game.
## options: Array of {"text": String, "enabled": bool = true, "callback": Callable = none}.
## The dialog closes before the chosen callback runs, so a callback may open
## another dialog or skill choice.

const INPUT_DELAY := 0.3

var _title: Label
var _body: Label
var _options: VBoxContainer
var _current: Array = []


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func is_open() -> bool:
	return visible


func open(title: String, body: String, options: Array) -> void:
	_title.text = title
	_body.text = body
	_current = options
	for child in _options.get_children():
		child.queue_free()
	for i in options.size():
		var option: Dictionary = options[i]
		var button := _make_button(option.text)
		button.set_meta(&"enabled", option.get("enabled", true))
		button.pressed.connect(choose.bind(i))
		_options.add_child(button)
	visible = true
	get_tree().paused = true
	_set_enabled(false)
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	_set_enabled(true)


## Chooses option `index` (also used by tests).
func choose(index: int) -> void:
	if not visible or index < 0 or index >= _current.size():
		return
	var option: Dictionary = _current[index]
	if not option.get("enabled", true):
		return
	close()
	var callback: Callable = option.get("callback", Callable())
	if callback.is_valid():
		callback.call()


func close() -> void:
	visible = false
	get_tree().paused = false


func _set_enabled(enabled: bool) -> void:
	for button in _options.get_children():
		if button is Button:
			button.disabled = not (enabled and button.get_meta(&"enabled", true))


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(600, 110)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override(&"font_size", 30)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.25, 0.2, 0.12) if state != &"disabled" else Color(0.15, 0.15, 0.15)
		if state == &"hover":
			box.bg_color = Color(0.35, 0.28, 0.15)
		box.border_color = Color(0.9, 0.7, 0.3) if state != &"disabled" else Color(0.35, 0.35, 0.35)
		box.set_border_width_all(4)
		box.set_corner_radius_all(18)
		box.set_content_margin_all(16)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override(&"font_disabled_color", Color(0.5, 0.5, 0.5))
	return button


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1000)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 26)
	anchor.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override(&"font_size", 56)
	_title.add_theme_color_override(&"font_color", Color(1, 0.8, 0.35))
	box.add_child(_title)

	_body = Label.new()
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(620, 0)
	_body.add_theme_font_size_override(&"font_size", 30)
	box.add_child(_body)

	_options = VBoxContainer.new()
	_options.add_theme_constant_override(&"separation", 18)
	box.add_child(_options)
