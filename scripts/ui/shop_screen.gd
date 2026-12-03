class_name ShopScreen
extends CanvasLayer
## Opens when the car enters a shop cave: pauses the game and sells machine
## parts (UpgradeData) for run money. Each part has levels with rising prices;
## what you buy lasts for the run only.

signal closed

## Ignore taps for this long after opening, so held controls don't buy by accident.
const INPUT_DELAY := 0.4

var player: Player

var _upgrades: Array[UpgradeData] = []
var _rows: VBoxContainer
var _money: Label
var _leave: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_upgrades = UpgradeData.load_all()
	_build()
	Run.money_changed.connect(_on_money_changed)


func _on_money_changed(_money_now: int) -> void:
	if visible:
		_refresh()


func is_open() -> bool:
	return visible


## Parts sold for the current machine.
func upgrades() -> Array[UpgradeData]:
	return _upgrades.filter(func(u: UpgradeData) -> bool: return u.is_for(player.machine if player else null))


func open() -> void:
	if visible or Run.is_over:
		return
	visible = true
	get_tree().paused = true
	_refresh()
	_set_enabled(false)
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	if visible:
		_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	closed.emit()


## Buys the next level of an upgrade. Returns false if maxed or too expensive.
func buy(data: UpgradeData) -> bool:
	var level := Run.upgrade_level(data.id)
	var price := data.cost(level)
	if price < 0 or not Run.spend_money(price):
		return false
	Run.upgrades[data.id] = level + 1
	player.apply_upgrade(data)
	if visible:
		_refresh()
	return true


func find(id: StringName) -> UpgradeData:
	for data in _upgrades:
		if data.id == id:
			return data
	return null


func _refresh() -> void:
	_money.text = "$%d" % Run.money
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for data in upgrades():
		_rows.add_child(_make_row(data))
	_set_enabled(true)


func _set_enabled(enabled: bool) -> void:
	_leave.disabled = not enabled
	for row in _rows.get_children():
		var button: Button = row.get_meta(&"buy")
		button.disabled = not enabled or not row.get_meta(&"affordable")


func _make_row(data: UpgradeData) -> PanelContainer:
	var level := Run.upgrade_level(data.id)
	var price := data.cost(level)
	var row := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.16, 0.11, 0.07, 0.95)
	box.border_color = data.color.darkened(0.2)
	box.set_border_width_all(4)
	box.set_corner_radius_all(18)
	box.set_content_margin_all(18)
	row.add_theme_stylebox_override(&"panel", box)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 16)
	row.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info)
	var title := Label.new()
	title.text = data.display_name
	title.add_theme_font_size_override(&"font_size", 34)
	title.add_theme_color_override(&"font_color", data.color.lightened(0.2))
	info.add_child(title)
	var pips := Label.new()
	pips.text = "Lv %d/%d    %s" % [level, data.max_level(), _effect_text(data, level)]
	pips.add_theme_font_size_override(&"font_size", 24)
	pips.add_theme_color_override(&"font_color", data.color)
	info.add_child(pips)
	var desc := Label.new()
	desc.text = data.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 380
	desc.add_theme_font_size_override(&"font_size", 22)
	desc.add_theme_color_override(&"font_color", Color(0.85, 0.8, 0.72))
	info.add_child(desc)

	var button := Button.new()
	button.custom_minimum_size = Vector2(150, 90)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.text = "MAX" if price < 0 else "$%d" % price
	button.add_theme_font_size_override(&"font_size", 32)
	_style_button(button, Color(0.25, 0.55, 0.25))
	button.pressed.connect(func() -> void: buy(data))
	hbox.add_child(button)
	row.set_meta(&"buy", button)
	row.set_meta(&"affordable", price >= 0 and price <= Run.money)
	return row


## "now → next" for the upgraded stat, e.g. "10 → 13".
func _effect_text(data: UpgradeData, level: int) -> String:
	if player == null:
		return ""
	var now := player.stats.get_value(data.stat)
	if data.is_maxed(level):
		return _fmt(data, now)
	player.stats.add_modifier(data.stat, data.add, data.mult, &"shop_preview")
	var next := player.stats.get_value(data.stat)
	player.stats.remove_source(&"shop_preview")
	return "%s → %s" % [_fmt(data, now), _fmt(data, next)]


func _fmt(data: UpgradeData, value: float) -> String:
	return "x%s" % String.num(value, 2) if data.mult != 0.0 else str(roundi(value))


func _style_button(button: Button, color: Color) -> void:
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color if state != &"disabled" else Color(0.25, 0.22, 0.2)
		if state == &"hover":
			box.bg_color = color.lightened(0.15)
		elif state == &"pressed":
			box.bg_color = color.darkened(0.2)
		box.set_corner_radius_all(14)
		box.set_content_margin_all(10)
		button.add_theme_stylebox_override(state, box)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.01, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 1150)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 22)
	anchor.add_child(box)

	var title := Label.new()
	title.text = "CAVE SHOP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 64)
	title.add_theme_color_override(&"font_color", Color(1, 0.72, 0.3))
	box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Parts for your machine (this run only)"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override(&"font_size", 26)
	box.add_child(subtitle)

	_money = Label.new()
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money.add_theme_font_size_override(&"font_size", 44)
	_money.add_theme_color_override(&"font_color", Color(0.5, 1, 0.55))
	box.add_child(_money)

	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 16)
	box.add_child(_rows)

	_leave = Button.new()
	_leave.text = "Leave shop"
	_leave.custom_minimum_size = Vector2(0, 100)
	_leave.add_theme_font_size_override(&"font_size", 36)
	_style_button(_leave, Color(0.45, 0.3, 0.15))
	_leave.pressed.connect(close)
	box.add_child(_leave)
