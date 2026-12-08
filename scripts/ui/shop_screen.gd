class_name ShopScreen
extends CanvasLayer
## The Crazy Shop: opens when the car enters a shop cave, pauses the game and
## sells the car's own parts (UpgradeData, per machine) for run money. Each
## shop stocks COMMONS_PER_SHOP common parts, RARES_PER_SHOP rare one-off and
## one FOIL part of any rarity (legendary parts only turn up there), which
## fits its foil bonus on top and can be bought once. A shop's stock is rolled
## from its seed on the first visit and kept, so coming back shows the same.
## Every new shop visited this run is PRICE_GROWTH times dearer than the last.
## What you buy lasts for the run only. Wasteland styled: a wobbling title, a
## shouted trader line, hazard stripes and scrap panels.

signal closed

## Ignore taps for this long after opening, so held controls don't buy by accident.
const INPUT_DELAY := 0.4
const COMMONS_PER_SHOP := 3
const RARES_PER_SHOP := 1
## Chance weight of each rarity (UpgradeData.Rarity order) for the foil part.
const FOIL_RARITY_WEIGHT: Array[float] = [6.0, 3.0, 1.0]
## Prices multiply by this for every shop visited before (1st shop: x1).
const PRICE_GROWTH := 1.3
## A foil copy costs this much more than the plain part.
const FOIL_PRICE := 1.5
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
var _commons: Array[UpgradeData] = []  # this shop's stock
var _rares: Array[UpgradeData] = []
var _foil: UpgradeData                 # this shop's foil part (null: none left)
var _seed := 0                         # this shop's stock seed
var _stocks := {}                      # stock seed -> [commons, rares, foil] rolled on the first visit
var _visits := {}                      # stock seed -> how many shops were visited before it
var _foil_sold := {}                   # stock seeds whose foil part was bought
var _foil_styles: Array[StyleBoxFlat] = []
var _markup: Label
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


## This shop's plain stock: its rare part(s), then its common parts.
func stock() -> Array[UpgradeData]:
	var result: Array[UpgradeData] = _rares.duplicate()
	result.append_array(_commons)
	return result


## This shop's foil part, or null.
func foil_part() -> UpgradeData:
	return _foil


func foil_sold() -> bool:
	return _foil_sold.has(_seed)


## Makes the shop with `stock_seed` the current one: its stock is rolled on
## the first visit (and it counts as the next shop for prices), then kept.
func enter(stock_seed: int) -> void:
	_seed = stock_seed
	if not _visits.has(stock_seed):
		_visits[stock_seed] = _visits.size()
	if not _stocks.has(stock_seed):
		_stocks[stock_seed] = _roll(stock_seed)
	var rolled: Array = _stocks[stock_seed]
	_commons.assign(rolled[0])
	_rares.assign(rolled[1])
	_foil = rolled[2]


## Shops visited before this one this run (0 for the first).
func shop_index() -> int:
	return _visits.get(_seed, 0)


## Price multiplier of this shop.
func markup() -> float:
	return pow(PRICE_GROWTH, shop_index())


## What the next level of `data` costs here (-1 when maxed / fitted).
func price(data: UpgradeData, foil := false) -> int:
	var base := data.cost(Run.upgrade_level(data.id))
	if base < 0:
		return -1
	return maxi(1, roundi(base * markup() * (FOIL_PRICE if foil else 1.0) / 5.0) * 5)


## [commons, rares, foil]: parts not maxed / fitted yet, picked at random.
func _roll(stock_seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = stock_seed
	var open_parts := upgrades().filter(func(u: UpgradeData) -> bool: return not u.is_maxed(Run.upgrade_level(u.id)))
	var commons := _pick(rng, open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.COMMON), COMMONS_PER_SHOP)
	var rares := _pick(rng, open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.RARE), RARES_PER_SHOP)
	# Foil: a rarity by weight (one with parts left), then a part not stocked here.
	var pools: Array = []
	var weights: Array[float] = []
	for rarity in UpgradeData.Rarity.values():
		var pool := open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == rarity and not commons.has(u) and not rares.has(u))
		if not pool.is_empty():
			pools.append(pool)
			weights.append(FOIL_RARITY_WEIGHT[rarity])
	var foil: UpgradeData = null
	if not pools.is_empty():
		var pool: Array = pools[WeightedRandom.pick_index(weights, rng)]
		foil = pool[rng.randi_range(0, pool.size() - 1)]
	return [commons, rares, foil]


func _pick(rng: RandomNumberGenerator, pool: Array, count: int) -> Array[UpgradeData]:
	var picked: Array[UpgradeData] = []
	while picked.size() < count and not pool.is_empty():
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	picked.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.order < b.order)
	return picked


func open(stock_seed: int = randi()) -> void:
	if visible or Run.is_over:
		return
	enter(stock_seed)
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


## Buys the next level of a part at this shop's prices (any of the car's
## parts, stocked here or not). `foil`: this shop's foil part, with its foil
## bonus, once. Returns false if maxed, sold or too expensive.
func buy(data: UpgradeData, foil := false) -> bool:
	if foil and (data != _foil or foil_sold()):
		return false
	var cost := price(data, foil)
	if cost < 0 or not Run.spend_money(cost):
		return false
	Run.upgrades[data.id] = Run.upgrade_level(data.id) + 1
	player.apply_upgrade(data)
	if foil:
		_foil_sold[_seed] = true
		Run.foils[data.id] = Run.foils.get(data.id, 0) + 1
		player.apply_foil(data)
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
	_markup.text = "SHOP #%d  ·  PRICES x%s" % [shop_index() + 1, String.num(markup(), 2)]
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_foil_styles.clear()
	if _foil:
		_header("~ FOIL ~", W.NEON)
		_rows.add_child(_make_row(_foil, true))
	if not _rares.is_empty():
		_header("~ SPECIAL STOCK ~", W.NEON_CYAN)
		for data in _rares:
			_rows.add_child(_make_row(data))
	if not _commons.is_empty():
		_header("~ PARTS ~", W.SAND)
		for data in _commons:
			_rows.add_child(_make_row(data))
	_set_enabled(true)


func _header(text: String, color: Color) -> void:
	var header := Label.new()
	header.text = text
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(W.title(header, 36, color))


func _set_enabled(enabled: bool) -> void:
	_leave.disabled = not enabled
	for row in _rows.get_children():
		if not row.has_meta(&"buy"):
			continue
		var button: Button = row.get_meta(&"buy")
		button.disabled = not enabled or not row.get_meta(&"affordable")


func _make_row(data: UpgradeData, foil := false) -> PanelContainer:
	var level := Run.upgrade_level(data.id)
	var sold := foil and foil_sold()
	var cost := -1 if sold else price(data, foil)
	var row := PanelContainer.new()
	var accent := data.rarity_color() if data.is_rare() else data.color.darkened(0.25)
	var bg: Color = [W.OIL.lightened(0.04), Color(0.04, 0.12, 0.13), Color(0.15, 0.09, 0.02)][data.rarity]
	var style: StyleBoxFlat = W.panel(accent, bg)
	if foil:
		style.border_width_left = 6
		style.border_width_right = 6
		style.border_width_top = 6
		style.border_width_bottom = 6
		_foil_styles.append(style)
	row.add_theme_stylebox_override(&"panel", style)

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
		pips.text = "%s%s PART · %s" % ["FOIL " if foil else "", data.rarity_name(), "FITTED" if level > 0 else "ONE-OFF"]
	else:
		pips.text = "%sLV %d/%d    %s" % ["FOIL · " if foil else "", level, data.max_level(), _effect_text(data, level, foil)]
	info.add_child(W.text(pips, 24, data.rarity_color() if data.is_rare() else data.color))
	var desc := Label.new()
	desc.text = data.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 380
	info.add_child(W.text(desc, 22, W.SAND.darkened(0.1)))
	if foil:
		var bonus := Label.new()
		bonus.text = "FOIL BONUS: " + data.foil_text()
		bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bonus.custom_minimum_size.x = 380
		info.add_child(W.text(bonus, 24, W.NEON))

	var button := Button.new()
	button.custom_minimum_size = Vector2(150, 90)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if sold:
		button.text = "SOLD"
	elif cost < 0:
		button.text = "FITTED" if data.is_rare() else "MAX"
	else:
		button.text = "$%d" % cost
	var color: Color = [Color(0.3, 0.5, 0.15), Color(0.15, 0.45, 0.5), Color(0.6, 0.4, 0.08)][data.rarity]
	W.button(button, W.NEON.darkened(0.35) if foil else color, 28 if cost < 0 else 32)
	button.pressed.connect(func() -> void: buy(data, foil))
	hbox.add_child(button)
	row.set_meta(&"buy", button)
	row.set_meta(&"affordable", cost >= 0 and cost <= Run.money)
	return row


## "now → next" for the upgraded stat, e.g. "10 → 13" (foil bonus included).
func _effect_text(data: UpgradeData, level: int, foil := false) -> String:
	if player == null:
		return ""
	var now := player.stats.get_value(data.stat)
	if data.is_maxed(level):
		return _fmt(data, now)
	player.stats.add_modifier(data.stat, data.add, data.mult, &"shop_preview")
	if foil:
		var effect := data.foil_effect()
		player.stats.add_modifier(effect[0], effect[1], effect[2], &"shop_preview")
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
	# Foil shimmers through every colour.
	for style in _foil_styles:
		style.border_color = Color.from_hsv(fposmod(_time * 0.6, 1.0), 0.65, 1.0)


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
	_markup = Label.new()
	_markup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.text(_markup, 24, W.BLAZE.lightened(0.2)))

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
