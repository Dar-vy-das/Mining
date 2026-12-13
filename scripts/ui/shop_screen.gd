class_name ShopScreen
extends CanvasLayer
## The Crazy Shop: opens when the car enters a shop cave and pauses the game.
## It first buys everything in the inventory (sell_all(), at the prices with
## the bonuses owned now) and shows a receipt: each ore / crystal, how many
## and what they paid, and the total. Then ("BROWSE PARTS") it sells the car's own parts (UpgradeData, per machine) for run money. Each
## shop stocks COMMONS_PER_SHOP common parts, RARES_PER_SHOP rare one-off and
## one WILD part of any rarity (legendary parts only turn up there). One of
## its common parts is RAINBOW FOIL: bought there, that level gives FOIL_BOOST
## more (a rainbow row and title). A shop's stock is rolled from its seed on the first
## visit and kept; a part bought leaves the shop. Prices (price()): BASE_PRICE
## in the first shop, PRICE_GROWTH times more for every new shop visited this
## run (exponential, so the car falls behind deeper down; parts themselves
## are linear), times RARITY_PRICE. What you buy lasts for the run only. Wasteland styled: a wobbling title, a shouted
## trader line, hazard stripes and scrap panels. Sized so a full shop fits
## without scrolling.

signal closed

## Ignore taps for this long after opening, so held controls don't buy by accident.
const INPUT_DELAY := 0.4
const COMMONS_PER_SHOP := 3
const RARES_PER_SHOP := 1
## Chance weight of each rarity (UpgradeData.Rarity order) for the wild part.
const WILD_RARITY_WEIGHT: Array[float] = [5.0, 3.0, 2.0]
## What a common part costs in the first shop (ore pays roughly $135 by then).
const BASE_PRICE := 70
## Prices multiply by this for every shop visited before (1st shop: x1). Ore
## income only grows ~12% per 20 m band, so shops get out of reach.
const PRICE_GROWTH := 1.25
## Price factor per rarity (UpgradeData.Rarity order).
const RARITY_PRICE: Array[float] = [1.0, 1.5, 2.0]
## The rainbow foil part's level gives this much more (+25%).
const FOIL_BOOST := 0.25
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
var _wild: UpgradeData                 # this shop's wild part (null: none left)
var _foiled: UpgradeData               # this shop's rainbow foil part (null: bought)
var _seed := 0                         # this shop's stock seed
var _stocks := {}                      # stock seed -> [commons, rares, wild, foiled] rolled on the first visit
var _visits := {}                      # stock seed -> how many shops were visited before it
var _foil_styles: Array[StyleBoxFlat] = []  # the foil row's border shimmers
var _foil_titles: Array[Label] = []          # ... and its name
var _rows: VBoxContainer
## The last sale, shown until the player moves on to the parts:
## [{item, count, money}], best first.
var _sale: Array[Dictionary] = []
var _showing_sale := false
var _money: Label
var _leave: Button
## The seller's fuel pump: fill the tank up (FuelPump prices).
var _pump: Button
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


## This shop's plain stock left: its rare part, then its common parts.
func stock() -> Array[UpgradeData]:
	var result: Array[UpgradeData] = _rares.duplicate()
	result.append_array(_commons)
	return result.filter(_can_fit)


## This shop's rainbow foil part (one of its commons), or null once bought.
func foiled_part() -> UpgradeData:
	return _foiled if _foiled and _can_fit(_foiled) else null


## This shop's wild part (any rarity), or null once bought (or maxed meanwhile).
func wild_part() -> UpgradeData:
	return _wild if _wild and _can_fit(_wild) else null


## Not maxed, any part it requires (UpgradeData.requires) is fitted, and
## fuel parts only for machines that run on fuel.
func _can_fit(data: UpgradeData) -> bool:
	return not data.is_maxed(Run.upgrade_level(data.id)) and (data.requires == &"" or Run.upgrade_level(data.requires) > 0) \
			and (not data.fuel_only or player == null or player.uses_fuel) \
			and (not data.no_fuel_only or player == null or not player.uses_fuel)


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
	_wild = rolled[2]
	_foiled = rolled[3]


## Shops visited before this one this run (0 for the first).
func shop_index() -> int:
	return _visits.get(_seed, 0)


## What `data` costs in this shop.
func price(data: UpgradeData) -> int:
	return roundi(BASE_PRICE * pow(PRICE_GROWTH, shop_index()) * RARITY_PRICE[data.rarity] / 5.0) * 5


## [commons, rares, wild, foiled]: parts not maxed / fitted yet, picked at
## random; `foiled` is one of the commons (null if there are none).
func _roll(stock_seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = stock_seed
	var open_parts := upgrades().filter(_can_fit)
	var commons := _pick(rng, open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.COMMON), COMMONS_PER_SHOP)
	var rares := _pick(rng, open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.RARE), RARES_PER_SHOP)
	# Wild: a rarity by weight (one with parts left), then a part not stocked here.
	var pools: Array = []
	var weights: Array[float] = []
	for rarity in UpgradeData.Rarity.values():
		var pool := open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == rarity and not commons.has(u) and not rares.has(u))
		if not pool.is_empty():
			pools.append(pool)
			weights.append(WILD_RARITY_WEIGHT[rarity])
	var wild: UpgradeData = null
	if not pools.is_empty():
		var pool: Array = pools[WeightedRandom.pick_index(weights, rng)]
		wild = pool[rng.randi_range(0, pool.size() - 1)]
	var foiled: UpgradeData = commons[rng.randi_range(0, commons.size() - 1)] if not commons.is_empty() else null
	return [commons, rares, wild, foiled]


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
	_sale = sell_all()
	_showing_sale = not _sale.is_empty()
	visible = true
	get_tree().paused = true
	_slogan.text = SLOGANS[randi() % SLOGANS.size()]
	_refresh()
	_set_enabled(false)
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	if visible:
		_refresh()


## Sells the whole inventory for money: [{item, count, money}], best first.
func sell_all() -> Array[Dictionary]:
	var sold: Array[Dictionary] = []
	var cargo := Run.take_inventory()
	for item: StringName in cargo:
		var money: int = Items.value_of(item, player.stats) * cargo[item]
		sold.append({"item": item, "count": cargo[item], "money": money})
		Run.add_money(money)
	sold.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.money > b.money)
	return sold


## Whether the receipt of the last sale is showing (before the parts).
func showing_sale() -> bool:
	return visible and _showing_sale


## Leaves the receipt for the parts list.
func browse_parts() -> void:
	_showing_sale = false
	if visible:
		_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	closed.emit()


## Buys the next level of a part at this shop's price (any of the car's
## parts, stocked here or not; a stocked one leaves the shop). Returns false
## if maxed or too expensive.
func buy(data: UpgradeData) -> bool:
	if not _can_fit(data) or not Run.spend_money(price(data)):
		return false
	Run.upgrades[data.id] = Run.upgrade_level(data.id) + 1
	player.apply_upgrade(data, 1.0 + (FOIL_BOOST if data == _foiled else 0.0))
	var rolled: Array = _stocks.get(_seed, [[], [], null, null])
	if data == rolled[3]:
		rolled[3] = null
		_foiled = null
	(rolled[0] as Array).erase(data)
	(rolled[1] as Array).erase(data)
	_commons.erase(data)
	_rares.erase(data)
	if data == rolled[2]:
		rolled[2] = null
		_wild = null
	if visible:
		_refresh()
	return true


func find(id: StringName) -> UpgradeData:
	for data in upgrades():
		if data.id == id:
			return data
	return null


## The pump: fills the tank (as far as the cash goes). Returns the fuel added.
func refuel() -> float:
	var added := FuelPump.fill(player, Run.depth)
	if visible:
		_refresh()
	return added


func _refresh() -> void:
	_money.text = "$%d" % Run.money
	_pump.visible = player != null and player.uses_fuel
	if _pump.visible:
		var deal := FuelPump.quote(player, Run.depth, Run.money)
		if player.fuel >= player.max_fuel() - 0.01:
			_pump.text = "PUMP  ·  TANK IS FULL"
		elif deal.amount <= 0.0:
			_pump.text = "PUMP  ·  NO CASH, NO GAS"
		else:
			_pump.text = "PUMP  ·  FILL UP +%d FUEL  $%d" % [roundi(deal.amount), deal.cost]
		_pump.disabled = deal.amount <= 0.0
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_foil_styles.clear()
	_foil_titles.clear()
	if _showing_sale:
		_show_sale()
		_set_enabled(true)
		return
	if wild_part():
		_rows.add_child(_make_row(wild_part()))
	for data in stock():
		_rows.add_child(_make_row(data))
	if _rows.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "SOLD OUT! COME BACK NEVER!"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(W.title(empty, 34, W.SAND))
	_set_enabled(true)


## The receipt: one row per item sold (swatch, name x count, money), the
## total, and a button on to the parts.
func _show_sale() -> void:
	_header("~ SOLD! ~", Color(0.6, 1, 0.45))
	var total := 0
	for line in _sale:
		total += line.money
		var row := PanelContainer.new()
		var style: StyleBoxFlat = W.panel(Items.color(line.item).darkened(0.3), W.OIL.lightened(0.04))
		style.content_margin_top = 4
		style.content_margin_bottom = 8
		row.add_theme_stylebox_override(&"panel", style)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override(&"separation", 14)
		row.add_child(hbox)
		var swatch := ColorRect.new()
		swatch.color = Items.color(line.item)
		swatch.custom_minimum_size = Vector2(24, 24)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.add_child(swatch)
		var item_name := Label.new()
		item_name.text = "%s  x%d" % [Items.display_name(line.item).to_upper(), line.count]
		item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(W.text(item_name, 24, W.SAND))
		var money := Label.new()
		money.text = "$%d" % line.money
		hbox.add_child(W.title(money, 28, Color(0.6, 1, 0.45)))
		_rows.add_child(row)
	var total_label := Label.new()
	total_label.text = "TOTAL  $%d" % total
	total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(W.title(total_label, 44, Color(0.6, 1, 0.45)))
	var next := Button.new()
	next.text = "BROWSE PARTS"
	next.custom_minimum_size = Vector2(0, 80)
	W.button(next, Color(0.3, 0.5, 0.15), 32)
	next.pressed.connect(browse_parts)
	var holder := MarginContainer.new()  # _set_enabled looks for rows holding a button
	holder.add_child(next)
	holder.set_meta(&"buy", next)
	holder.set_meta(&"affordable", true)
	_rows.add_child(holder)


func _header(text: String, color: Color) -> void:
	var header := Label.new()
	header.text = text
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(W.title(header, 36, color))


func _set_enabled(enabled: bool) -> void:
	_leave.disabled = not enabled
	if not enabled:
		_pump.disabled = true
	for row in _rows.get_children():
		if not row.has_meta(&"buy"):
			continue
		var button: Button = row.get_meta(&"buy")
		button.disabled = not enabled or not row.get_meta(&"affordable")


## The rainbow foil part's row: a thick border and name shimmering through
## every colour, a purple card and a "RAINBOW FOIL +25%" tag.
func _make_row(data: UpgradeData) -> PanelContainer:
	var level := Run.upgrade_level(data.id)
	var foil := data == _foiled
	var cost := price(data)
	var row := PanelContainer.new()
	var accent := data.rarity_color() if data.is_rare() else data.color.darkened(0.25)
	var bg: Color = [W.OIL.lightened(0.04), Color(0.04, 0.12, 0.13), Color(0.15, 0.09, 0.02)][data.rarity]
	var style: StyleBoxFlat = W.panel(accent, bg)
	style.content_margin_top = 8
	style.content_margin_bottom = 12
	if foil:
		style.set_border_width_all(7)
		style.bg_color = Color(0.17, 0.06, 0.17)
		_foil_styles.append(style)
	elif data.is_legendary():
		style.set_border_width_all(5)
	row.add_theme_stylebox_override(&"panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 12)
	row.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", 0)
	hbox.add_child(info)
	var title := Label.new()
	title.text = ("✦ %s ✦" if foil else "%s") % data.display_name.to_upper()
	info.add_child(W.title(title, 28, data.color.lightened(0.2)))
	if foil:
		_foil_titles.append(title)
		var tag := Label.new()
		tag.text = "RAINBOW FOIL · +%d%% FROM THIS SHOP" % roundi(FOIL_BOOST * 100.0)
		info.add_child(W.text(tag, 18, W.NEON.lightened(0.35)))
	var pips := Label.new()
	if data.is_rare() and data.max_level() != 1:
		var levels := "LV %d" % level if data.is_unlimited() else "LV %d/%d" % [level, data.max_level()]
		pips.text = "%s PART · %s    %s" % [data.rarity_name(), levels, _effect_text(data, level)]
	elif data.is_rare():
		pips.text = "%s PART" % data.rarity_name()
	else:
		pips.text = "LV %d/%d    %s" % [level, data.max_level(), _effect_text(data, level, 1.0 + (FOIL_BOOST if foil else 0.0))]
	info.add_child(W.text(pips, 20, W.NEON.lightened(0.3) if foil else data.rarity_color() if data.is_rare() else data.color))
	var desc := Label.new()
	desc.text = data.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 400
	info.add_child(W.text(desc, 19, W.SAND.darkened(0.1)))

	var button := Button.new()
	button.custom_minimum_size = Vector2(130, 76)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.text = "$%d" % cost
	var color: Color = [Color(0.3, 0.5, 0.15), Color(0.15, 0.45, 0.5), Color(0.6, 0.4, 0.08)][data.rarity]
	W.button(button, W.NEON.darkened(0.35) if foil else color, 28)
	button.pressed.connect(func() -> void: buy(data))
	hbox.add_child(button)
	row.set_meta(&"buy", button)
	row.set_meta(&"affordable", cost <= Run.money)
	return row


## "now → next" for the upgraded stat, e.g. "10 → 13".
func _effect_text(data: UpgradeData, level: int, boost := 1.0) -> String:
	if player == null:
		return ""
	var now := player.stats.get_value(data.stat)
	if data.is_maxed(level):
		return _fmt(data, now)
	player.stats.add_modifier(data.stat, data.add * boost, data.mult * boost, &"shop_preview")
	var next := player.stats.get_value(data.stat)
	player.stats.remove_source(&"shop_preview")
	return "%s → %s" % [_fmt(data, now), _fmt(data, next)]


func _fmt(data: UpgradeData, value: float) -> String:
	# Multiplier stats (around 1) read as "x0.85"; big ones (speed) as plain numbers.
	if data.percent:
		return "%d%%" % roundi(value * 100.0)
	return "x%s" % String.num(value, 2) if data.mult != 0.0 and absf(value) < 10.0 else str(roundi(value))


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
	for title in _foil_titles:
		title.add_theme_color_override(&"font_color", Color.from_hsv(fposmod(_time * 0.6 + 0.5, 1.0), 0.45, 1.0))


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
	box.add_theme_constant_override(&"separation", 12)
	anchor.add_child(box)

	box.add_child(_stripes(22))
	_title = Label.new()
	_title.text = "CRAZY SHOP"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 64, W.NEON))

	_slogan = Label.new()
	_slogan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slogan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_slogan, 24, W.BLAZE))

	_money = Label.new()
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_money, 44, Color(0.6, 1, 0.45)))

	# Sized so a full shop (5 parts) fits without scrolling.
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 10)
	box.add_child(_rows)

	_pump = Button.new()
	_pump.custom_minimum_size = Vector2(0, 70)
	W.button(_pump, W.FIRE.darkened(0.35), 28)
	_pump.pressed.connect(refuel)
	box.add_child(_pump)

	_leave = Button.new()
	_leave.text = "GET OUT"
	_leave.custom_minimum_size = Vector2(0, 84)
	W.button(_leave, W.BLOOD, 36)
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
