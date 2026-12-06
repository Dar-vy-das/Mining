extends CanvasLayer
## Autoload "Dev": developer console and cheats panel, for cheat builds only
## (debug builds, or exports with the custom "cheats" feature tag). In other
## builds it builds no UI, Dev.print_line() does nothing and cheats are ignored.
##
## Two barely visible buttons sit in the bottom-left corner: ">_" opens the
## console (log of Dev.print_line() lines), "CHT" opens the cheats panel. The
## backtick key toggles the console on desktop.
##
## Scenes register their own cheats, which disappear when the scene leaves:
##   Dev.add_cheat(self, "Refill", _refill)
##   Dev.add_cheat(self, "God mode", _toggle_god, func(): return god)  # shows ON/OFF
## A state callable returning a bool shows ON/OFF; anything else is shown as text.

const MAX_LINES := 300
## Opacity of the corner buttons: just enough to find them.
const BUTTON_ALPHA := 0.14
const PANEL_BG := Color(0.05, 0.05, 0.07, 0.88)

var enabled := OS.is_debug_build() or OS.has_feature("cheats")

var _lines: PackedStringArray = []
var _cheats: Array[Dictionary] = []  # {owner, label, action, state}
var _console: Control
var _log: RichTextLabel
var _cheat_panel: Control
var _cheat_grid: GridContainer


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not enabled:
		return
	_build()
	print_line("%s, Godot %s, %s build" % [
		ProjectSettings.get_setting("application/config/name"),
		Engine.get_version_info().string,
		"debug" if OS.is_debug_build() else "cheats",
	])


## Adds a line to the console (timestamped). No-op outside cheat builds.
func print_line(text: String) -> void:
	if not enabled:
		return
	var secs := Time.get_ticks_msec() / 1000.0
	_lines.append("[color=#8a8f99]%7.1f[/color]  %s" % [secs, text])
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LINES)
	if _log and _console.visible:
		_refresh_log()


## Registers a cheat button owned by `owner` (removed when it leaves the tree).
func add_cheat(owner: Node, label: String, action: Callable, state := Callable()) -> void:
	if not enabled:
		return
	_cheats.append({"owner": owner, "label": label, "action": action, "state": state})
	if not owner.tree_exiting.is_connected(_remove_cheats_of):
		owner.tree_exiting.connect(_remove_cheats_of.bind(owner))
	_refresh_cheats()


func is_console_open() -> bool:
	return enabled and _console.visible


func is_cheats_open() -> bool:
	return enabled and _cheat_panel.visible


func toggle_console() -> void:
	if not enabled:
		return
	_cheat_panel.visible = false
	_console.visible = not _console.visible
	if _console.visible:
		_refresh_log()


func toggle_cheats() -> void:
	if not enabled:
		return
	_console.visible = false
	_cheat_panel.visible = not _cheat_panel.visible
	if _cheat_panel.visible:
		_refresh_cheats()


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_QUOTELEFT:
		toggle_console()
		get_viewport().set_input_as_handled()


func _remove_cheats_of(owner: Node) -> void:
	_cheats = _cheats.filter(func(c: Dictionary) -> bool: return c.owner != owner)
	_refresh_cheats()


func _run_cheat(cheat: Dictionary) -> void:
	cheat.action.call()
	print_line("[color=#ffcc55]cheat:[/color] %s%s" % [cheat.label, _state_text(cheat)])
	_refresh_cheats()


func _state_text(cheat: Dictionary) -> String:
	var state: Callable = cheat.state
	if not state.is_valid():
		return ""
	var value: Variant = state.call()
	if value is bool:
		return "  [ON]" if value else "  [OFF]"
	return "  [%s]" % str(value)


func _refresh_log() -> void:
	_log.text = "\n".join(_lines)


func _refresh_cheats() -> void:
	if _cheat_grid == null or not _cheat_panel.visible:
		return
	for child in _cheat_grid.get_children():
		_cheat_grid.remove_child(child)
		child.queue_free()
	if _cheats.is_empty():
		var none := Label.new()
		none.text = "No cheats on this screen."
		none.add_theme_font_size_override(&"font_size", 26)
		_cheat_grid.add_child(none)
		return
	for cheat in _cheats:
		var button := _make_button(cheat.label + _state_text(cheat).replace("  ", "\n"), Color(0.22, 0.24, 0.3))
		button.custom_minimum_size = Vector2(0, 84)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_run_cheat.bind(cheat))
		_cheat_grid.add_child(button)


# --- UI ----------------------------------------------------------------------

func _build() -> void:
	var corner := ScreenAnchor.new()
	corner.corner = ScreenAnchor.Corner.BOTTOM_LEFT
	corner.margin = Vector2(0.015, 0.015)
	corner.size = Vector2(150, 64)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	var buttons := HBoxContainer.new()
	buttons.set_anchors_preset(Control.PRESET_FULL_RECT)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_theme_constant_override(&"separation", 8)
	buttons.modulate.a = BUTTON_ALPHA
	corner.add_child(buttons)
	for spec in [[">_", toggle_console], ["CHT", toggle_cheats]]:
		var button := _make_button(spec[0], Color(0.15, 0.15, 0.15))
		button.custom_minimum_size = Vector2(70, 64)
		button.add_theme_font_size_override(&"font_size", 22)
		button.pressed.connect(spec[1])
		buttons.add_child(button)

	_console = _make_panel("CONSOLE", Vector2(680, 640))
	var console_box: VBoxContainer = _console.get_meta(&"box")
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override(&"normal_font_size", 20)
	console_box.add_child(_log)
	var clear := _make_button("Clear", Color(0.3, 0.2, 0.2))
	clear.custom_minimum_size = Vector2(0, 64)
	clear.pressed.connect(func() -> void:
		_lines.clear()
		_refresh_log())
	console_box.add_child(clear)

	_cheat_panel = _make_panel("CHEATS", Vector2(680, 900))
	var cheat_box: VBoxContainer = _cheat_panel.get_meta(&"box")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cheat_box.add_child(scroll)
	_cheat_grid = GridContainer.new()
	_cheat_grid.columns = 2
	_cheat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cheat_grid.add_theme_constant_override(&"h_separation", 10)
	_cheat_grid.add_theme_constant_override(&"v_separation", 10)
	scroll.add_child(_cheat_grid)


## A hidden panel above the corner buttons with a title bar and close button.
## Its content VBoxContainer is stored in meta "box".
func _make_panel(title: String, panel_size: Vector2) -> Control:
	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.BOTTOM
	anchor.margin = Vector2(0.0, 0.12)
	anchor.size = panel_size
	anchor.visible = false
	add_child(anchor)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = Color(1, 1, 1, 0.15)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override(&"panel", style)
	anchor.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 12)
	panel.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", 30)
	label.add_theme_color_override(&"font_color", Color(0.75, 0.8, 0.9))
	header.add_child(label)
	var close := _make_button("X", Color(0.3, 0.2, 0.2))
	close.custom_minimum_size = Vector2(64, 56)
	close.pressed.connect(func() -> void: anchor.visible = false)
	header.add_child(close)
	anchor.set_meta(&"box", box)
	return anchor


func _make_button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 24)
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color
		if state == &"hover":
			box.bg_color = color.lightened(0.15)
		elif state == &"pressed":
			box.bg_color = color.darkened(0.25)
		box.set_corner_radius_all(10)
		box.set_content_margin_all(8)
		button.add_theme_stylebox_override(state, box)
	return button
