extends CanvasLayer
## In-game HUD: depth, money, cargo (a hopper filling with what's carried
## and load / hold, red when full; tap it to see the load), hull, fuel, distance to the worm, the worm's tick meter (pips filling with
## the ticks you spend toward its next turn; they flash when it moves) and a
## shelf of the artifacts found this run (in the order found; tap one to see
## what it does). Popups (HudPopup) pause the game. An empty tank shows
## OUT OF FUEL with the seconds left before the run ends.
## Wasteland styled, over a dusty, scorched vignette.

const WORM_WARNING_CELLS := 4
## Hull and fuel gauges flash LOW! under this share.
const LOW_GAUGE := 0.25
const W := preload("res://scripts/ui/wasteland.gd")

var _player: Player
var _worm: Worm

@onready var _depth_label: Label = %DepthLabel
@onready var _hull_bar: StatBar = %HullBar
@onready var _fuel_bar: StatBar = %FuelBar
@onready var _worm_label: Label = %WormLabel
@onready var _money_label: Label = %MoneyLabel
@onready var _relics: HFlowContainer = %Relics
var _cargo := CargoGauge.new()
var _popup := HudPopup.new()
var _stall_label := Label.new()
## Path-part counters (Player.buffs), under the artifact shelf.
var _buffs := HFlowContainer.new()
var _buff_text := ""
var _tick_meter := Control.new()
var _gauges: Array[Control] = []
## 1 right after the worm took a turn, fading to 0.
var _tick_flash := 0.0


func _ready() -> void:
	_add_vignette()
	W.title(_depth_label, 48, W.SAND)
	W.title(_money_label, 34, Color(0.6, 1, 0.45))
	_money_label.get_parent().add_child(_cargo)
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
	W.title(_worm_label, 34, W.SAND)
	for bar: StatBar in [_hull_bar, _fuel_bar]:
		bar.background_color = Color(W.OIL, 0.8)
		bar.text_color = W.SAND.lightened(0.3)
		bar.corner_radius = 2
		_gauge_frame(bar)
	_hull_bar.fill_color = W.BLOOD.lightened(0.1)
	_fuel_bar.fill_color = W.FIRE
	_tick_meter.position = Vector2(0, 104)
	_tick_meter.size = Vector2(220, 20)
	_tick_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick_meter.draw.connect(_draw_ticks)
	_worm_label.get_parent().add_child(_tick_meter)
	_buffs.add_theme_constant_override(&"h_separation", 10)
	_buffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_relics.add_sibling(_buffs)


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


## Worm.TICKS_PER_TURN pips, right-aligned: the ticks spent toward the
## worm's next turn, turning red as it nears; all flash red when it moves.
func _draw_ticks() -> void:
	if _worm == null:
		return
	var count := Worm.TICKS_PER_TURN
	var pip := Vector2(14, 14)
	var gap := 6.0
	var x0 := _tick_meter.size.x - count * (pip.x + gap) + gap
	for i in count:
		var rect := Rect2(Vector2(x0 + i * (pip.x + gap), 3), pip)
		var lit := i < _worm.ticks
		var color := Color(W.OIL, 0.8)
		if _tick_flash > 0.0:
			color = W.BLOOD.lerp(Color(W.OIL, 0.8), 1.0 - _tick_flash)
		elif lit:
			color = W.SAND.lerp(W.BLOOD, float(i) / (count - 1))
		_tick_meter.draw_rect(rect.grow(2), Color.BLACK)
		_tick_meter.draw_rect(rect, color)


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


func bind(player: Player, worm: Worm, artifacts: ArtifactManager) -> void:
	_player = player
	_worm = worm
	player.hull_changed.connect(_on_hull_changed)
	player.fuel_changed.connect(_on_fuel_changed)
	Run.money_changed.connect(_on_money_changed)
	artifacts.found.connect(_add_relic)
	worm.turned.connect(func() -> void: _tick_flash = 1.0)
	_on_money_changed(Run.money)
	for data in artifacts.owned:
		_add_relic(data)
	_on_hull_changed(player.hull, player.max_hull())
	_on_fuel_changed(player.fuel, player.max_fuel())
	_fuel_bar.visible = player.uses_fuel
	_process(0.0)  # fill depth and worm distance before the first frame


func _process(delta: float) -> void:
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
	var gap := _worm.gap_to(_worm_target())
	_worm_label.text = "WORM\n%d m" % gap
	_tick_flash = maxf(0.0, _tick_flash - delta * 3.0)
	_tick_meter.queue_redraw()
	for gauge in _gauges:
		gauge.queue_redraw()
	_update_buffs()
	if gap < WORM_WARNING_CELLS:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
		_worm_label.modulate = Color(1, 0.25 + 0.3 * pulse, 0.2)
	else:
		_worm_label.modulate = Color.WHITE


func _worm_target() -> Vector2i:
	return _player.terrain.cell_at(_player.global_position)


func _on_hull_changed(hull: float, max_hull: float) -> void:
	_hull_bar.max_value = max_hull
	_hull_bar.value = hull


func _on_fuel_changed(fuel: float, max_fuel: float) -> void:
	_fuel_bar.max_value = max_fuel
	_fuel_bar.value = fuel


func _on_money_changed(money: int) -> void:
	_money_label.text = "$%d" % money


## Rebuilds the counter tags when a counter changed: one framed label each.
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
	var icon := ArtifactIcon.new(data, 52.0)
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
