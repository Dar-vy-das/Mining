class_name ShopScreen
extends CanvasLayer
## The Crazy Shop: opens when the car enters a shop cave, pauses the game and
## sells the car's own parts (UpgradeData, per machine) for run money. Common
## parts (stat upgrades with levels) are always in stock; each shop also
## stocks RARES_PER_SHOP rare one-off parts, rolled from the shop's seed, so
## the same shop always has the same ones. What you buy lasts for the run only. Wasteland styled: a
## wobbling title, a shouted trader line, hazard stripes and scrap panels.

signal closed

## Ignore taps for this long after opening, so held controls don't buy by accident.
const INPUT_DELAY := 0.4
## Rare parts each shop stocks (picked from the ones not fitted yet).
const RARES_PER_SHOP := 2
const W := preload("res://scripts/ui/wasteland.gd")
## What the trader shouts when you roll in (one at random).
const SLOGANS: Array[String] = [
	"EVERYTHING MUST GO! PROBABLY!",
	"NO REFUNDS! NO QUESTIONS! NO BRAKES!",
	"FRESH SCRAP! ONLY SLIGHTLY ON FIRE!",
	"BOLT IT ON! WHAT COULD GO WRONG?",
	"PRICES SO LOW I'M LOSING MY MIND!",
	"BUY NOW! THE WORM IS RIGHT BEHIND YOU!",
	"ALL PARTS TESTED! ONCE! BY ME!",
	"MORE SPIKES! MORE FUEL! MORE EVERYTHING!",
]

var player: Player

var _upgrades: Array[UpgradeData] = []
var _upgrades_for: StringName = &"-"  # machine id _upgrades were loaded for
var _rares: Array[UpgradeData] = []    # this shop's rare stock
var _rows: VBoxContainer
var _money: Label
var _leave: Button
var _title: Label
var _slogan: Label
var _time := 0.0
var _strips: Array[Control] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	Run.money_changed.connect(_on_money_changed)


func _on_money_changed(_money_now: int) -> void:
	if visible:
		_refresh()


func is_open() -> bool:
	return visible


## Every part of the current machine.
func upgrades() -> Array[UpgradeData]:
	var machine_id: StringName = player.machine.id if player and player.machine else &""
	if machine_id != _upgrades_for:
		_upgrades = UpgradeData.load_for(machine_id)
		_upgrades_for = machine_id
	return _upgrades


## What this shop sells: its rare stock first, then every common part.
func stock() -> Array[UpgradeData]:
	var result: Array[UpgradeData] = _rares.duplicate()
	result.append_array(upgrades().filter(func(u: UpgradeData) -> bool: return not u.is_rare()))
	return result


## Rolls the shop's rare stock from `stock_seed`: RARES_PER_SHOP rare parts
## not fitted yet.
func roll_rares(stock_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = stock_seed
	var pool := upgrades().filter(func(u: UpgradeData) -> bool: return u.is_rare() and Run.upgrade_level(u.id) == 0)
	_rares.clear()
	while _rares.size() < RARES_PER_SHOP and not pool.is_empty():
		_rares.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))


func open(stock_seed: int = randi()) -> void:
	if visible or Run.is_over:
		return
	roll_rares(stock_seed)
	visible = true
	get_tree().paused = true
	_slogan.text = SLOGANS[randi() % SLOGANS.size()]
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


## Buys the next level of a part (any of the car's parts, stocked here or
## not). Returns false if maxed or too expensive.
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
	for data in upgrades():
		if data.id == id:
			return data
	return null


func _refresh() -> void:
	_money.text = "$%d" % Run.money
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var section := -1
	for data in stock():
		var rare := 1 if data.is_rare() else 0
		if rare != section:
			section = rare
			var header := Label.new()
			header.text = "~ SPECIAL STOCK ~" if rare else "~ PARTS ~"
			header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_rows.add_child(W.title(header, 36, W.NEON_CYAN if rare else W.SAND))
		_rows.add_child(_make_row(data))
	_set_enabled(true)


func _set_enabled(enabled: bool) -> void:
	_leave.disabled = not enabled
	for row in _rows.get_children():
		if not row.has_meta(&"buy"):
			continue
		var button: Button = row.get_meta(&"buy")
		button.disabled = not enabled or not row.get_meta(&"affordable")


func _make_row(data: UpgradeData) -> PanelContainer:
	var level := Run.upgrade_level(data.id)
	var price := data.cost(level)
	var row := PanelContainer.new()
	var border := W.NEON_CYAN if data.is_rare() else data.color.darkened(0.25)
	row.add_theme_stylebox_override(&"panel", W.panel(border, W.OIL.lightened(0.04) if not data.is_rare() else Color(0.04, 0.12, 0.13)))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 16)
	row.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info)
	var title := Label.new()
	title.text = data.display_name.to_upper()
	info.add_child(W.title(title, 34, data.color.lightened(0.2)))
	var pips := Label.new()
	if data.is_rare():
		pips.text = "RARE PART · FITTED" if level > 0 else "RARE PART · ONE-OFF"
	else:
		pips.text = "LV %d/%d    %s" % [level, data.max_level(), _effect_text(data, level)]
	info.add_child(W.text(pips, 24, data.color))
	var desc := Label.new()
	desc.text = data.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 380
	info.add_child(W.text(desc, 22, W.SAND.darkened(0.1)))

	var button := Button.new()
	button.custom_minimum_size = Vector2(150, 90)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.text = ("FITTED" if data.is_rare() else "MAX") if price < 0 else "$%d" % price
	W.button(button, Color(0.15, 0.45, 0.5) if data.is_rare() else Color(0.3, 0.5, 0.15), 28 if price < 0 and data.is_rare() else 32)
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


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# The title can't sit still.
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 5.0) * 0.05 + (0.03 if fposmod(_time, 2.3) < 0.08 else 0.0)
	_title.scale = Vector2.ONE * (1.0 + 0.04 * absf(sin(_time * 7.0)))
	_slogan.modulate = Color(1, 1, 1, 0.75 + 0.25 * sin(_time * 11.0))
	for strip in _strips:
		strip.queue_redraw()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.03, 0.01, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 1420)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 18)
	anchor.add_child(box)

	box.add_child(_stripes(22))
	_title = Label.new()
	_title.text = "CRAZY SHOP"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 76, W.NEON))

	_slogan = Label.new()
	_slogan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slogan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_slogan, 28, W.BLAZE))

	_money = Label.new()
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_money, 48, Color(0.6, 1, 0.45)))

	# Parts scroll (drag) when they don't fit.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 14)
	scroll.add_child(_rows)

	_leave = Button.new()
	_leave.text = "GET OUT"
	_leave.custom_minimum_size = Vector2(0, 100)
	W.button(_leave, W.BLOOD, 40)
	_leave.pressed.connect(close)
	box.add_child(_leave)
	box.add_child(_stripes(22))


## A strip of moving hazard stripes.
func _stripes(height: float) -> Control:
	var strip := Control.new()
	strip.custom_minimum_size = Vector2(0, height)
	strip.draw.connect(func() -> void: W.hazard_stripes(strip, Rect2(Vector2.ZERO, strip.size), 20.0, _time * 40.0))
	_strips.append(strip)
	return strip
