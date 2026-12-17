extends CanvasLayer
## In-game HUD. Left: hull and fuel gauges, and under them a column of the
## artifacts found this run (in the order found, wrapping into a new column
## when full; tap one to see what it does). Top right: depth beside the
## options button (a scrap gear; it does nothing yet, `options_pressed`),
## money, and the path-part counter tags. Bottom right: the cargo hopper (a
## hopper filling with what's carried and load / hold, red when full; tap it
## to see the load). The worm's distance and ticks aren't shown. Popups (HudPopup) pause the game. An empty tank shows
## OUT OF FUEL with the seconds left before the run ends.
## Wasteland styled, over a dusty, scorched vignette.

## Hull and fuel gauges flash LOW! under this share.
const LOW_GAUGE := 0.25
const W := preload("res://scripts/ui/wasteland.gd")

## The options button was tapped (no options screen yet).
signal options_pressed

var _player: Player

@onready var _depth_label: Label = %DepthLabel
@onready var _hull_bar: StatBar = %HullBar
@onready var _fuel_bar: StatBar = %FuelBar
@onready var _money_label: Label = %MoneyLabel
@onready var _relics: VFlowContainer = %Relics
@onready var _right: VBoxContainer = %Right
var _cargo := CargoGauge.new()
var _popup := HudPopup.new()
var _stall_label := Label.new()
## Path-part counters (Player.buffs), under the cargo hopper.
var _buffs := VBoxContainer.new()
var _buff_text := ""
var _gauges: Array[Control] = []
var _options := Button.new()
var _gear_spin := 0.0


func _ready() -> void:
	_add_vignette()
	W.title(_depth_label, 48, W.SAND)
	W.title(_money_label, 34, Color(0.6, 1, 0.45))
	var cargo_anchor := ScreenAnchor.new()
	cargo_anchor.corner = ScreenAnchor.Corner.BOTTOM_RIGHT
	cargo_anchor.margin = Vector2(0.03, 0.03)
	cargo_anchor.size = Vector2(210, 62)
	cargo_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cargo_anchor)
	_cargo.set_anchors_preset(Control.PRESET_FULL_RECT)
	cargo_anchor.add_child(_cargo)
	_build_options()
	_cargo.pressed.connect(open_cargo)
	add_child(_popup)
	W.title(_stall_label, 54, W.BLOOD.lightened(0.3))
	_stall_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stall_label.set_anchors_preset(Control.PRESET_CENTER)
	_stall_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stall_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_stall_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stall_label.visible = false
	add_child(_stall_label)
	for bar: StatBar in [_hull_bar, _fuel_bar]:
		bar.background_color = Color(W.OIL, 0.8)
		bar.text_color = W.SAND.lightened(0.3)
		bar.corner_radius = 2
		_gauge_frame(bar)
	_hull_bar.fill_color = W.BLOOD.lightened(0.1)
	_fuel_bar.fill_color = W.FIRE
	_depth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_buffs.add_theme_constant_override(&"separation", 6)
	_buffs.size_flags_horizontal = Control.SIZE_SHRINK_END
	_buffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(_buffs)


## The options button: a riveted scrap gear beside the depth (no options
## screen yet: it only emits options_pressed and gives the gear a turn).
func _build_options() -> void:
	_options.custom_minimum_size = Vector2(64, 64)
	_options.focus_mode = Control.FOCUS_NONE
	_options.flat = true
	_options.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_options.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_options.pressed.connect(func() -> void:
		_gear_spin += PI / 4.0
		options_pressed.emit())
	_options.draw.connect(_draw_gear)
	_depth_label.get_parent().add_child(_options)


func _draw_gear() -> void:
	var c := _options.size / 2.0
	var spin := _gear_spin
	_options.draw_circle(c, 31, Color(W.OIL, 0.75))
	var teeth := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0 + spin
		var r := 24.0 if k % 2 == 0 else 18.0
		teeth.append(c + Vector2.from_angle(a - 0.12) * r)
		teeth.append(c + Vector2.from_angle(a + 0.12) * r)
	_options.draw_colored_polygon(teeth, W.SAND.darkened(0.15))
	teeth.append(teeth[0])
	_options.draw_polyline(teeth, Color.BLACK, 3.0)
	_options.draw_circle(c, 9, Color(W.OIL, 1.0))
	_options.draw_arc(c, 13, 0, TAU, 20, W.RUST_DARK, 3.0)
	_options.draw_arc(c, 31, 0, TAU, 32, W.RUST, 3.0)
	for k in 4:
		W.rivet(_options, c + Vector2.from_angle(TAU * k / 4.0 + PI / 4.0 + spin) * 16.0, 2.2)


## Scrap-gauge look over a bar: welded segment lines, a gloss streak, a
## riveted rusty frame, and a red flashing LOW! under LOW_GAUGE.
func _gauge_frame(bar: StatBar) -> void:
	var frame := Control.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(func() -> void:
		var size := frame.size
		var ratio := clampf(bar.value / bar.max_value, 0.0, 1.0) if bar.max_value > 0.0 else 0.0
		for i in range(1, 10):
			var x := size.x * i / 10.0
			frame.draw_line(Vector2(x, 3), Vector2(x, size.y - 3), Color(0, 0, 0, 0.35), 2.0)
		frame.draw_rect(Rect2(3, 3, size.x * ratio - 6, size.y * 0.22), Color(1, 1, 1, 0.13))
		if ratio < LOW_GAUGE and ratio > 0.0:
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 110.0)
			frame.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.1, 0.05, 0.25 * pulse))
			frame.draw_string(W.title_font(), Vector2(size.x - 70, size.y * 0.75), "LOW!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.3, pulse))
		frame.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK, false, 5.0)
		frame.draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), W.RUST_DARK, false, 2.0)
		for corner: Vector2 in [Vector2(7, 7), Vector2(size.x - 7, 7), Vector2(7, size.y - 7), Vector2(size.x - 7, size.y - 7)]:
			W.rivet(frame, corner, 3.5))
	bar.add_child(frame)
	_gauges.append(frame)


## Dusty orange haze darkening the screen edges, under the HUD.
func _add_vignette() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.4, 0.2, 0.05, 0.0))
	gradient.set_color(1, Color(0.2, 0.05, 0.01, 0.85))
	gradient.add_point(0.45, Color(0.4, 0.15, 0.03, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.05, 0.5)
	texture.width = 128
	texture.height = 256
	var vignette := TextureRect.new()
	vignette.texture = texture
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)
	move_child(vignette, 0)


func bind(player: Player, artifacts: ArtifactManager) -> void:
	_player = player
	player.hull_changed.connect(_on_hull_changed)
	player.fuel_changed.connect(_on_fuel_changed)
	Run.money_changed.connect(_on_money_changed)
	artifacts.found.connect(_add_relic)
	_on_money_changed(Run.money)
	for data in artifacts.owned:
		_add_relic(data)
	_on_hull_changed(player.hull, player.max_hull())
	_on_fuel_changed(player.fuel, player.max_fuel())
	_fuel_bar.visible = player.uses_fuel
	_process(0.0)  # fill depth before the first frame


func _process(_delta: float) -> void:
	if _player == null:
		return
	_depth_label.text = "%d m" % Run.depth
	_cargo.hold = int(_player.stats.get_value(&"cargo"))
	_cargo.carried = _player.cargo_load()
	_cargo.items = Run.inventory
	_stall_label.visible = _player.is_stalled() and not _player.is_dead
	if _stall_label.visible:
		var left := ceili(Player.STALL_TIME - _player.stall_time)
		_stall_label.text = "OUT OF FUEL\nENGINE DEAD... %d" % left
		_stall_label.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)
	for gauge in _gauges:
		gauge.queue_redraw()
	_options.queue_redraw()
	_update_buffs()


func _on_hull_changed(hull: float, max_hull: float) -> void:
	_hull_bar.max_value = max_hull
	_hull_bar.value = hull


func _on_fuel_changed(fuel: float, max_fuel: float) -> void:
	_fuel_bar.max_value = max_fuel
	_fuel_bar.value = fuel


func _on_money_changed(money: int) -> void:
	_money_label.text = "$%d" % money


## Rebuilds the counter tags when a counter changed: one framed label each
## (right-aligned under the cargo hopper).
func _update_buffs() -> void:
	var list := _player.buffs()
	var text := str(list)
	if text == _buff_text:
		return
	_buff_text = text
	for child in _buffs.get_children():
		child.queue_free()
	for buff in list:
		var tag := PanelContainer.new()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(W.OIL, 0.85)
		box.border_color = buff.color
		box.set_border_width_all(2)
		box.set_content_margin_all(6)
		tag.add_theme_stylebox_override(&"panel", box)
		tag.size_flags_horizontal = Control.SIZE_SHRINK_END
		var label := W.title(Label.new(), 22, buff.color)
		label.text = buff.text
		label.name = String(buff.id)
		tag.add_child(label)
		_buffs.add_child(tag)


## The counter tags' texts now (tests).
func buff_texts() -> Array[String]:
	var texts: Array[String] = []
	for buff in _player.buffs():
		texts.append(buff.text)
	return texts


## Number of artifact icons on the shelf.
func relic_count() -> int:
	return _relics.get_child_count()


## The options button (tests).
func options_button() -> Button:
	return _options


## Opens the cargo card (HudPopup.show_cargo).
func open_cargo() -> void:
	_popup.show_cargo(_player)


## Opens the card of the artifact at `index` on the shelf.
func open_relic(index: int) -> void:
	if index >= 0 and index < _relics.get_child_count():
		_popup.show_relic((_relics.get_child(index) as ArtifactIcon).data)


func popup() -> HudPopup:
	return _popup


func _add_relic(data: ArtifactData) -> void:
	var icon := ArtifactIcon.new(data, 48.0)
	icon.aura = false
	icon.framed = true
	icon.mouse_filter = Control.MOUSE_FILTER_STOP
	icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	icon.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			_popup.show_relic(icon.data))
	_relics.add_child(icon)
	# Pop in.
	icon.pivot_offset = icon.custom_minimum_size / 2.0
	icon.scale = Vector2.ONE * 1.8
	create_tween().tween_property(icon, ^"scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
