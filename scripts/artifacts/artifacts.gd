class_name Artifacts
extends RefCounted
## The ground artifact set, the same for every machine. Each is unique (found
## at most once per run). None of them boosts a single ore or crystal: those
## are the Miner's gifts (see below).
## - RARE: all ores, or all crystals, sell for +50%.
## - LEGENDARY: ores and crystals both sell for +50%.
## - Digging: Gravedigger Shovel (COMMON) pays for dirt / clay, Rock Crusher
##   (RARE) for stone / granite, Lucky Dice (COMMON) gives every block dug a
##   LUCKY_CHANCE to drop a gold nugget, Canary Cage (COMMON) gives every
##   stone block dug a COAL_CHANCE to drop a lump of coal. Idol Scale (RARE):
##   a mined crystal has GEM_DOUBLE_CHANCE to drop a second gem.
## - Services: Gas Card (RARE, fuel machines) makes fill-ups free, 5 Year
##   Warranty (RARE) repairs, Miner's Bell (RARE) adds BELL_EXTRA gifts to the
##   miner's offer, Loyalty Card (LEGENDARY) makes shops stock more, Haggler's
##   Horn (RARE) takes HAGGLE_DISCOUNT off shop prices, Emergency Kit (COMMON)
##   repairs KIT_REPAIR hull on the first visit to each shop.
## - Cargo: Cargo Compactor (RARE): crystals take no cargo room.
## - Base value: Miner's Lamp (RARE, every ore) and Cutter's Loupe (RARE,
##   every crystal) add BASE_SHARE of the base value, Mother Lode Map
##   (LEGENDARY) a smaller share of everything's.
## The Miner's gifts (miner_offer) are separate: one relic per ore and crystal
## (ITEM_FORMS: Coal Burning Skull, Gold Spiked Helmet, ...), never in the
## ground, owned any number of times, each adds BASE_SHARE.item of that item's
## base value; one in every offer is foiled.

const F := ArtifactData.Form
const R := ArtifactData.Rarity

## Price bonus of rare (one type) and legendary (both types) artifacts.
const TYPE_MULT := 0.5
const ALL_MULT := 0.5
## Money per plain block dug: soil (dirt, clay) and rock (stone, granite).
const SOIL_MONEY := 1.0
const ROCK_MONEY := 2.0
## Lucky Dice: chance per block dug to drop a gold nugget (a gold ore pickup).
const LUCKY_CHANCE := 0.02
## Idol Scale: chance a mined crystal drops a second gem.
const GEM_DOUBLE_CHANCE := 0.2
## Canary Cage: chance per stone block dug to drop a lump of coal.
const COAL_CHANCE := 0.1

## Each item's Miner's gift: its form and the word in its name.
const ITEM_FORMS := {
	&"quartz": [F.SPARK_PLUG, "Spark Plug"],
	&"topaz": [F.HOOD_ORNAMENT, "Hood Ornament"],
	&"amethyst": [F.GAS_MASK, "Gas Mask"],
	&"emerald": [F.GOGGLES, "Goggles"],
	&"ruby": [F.STEERING_WHEEL, "Steering Wheel"],
	&"sapphire": [F.PISTON, "Piston"],
	&"diamond": [F.SAW_BLADE, "Saw Blade"],
	&"black_opal": [F.HUBCAP, "Hubcap"],
	&"coal": [F.BURNING_SKULL, "Burning Skull"],
	&"copper": [F.WIRE_CROWN, "Wire Crown"],
	&"iron": [F.FLAIL, "Flail"],
	&"silver": [F.LIGHTER, "Lighter"],
	&"gold": [F.SPIKED_HELMET, "Spiked Helmet"],
	&"platinum": [F.TURBO, "Turbo"],
}

## Share of the base value added: per Miner's gift (one item)
## and by the ground relics for ores, crystals and everything.
const BASE_SHARE := {&"item": 0.4, &"ore": 0.2, &"crystal": 0.2, &"all": 0.15}
const MINER_OFFER := 3
## Miner's Bell: this many more gifts in every offer.
const BELL_EXTRA := 2
## Haggler's Horn: share taken off every shop price.
const HAGGLE_DISCOUNT := 0.25
## Emergency Kit: hull repaired on the first visit to each shop.
const KIT_REPAIR := 40.0
## Item gifts on offer: items found down to this many metres below the camp.
const MINER_LOOKAHEAD := 40

static var _all: Array[ArtifactData] = []


## Every ground artifact (the Miner's gifts are not among them).
static func all() -> Array[ArtifactData]:
	if _all.is_empty():
		_all.append(ArtifactData.new(&"junk_totem", "Junk Totem", "All ores sell for +50%.",
				R.RARE, F.JUNK_TOTEM, Items.color(&"copper"), &"value_ore", TYPE_MULT))
		_all.append(ArtifactData.new(&"crystal_fuel_can", "Crystal Fuel Can", "All crystals sell for +50%.",
				R.RARE, F.FUEL_CAN, Items.color(&"amethyst"), &"value_crystal", TYPE_MULT))
		_all.append(ArtifactData.new(&"molten_blower", "Molten Blower", "All ores and crystals sell for +50%.",
				R.LEGENDARY, F.BLOWER, Color(1.0, 0.45, 0.1), &"value_all", ALL_MULT))
		var shovel := ArtifactData.new(&"gravedigger_shovel", "Gravedigger Shovel", "+$%d for every dirt or clay block." % SOIL_MONEY,
				R.COMMON, F.GRAVEDIGGER_SHOVEL, Color(0.55, 0.36, 0.2), &"money_per_soil", 0.0)
		shovel.add = SOIL_MONEY
		_all.append(shovel)
		var crusher := ArtifactData.new(&"rock_crusher", "Rock Crusher", "+$%d for every rock block (ore and gems in rock too)." % ROCK_MONEY,
				R.RARE, F.ROCK_CRUSHER, Color(0.45, 0.45, 0.48), &"money_per_rock", 0.0)
		crusher.add = ROCK_MONEY
		_all.append(crusher)
		var dice := ArtifactData.new(&"lucky_dice", "Lucky Dice", "Every block you dig has a %d%% chance to drop a gold nugget." % roundi(LUCKY_CHANCE * 100.0),
				R.COMMON, F.LUCKY_DICE, Color(0.95, 0.92, 0.85), &"lucky_chance", 0.0)
		dice.add = LUCKY_CHANCE
		_all.append(dice)
		var scale := ArtifactData.new(&"idol_scale", "Idol Scale", "Every mined crystal has a %d%% chance to drop a second gem." % roundi(GEM_DOUBLE_CHANCE * 100.0),
				R.RARE, F.IDOL_SCALE, Color(0.85, 0.62, 0.25), &"gem_double", 0.0)
		scale.add = GEM_DOUBLE_CHANCE
		_all.append(scale)
		for kind: StringName in [&"ore", &"crystal", &"all"]:
			_all.append(_base_relic(kind))
		var canary := ArtifactData.new(&"canary_cage", "Canary Cage", "Every stone block you dig has a %d%% chance to drop a lump of coal." % roundi(COAL_CHANCE * 100.0),
				R.COMMON, F.CANARY_CAGE, Items.color(&"coal"), &"coal_chance", 0.0)
		canary.add = COAL_CHANCE
		_all.append(canary)
		var gas_card := ArtifactData.new(&"gas_card", "Gas Card", "Fill-ups at gas stations are free.",
				R.RARE, F.GAS_CARD, Color(1.0, 0.45, 0.1), &"free_fuel", 0.0)
		gas_card.add = 1.0
		gas_card.fuel_only = true
		_all.append(gas_card)
		var warranty := ArtifactData.new(&"five_year_warranty", "5 Year Warranty", "Repairs at repair shops are free.",
				R.RARE, F.WARRANTY, Color(0.3, 1.0, 0.95), &"free_repair", 0.0)
		warranty.add = 1.0
		_all.append(warranty)
		var bell := ArtifactData.new(&"miners_bell", "Miner's Bell", "The old miner offers %d gifts to choose from instead of %d." % [MINER_OFFER + BELL_EXTRA, MINER_OFFER],
				R.RARE, F.MINERS_BELL, Color(0.85, 0.65, 0.3), &"miner_offer_extra", 0.0)
		bell.add = BELL_EXTRA
		_all.append(bell)
		var loyalty := ArtifactData.new(&"loyalty_card", "Loyalty Card", "Shops stock more: 3 common parts, a rare part and a rare-or-legendary part.",
				R.LEGENDARY, F.LOYALTY_CARD, Color(1.0, 0.3, 0.65), &"shop_stock", 0.0)
		loyalty.add = 1.0
		_all.append(loyalty)
		var horn := ArtifactData.new(&"hagglers_horn", "Haggler's Horn", "Shop parts cost %d%% less." % roundi(HAGGLE_DISCOUNT * 100.0),
				R.RARE, F.HAGGLERS_HORN, Color(0.95, 0.75, 0.3), &"shop_discount", 0.0)
		horn.add = HAGGLE_DISCOUNT
		_all.append(horn)
		var compactor := ArtifactData.new(&"cargo_compactor", "Cargo Compactor", "Crystals take no cargo room.",
				R.RARE, F.CARGO_COMPACTOR, Items.color(&"amethyst"), &"crystal_cargo_free", 0.0)
		compactor.add = 1.0
		_all.append(compactor)
		var kit := ArtifactData.new(&"emergency_kit", "Emergency Kit", "The first visit to each shop repairs %d hull." % roundi(KIT_REPAIR),
				R.COMMON, F.EMERGENCY_KIT, Color(0.85, 0.15, 0.12), &"shop_repair", 0.0)
		kit.add = KIT_REPAIR
		_all.append(kit)
	return _all


## The Miner's `count` gifts (MINER_OFFER, more with the Miner's Bell) to
## choose from at a depth: relics for different items found down to
## MINER_LOOKAHEAD below, one of them foiled (RAINBOW: +25%).
static func miner_offer(rng: RandomNumberGenerator, depth: int, count := MINER_OFFER) -> Array[ArtifactData]:
	var items: Array[StringName] = []
	for item: StringName in Items.CRYSTALS + Items.ORES:
		if Items.min_depth(item) <= depth + MINER_LOOKAHEAD:
			items.append(item)
	var offer: Array[ArtifactData] = []
	while offer.size() < count and not items.is_empty():
		offer.append(miner_gift(items.pop_at(rng.randi_range(0, items.size() - 1))))
	var foiled := offer[rng.randi_range(0, offer.size() - 1)]
	set_foil(foiled, ArtifactData.Foil.RAINBOW)
	return offer


## A new Miner's gift: `item`'s relic (e.g. Coal Burning Skull).
static func miner_gift(item: StringName) -> ArtifactData:
	var form: Array = ITEM_FORMS[item]
	var item_name := Items.display_name(item).trim_suffix(" Ore")
	var data := ArtifactData.new(StringName("gift_" + item), "%s %s" % [item_name, form[1]], "", R.COMMON,
			form[0], Items.color(item), StringName("base_" + item), 0.0)
	data.item = item
	data.gift = true
	data.add = BASE_SHARE[&"item"]
	_describe_gift(data)
	return data


## Foils a gift: its bonus grows by the foil's share (+25%).
static func set_foil(data: ArtifactData, foil: ArtifactData.Foil) -> void:
	data.foil = foil
	data.add = BASE_SHARE[&"item"] * (1.0 + ArtifactData.FOIL_BONUS[foil])
	_describe_gift(data)


## A ground relic adding a share of the base value: kind &"ore", &"crystal" or &"all".
static func _base_relic(kind: StringName) -> ArtifactData:
	var data: ArtifactData
	match kind:
		&"ore":
			data = ArtifactData.new(&"miners_lamp", "Miner's Lamp", "", R.RARE, F.MINERS_LAMP,
					Items.color(&"copper"), &"base_ore", 0.0)
		&"crystal":
			data = ArtifactData.new(&"cutters_loupe", "Cutter's Loupe", "", R.RARE, F.CUTTERS_LOUPE,
					Items.color(&"amethyst"), &"base_crystal", 0.0)
		_:
			data = ArtifactData.new(&"mother_lode_map", "Mother Lode Map", "", R.LEGENDARY, F.LODE_MAP,
					Color(0.85, 0.7, 0.45), &"base_all", 0.0)
	data.add = BASE_SHARE[kind]
	_describe_gift(data)
	return data


static func _describe_gift(data: ArtifactData) -> void:
	var share := roundi(data.add * 100.0)
	match data.stat:
		&"base_ore": data.description = "Every ore sells for +%d%% of its base value." % share
		&"base_crystal": data.description = "Every crystal sells for +%d%% of its base value." % share
		&"base_all": data.description = "Every ore and crystal sells for +%d%% of its base value." % share
		_:
			var money: float = Items.DATA[data.item].value * data.add
			data.description = "%s sells for +%d%% of its base value (+$%s)." % [Items.display_name(data.item), share,
					str(roundi(money)) if is_equal_approx(money, roundf(money)) else "%.1f" % money]


static func find(id: StringName) -> ArtifactData:
	for data in all():
		if data.id == id:
			return data
	return null

