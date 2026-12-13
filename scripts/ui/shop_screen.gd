class_name ShopScreen
extends CanvasLayer
## The Crazy Shop: opens when the car enters a shop cave and pauses the game.
## It first buys everything in the inventory (sell_all(), at the prices with
## the bonuses owned now) and shows a receipt: each ore / crystal, how many
## and what they paid, and the total. Then ("BROWSE PARTS") it sells the car's own parts (UpgradeData, per machine) for run money. Each
## shop stocks COMMONS_PER_SHOP common parts, RARES_PER_SHOP rare one-off and
## one WILD part of any rarity (legendary parts only turn up there). One of
## stocks are rolled from the shop's seed on the first visit; with the Loyalty
## Card relic (shop_stock) a shop rolled after it stocks more (see _roll). A shop's stock is rolled from its seed on the first
## visit and kept; a part bought leaves the shop. Prices (price()): BASE_PRICE
## in the first shop, PRICE_GROWTH times more for every new shop visited this
## run (exponential, so the car falls behind deeper down; parts themselves
## are linear), times RARITY_PRICE. What you buy lasts for the run only. Wasteland styled: a wobbling title, a shouted
## trader line, hazard stripes and scrap panels. Sized so a full shop fits
## without scrolling.

signal closed

## Ignore taps for this long after opening, so held controls don't buy by accident.
const INPUT_DELAY := 0.4
## Stock per shop: COMMONS_PER_SHOP commons and a wild rare-or-legendary part;
## with the Loyalty Card relic, LOYAL_COMMONS commons, LOYAL_RARES rare parts
## and the wild part.
const COMMONS_PER_SHOP := 2
const LOYAL_COMMONS := 3
const LOYAL_RARES := 1
## Chance weight of each rarity (UpgradeData.Rarity order) for the wild part
## (never common): legendary in about 15% of shops (always if no rare is left).
const WILD_RARITY_WEIGHT: Array[float] = [0.0, 85.0, 15.0]
## What a common part costs in the first shop (ore pays roughly $135 by then).
const BASE_PRICE := 70
## Prices multiply by this for every shop visited before (1st shop: x1). Ore
## income only grows ~12% per 20 m band, so shops get out of reach.
const PRICE_GROWTH := 1.25
## Price factor per rarity (UpgradeData.Rarity order).
const RARITY_PRICE: Array[float] = [1.0, 1.5, 2.0]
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
	"MORE SPIKES! MORE SCRAP! MORE EVERYTHING!",
]

var player: Player

var _upgrades: Array[UpgradeData] = []
var _upgrades_for: StringName = &"-"  # machine id _upgrades were loaded for
var _commons: Array[UpgradeData] = []  # this shop's stock
var _rares: Array[UpgradeData] = []
var _wild: UpgradeData                 # this shop's wild part (null: none left)
var _seed := 0                         # this shop's stock seed
var _stocks := {}                      # stock seed -> [commons, rares, wild] rolled on the first visit
var _visits := {}                      # stock seed -> how many shops were visited before it
var _restocked := {}                   # stock seeds restocked with the Restock Token
var _rows: VBoxContainer
## The last sale, shown until the player moves on to the parts:
## [{item, count, money}], best first.
var _sale: Array[Dictionary] = []
var _showing_sale := false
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


## This shop's plain stock left: its rare part, then its common parts.
func stock() -> Array[UpgradeData]:
	var result: Array[UpgradeData] = _rares.duplicate()
	result.append_array(_commons)
	return result.filter(_can_fit)


## This shop's wild part (rare or legendary), or null once bought (or maxed meanwhile).
func wild_part() -> UpgradeData:
	return _wild if _wild and _can_fit(_wild) else null


## Not maxed, any part it requires (UpgradeData.requires) is fitted, the
## item it works on (UpgradeData.needs_item) can be dug at this depth, and
## fuel parts only for machines that run on fuel, and no other playstyle's
## key part once one is fitted (UpgradeData.KEY_PARTS).
func _can_fit(data: UpgradeData) -> bool:
	var playstyle := UpgradeData.chosen_playstyle()
	if UpgradeData.KEY_PARTS.has(data.id) and playstyle != &"" and playstyle != data.id:
		return false
	return not data.is_maxed(Run.upgrade_level(data.id)) and (data.requires == &"" or Run.upgrade_level(data.requires) > 0) \
			and (data.needs_item == &"" or Run.depth >= Items.min_depth(data.needs_item)) \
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


## Whether the shop with `stock_seed` was visited before this run.
func visited(stock_seed: int) -> bool:
	return _visits.has(stock_seed)


## Shops visited this run (this one included).
func shops_visited() -> int:
	return _visits.size()


## Whether this shop can still restock (Restock Token relic: once per shop).
func can_restock() -> bool:
	return player != null and player.stats.get_value(&"shop_restock") > 0.0 and not _restocked.has(_seed)


## Restock Token: rerolls this shop's parts, once per shop.
func restock() -> bool:
	if not can_restock():
		return false
	_restocked[_seed] = true
	_stocks[_seed] = _roll(hash([_seed, &"restock"]))
	enter(_seed)
	if visible:
		_refresh()
	return true


## Shops visited before this one this run (0 for the first).
func shop_index() -> int:
	return _visits.get(_seed, 0)


## What `data` costs in this shop.
func price(data: UpgradeData) -> int:
	var discount := clampf(player.stats.get_value(&"shop_discount"), 0.0, 0.9) if player else 0.0  # Haggler's Horn
	return roundi(BASE_PRICE * pow(PRICE_GROWTH, shop_index()) * RARITY_PRICE[data.rarity] * (1.0 - discount) / 5.0) * 5


## Whether shops rolled now stock more (Loyalty Card relic).
func loyal() -> bool:
	return player != null and player.stats.get_value(&"shop_stock") > 0.0


## [commons, rares, wild]: parts not maxed / fitted yet, picked at random.
func _roll(stock_seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = stock_seed
	var open_parts := upgrades().filter(_can_fit)
	var commons := _pick(rng, open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.COMMON),
			LOYAL_COMMONS if loyal() else COMMONS_PER_SHOP)
	var rares := _pick(rng, open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.RARE),
			LOYAL_RARES if loyal() else 0)
	# Wild: a rarity by weight (one with parts left), then a part not stocked here.
	var pools: Array = []
	var weights: Array[float] = []
	for rarity in UpgradeData.Rarity.values():
		var pool := open_parts.filter(func(u: UpgradeData) -> bool: return u.rarity == rarity and not commons.has(u) and not rares.has(u))
		if not pool.is_empty() and WILD_RARITY_WEIGHT[rarity] > 0.0:
			pools.append(pool)
			weights.append(WILD_RARITY_WEIGHT[rarity])
	var wild: UpgradeData = null
	if not pools.is_empty():
		var pool: Array = pools[WeightedRandom.pick_index(weights, rng)]
		wild = pool[rng.randi_range(0, pool.size() - 1)]
	return [commons, rares, wild]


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
	player.apply_upgrade(data)
	var rolled: Array = _stocks.get(_seed, [[], [], null])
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


func _refresh() -> void:
	_money.text = "$%d" % Run.money
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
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
	if can_restock():
		var again := Button.new()
		again.text = "RESTOCK!  (FREE, ONCE)"
		again.custom_minimum_size = Vector2(0, 64)
		W.button(again, Color(0.2, 0.5, 0.3), 26)
		again.pressed.connect(restock)
		var holder := MarginContainer.new()  # _set_enabled looks for rows holding a button
		holder.add_child(again)
		holder.set_meta(&"buy", again)
		holder.set_meta(&"affordable", true)
		_rows.add_child(holder)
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
	for row in _rows.get_children():
		if not row.has_meta(&"buy"):
			continue
		var button: Button = row.get_meta(&"buy")
		button.disabled = not enabled or not row.get_meta(&"affordable")


## A part's row: its picture, name, level and effect, description and price.
func _make_row(data: UpgradeData) -> PanelContainer:
	var level := Run.upgrade_level(data.id)
	var cost := price(data)
	var row := PanelContainer.new()
	var accent := data.rarity_color()
	var bg: Color = [Color(0.1, 0.1, 0.11), Color(0.04, 0.07, 0.16), Color(0.15, 0.09, 0.02)][data.rarity]
	var style: StyleBoxFlat = W.panel(accent, bg)
	style.content_margin_top = 8
	style.content_margin_bottom = 12
	if data.is_legendary():
		style.set_border_width_all(5)
	row.add_theme_stylebox_override(&"panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 12)
	row.add_child(hbox)

	var icon := PartIcon.new()
	icon.data = data
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(icon)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", 0)
	hbox.add_child(info)
	var title := Label.new()
	title.text = data.display_name.to_upper()
	info.add_child(W.title(title, 28, data.rarity_color().lightened(0.25)))
	var pips := Label.new()
	if data.max_level() != 1:
		var levels := "LV %d" % level if data.is_unlimited() else "LV %d/%d" % [level, data.max_level()]
		pips.text = "%s · %s    %s" % [data.rarity_name(), levels, _effect_text(data, level)]
	else:
		pips.text = "%s PART" % data.rarity_name()
	info.add_child(W.text(pips, 20, data.rarity_color()))
	var desc := Label.new()
	desc.text = data.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 320
	info.add_child(W.text(desc, 19, W.SAND.darkened(0.1)))

	var button := Button.new()
	button.custom_minimum_size = Vector2(130, 76)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.text = "$%d" % cost
	var color: Color = [Color(0.38, 0.4, 0.42), Color(0.15, 0.3, 0.6), Color(0.6, 0.4, 0.08)][data.rarity]
	W.button(button, color, 28)
	button.pressed.connect(func() -> void: buy(data))
	hbox.add_child(button)
	row.set_meta(&"buy", button)
	row.set_meta(&"affordable", cost <= Run.money)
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
