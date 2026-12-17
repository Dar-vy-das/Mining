extends CanvasLayer
## Autoload "Dev": developer console and cheats panel, for cheat builds only
## (debug builds, or exports with the custom "cheats" feature tag). In other
## builds it builds no UI, Dev.print_line() does nothing and cheats are ignored.
##
## A barely visible ">_" options button in the top-right corner (the HUD
## keeps room for it beside the depth) opens a full-screen
## window with two tabs: Cheats (shown by default) and Console
## (Dev.print_line() lines with clock times). The backtick key toggles it on desktop.
##
## Scenes register their own cheats, which disappear when the scene leaves:
##   Dev.add_cheat(self, "Refill", _refill)
##   Dev.add_cheat(self, "God mode", _toggle_god, func(): return god)  # shows ON/OFF
## A state callable returning a bool shows ON/OFF; anything else is shown as text.

const TAB_CHEATS := 0
const TAB_CONSOLE := 1
const MAX_LINES := 300
## Opacity of the corner buttons: just enough to find them.
const BUTTON_ALPHA := 0.3
const PANEL_BG := Color(0.05, 0.05, 0.07, 0.94)

var enabled := OS.is_debug_build() or OS.has_feature("cheats")

var _lines: PackedStringArray = []
var _cheats: Array[Dictionary] = []  # {owner, label, action, state}
var _window: Control
var _frame: MarginContainer
var _tabs: TabContainer
var _log: RichTextLabel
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


## Adds a line to the console, stamped with the clock time (HH:MM:SS.mmm). No-op outside cheat builds.
func print_line(text: String) -> void:
	if not enabled:
		return
	var clock := Time.get_time_string_from_system()
	var msec := int(fmod(Time.get_unix_time_from_system(), 1.0) * 1000.0)
	_lines.append("[color=#8a8f99]%s.%03d[/color]  %s" % [clock, msec, text])
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LINES)
	if is_open():
		_refresh_log()


## Registers a cheat button owned by `owner` (removed when it leaves the tree).
func add_cheat(owner: Node, label: String, action: Callable, state := Callable()) -> void:
	if not enabled:
		return
	_cheats.append({"owner": owner, "label": label, "action": action, "state": state})
	if not owner.tree_exiting.is_connected(_remove_cheats_of):
		owner.tree_exiting.connect(_remove_cheats_of.bind(owner))
	_refresh_cheats()


func is_open() -> bool:
	return enabled and _window.visible


## The open tab: TAB_CONSOLE or TAB_CHEATS.
func current_tab() -> int:
	return _tabs.current_tab if enabled else -1


## Opens the window on a tab (TAB_CONSOLE / TAB_CHEATS).
func open(tab := TAB_CHEATS) -> void:
	if not enabled:
		return
	_window.visible = true
	_tabs.current_tab = tab
	_refresh_log()
	_refresh_cheats()


func close() -> void:
	if enabled:
		_window.visible = false


func toggle() -> void:
	if is_open():
		close()
	else:
		open(_tabs.current_tab)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_QUOTELEFT:
		toggle()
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
	if not is_open():
		return
	_log.text = "\n".join(_lines)


func _refresh_cheats() -> void:
	if not is_open():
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
	corner.corner = ScreenAnchor.Corner.TOP_RIGHT
	corner.margin = Vector2(0.015, 0.015)
	corner.size = Vector2(70, 64)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	var corner_button := _make_button(">_", Color(0.15, 0.15, 0.15))
	corner_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	corner_button.add_theme_font_size_override(&"font_size", 22)
	corner_button.modulate.a = BUTTON_ALPHA
	corner_button.pressed.connect(toggle)
	corner.add_child(corner_button)

	# Full-screen window, kept clear of notches.
	_window = Control.new()
	_window.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window.visible = false
	add_child(_window)
	var bg := ColorRect.new()
	bg.color = PANEL_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window.add_child(bg)
	_frame = MarginContainer.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window.add_child(_frame)
	get_viewport().size_changed.connect(_fit_safe_area)
	_fit_safe_area()

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 12)
	_frame.add_child(box)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override(&"font_size", 30)
	_tabs.tab_changed.connect(func(_tab: int) -> void:
		_refresh_log()
		_refresh_cheats())
	box.add_child(_tabs)

	var console := VBoxContainer.new()
	console.name = "Console"
	console.add_theme_constant_override(&"separation", 12)
	_tabs.add_child(console)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override(&"normal_font_size", 22)
	console.add_child(_log)
	var clear := _make_button("Clear", Color(0.3, 0.2, 0.2))
	clear.custom_minimum_size = Vector2(0, 72)
	clear.pressed.connect(func() -> void:
		_lines.clear()
		_refresh_log())
	console.add_child(clear)

	var scroll := ScrollContainer.new()
	scroll.name = "Cheats"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	_cheat_grid = GridContainer.new()
	_cheat_grid.columns = 2
	_cheat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cheat_grid.add_theme_constant_override(&"h_separation", 12)
	_cheat_grid.add_theme_constant_override(&"v_separation", 12)
	scroll.add_child(_cheat_grid)
	_tabs.move_child(scroll, 0)  # Cheats is the first tab and the default
	_tabs.current_tab = TAB_CHEATS

	var close_button := _make_button("Close", Color(0.3, 0.2, 0.2))
	close_button.custom_minimum_size = Vector2(0, 88)
	close_button.add_theme_font_size_override(&"font_size", 30)
	close_button.pressed.connect(close)
	box.add_child(close_button)


## Pads the window to the safe area (notches, home indicator) plus a margin.
func _fit_safe_area() -> void:
	var viewport := get_viewport()
	var full := viewport.get_visible_rect()
	var safe := Device.get_safe_rect(viewport)
	var pad := 16
	_frame.add_theme_constant_override(&"margin_left", int(safe.position.x - full.position.x) + pad)
	_frame.add_theme_constant_override(&"margin_top", int(safe.position.y - full.position.y) + pad)
	_frame.add_theme_constant_override(&"margin_right", int(full.end.x - safe.end.x) + pad)
	_frame.add_theme_constant_override(&"margin_bottom", int(full.end.y - safe.end.y) + pad)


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
