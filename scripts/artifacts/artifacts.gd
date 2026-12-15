class_name Artifacts
extends RefCounted
## The ground artifacts (relics), each unique (found at most once per run):
## 10 common, 10 rare and 10 legendary shared by every machine, plus 3 / 3 / 3
## for each machine (ArtifactData.machine; Basic: gold and fuel). None of the
## shared ones boosts a single ore or crystal: those are the Miner's gifts
## (see below).
## Shared COMMON:
##   Gravedigger Shovel (+$ per dirt / clay), Rock Crusher (+$ per stone /
##   granite), Canary Cage (stone drops coal), Emergency Kit (first visit to a
##   shop repairs), Miner's Lamp / Cutter's Loupe (ores / crystals +BASE_SHARE
##   of their base value), Welding Torch (a relic block dug repairs), Scrap
##   Satchel (+cargo), Crash Helmet (less fall damage), Raffle Ticket (the
##   lucky wheel pays double).
## Shared RARE:
##   Junk Totem / Crystal Jar (ores / crystals +50%), Idol Scale (crystals
##   drop a second gem), 5 Year Warranty (free repairs), Miner's Bell (more
##   gifts on offer), Haggler's Horn (cheaper parts), Cargo Compactor
##   (crystals ride free), Loyalty Card (shops stock more), Restock Token (one
##   free reroll of each shop's parts), Tip Jar (each new shop pays for every
##   shop visited).
## Shared LEGENDARY:
##   Encore Horn (the wheel and the gambler pay double), Echo Idol (the
##   next ECHO_FINDS artifacts found each bring another), Molten Blower (ores and crystals +50%), Mother Lode Map (arrow to the
##   nearest relic block), Rigged Wheel (the wheel lands on its jackpot),
##   X-Ray Goggles (see the gambler's nugget), Old Miner's Pick (every gift on
##   offer is foiled), All-Seeing Eye (an eye totem shows the next one and
##   points at it), Phoenix Feather (a chance to come back from a crash or an
##   empty tank, once), Twin Gift (take two of the miner's gifts).
## Basic only (gold and fuel):
##   COMMON Lucky Dice (any block may drop gold), Gold Pan (gold +50%), Coal
##   Stoker (mining coal gives fuel); RARE Gas Card (free fill-ups), Twin
##   Nugget Charm (more double gold), Gold Hopper (gold rides free); LEGENDARY
##   Gold Reserve (an empty tank burns a gold), Midas Touch (ore turns to
##   gold), Alchemist's Carburetor (burnt fuel turns into gold nuggets).
## The Miner's gifts (miner_offer) are separate: one relic per ore and crystal
## (ITEM_FORMS: Coal Burning Skull, Gold Spiked Helmet, ...), never in the
## ground, owned any number of times, each adds BASE_SHARE.item of that item's
## base value; one in every offer is foiled (all of them with the Old Miner's
## Pick).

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
## Welding Torch: hull repaired by every relic block dug.
const TORCH_REPAIR := 20.0
## Scrap Satchel: more cargo.
const SATCHEL_CARGO := 10.0
## Crash Helmet: share of fall damage taken away.
const HELMET_SAVE := 0.5
## Raffle Ticket: the lucky wheel's prizes are this many times bigger.
const RAFFLE_MULT := 2
## Tip Jar: paid on the first visit to a shop for every shop visited this run.
const TIP_PER_SHOP := 5.0
## Phoenix Feather: chance a crash or an empty tank brings the car back
## (full hull and fuel); the feather burns up when it does.
const PHOENIX_CHANCE := 0.25
## Echo Idol: this many artifacts found after it each bring another one (of
## the same rarity or lower).
const ECHO_FINDS := 2
## Twin Gift: more of the miner's gifts taken.
const TWIN_GIFT_EXTRA := 1
## Gold Pan: gold sells for this much more.
const GOLD_PAN_MULT := 0.5
## Coal Stoker: fuel from every coal block mined.
const STOKER_FUEL := 2.0
## Twin Nugget Charm: more chance a gold ore drops one more.
const TWIN_NUGGET_CHANCE := 0.25
## Gold Reserve: fuel a cargo gold burns for when the tank runs dry.
const RESERVE_FUEL := 50.0
## Midas Touch: chance a mined ore (not gold) drops as gold.
const MIDAS_CHANCE := 0.15
## Alchemist's Carburetor: a gold nugget for every this much fuel burned.
const CARBURETOR_FUEL := 50.0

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
## and by the ground relics for ores and crystals.
const BASE_SHARE := {&"item": 0.4, &"ore": 0.2, &"crystal": 0.2}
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


## Every ground artifact (the Miner's gifts are not among them), every
## machine's own included (see ArtifactManager.fits).
static func all() -> Array[ArtifactData]:
	if not _all.is_empty():
		return _all
	var gold := Items.color(&"gold")
	# Shared common.
	_relic(&"gravedigger_shovel", "Gravedigger Shovel", "+$%d for every dirt or clay block." % SOIL_MONEY,
			R.COMMON, F.GRAVEDIGGER_SHOVEL, Color(0.55, 0.36, 0.2), &"money_per_soil", SOIL_MONEY)
	_relic(&"rock_crusher", "Rock Crusher", "+$%d for every rock block (ore and gems in rock too)." % ROCK_MONEY,
			R.COMMON, F.ROCK_CRUSHER, Color(0.45, 0.45, 0.48), &"money_per_rock", ROCK_MONEY)
	_relic(&"canary_cage", "Canary Cage", "Every stone block you dig has a %d%% chance to drop a lump of coal." % roundi(COAL_CHANCE * 100.0),
			R.COMMON, F.CANARY_CAGE, Items.color(&"coal"), &"coal_chance", COAL_CHANCE)
	_relic(&"emergency_kit", "Emergency Kit", "The first visit to each shop repairs %d hull." % roundi(KIT_REPAIR),
			R.COMMON, F.EMERGENCY_KIT, Color(0.85, 0.15, 0.12), &"shop_repair", KIT_REPAIR)
	_all.append(_base_relic(&"ore"))
	_all.append(_base_relic(&"crystal"))
	_relic(&"welding_torch", "Welding Torch", "Every relic block you dig repairs %d hull." % roundi(TORCH_REPAIR),
			R.COMMON, F.WELDING_TORCH, Color(0.4, 0.75, 1.0), &"relic_repair", TORCH_REPAIR)
	_relic(&"scrap_satchel", "Scrap Satchel", "+%d cargo." % roundi(SATCHEL_CARGO),
			R.COMMON, F.SCRAP_SATCHEL, Color(0.5, 0.4, 0.25), &"cargo", SATCHEL_CARGO)
	_relic(&"crash_helmet", "Crash Helmet", "Falls deal %d%% less damage." % roundi(HELMET_SAVE * 100.0),
			R.COMMON, F.CRASH_HELMET, Color(0.9, 0.3, 0.15), &"fall_damage", 0.0, -HELMET_SAVE)
	_relic(&"raffle_ticket", "Raffle Ticket", "The lucky wheel's prizes are doubled.",
			R.COMMON, F.RAFFLE_TICKET, Color(1.0, 0.4, 0.55), &"wheel_raffle", 1.0)
	# Shared rare.
	_relic(&"junk_totem", "Junk Totem", "All ores sell for +50%.",
			R.RARE, F.JUNK_TOTEM, Items.color(&"copper"), &"value_ore", 0.0, TYPE_MULT)
	_relic(&"crystal_jar", "Crystal Jar", "All crystals sell for +50%.",
			R.RARE, F.CRYSTAL_JAR, Items.color(&"amethyst"), &"value_crystal", 0.0, TYPE_MULT)
	_relic(&"idol_scale", "Idol Scale", "Every mined crystal has a %d%% chance to drop a second gem." % roundi(GEM_DOUBLE_CHANCE * 100.0),
			R.RARE, F.IDOL_SCALE, Color(0.85, 0.62, 0.25), &"gem_double", GEM_DOUBLE_CHANCE)
	_relic(&"five_year_warranty", "5 Year Warranty", "Repairs at repair shops are free.",
			R.RARE, F.WARRANTY, Color(0.3, 1.0, 0.95), &"free_repair", 1.0)
	_relic(&"miners_bell", "Miner's Bell", "The old miner offers %d gifts to choose from instead of %d." % [MINER_OFFER + BELL_EXTRA, MINER_OFFER],
			R.RARE, F.MINERS_BELL, Color(0.85, 0.65, 0.3), &"miner_offer_extra", BELL_EXTRA)
	_relic(&"hagglers_horn", "Haggler's Horn", "Shop parts cost %d%% less." % roundi(HAGGLE_DISCOUNT * 100.0),
			R.RARE, F.HAGGLERS_HORN, Color(0.95, 0.75, 0.3), &"shop_discount", HAGGLE_DISCOUNT)
	_relic(&"cargo_compactor", "Cargo Compactor", "Crystals take no cargo room.",
			R.RARE, F.CARGO_COMPACTOR, Items.color(&"amethyst"), &"crystal_cargo_free", 1.0)
	_relic(&"loyalty_card", "Loyalty Card", "Shops stock more: 3 common parts, a rare part and a rare-or-legendary part.",
			R.RARE, F.LOYALTY_CARD, Color(1.0, 0.3, 0.65), &"shop_stock", 1.0)
	_relic(&"restock_token", "Restock Token", "Every shop can restock its parts once, for free.",
			R.RARE, F.RESTOCK_TOKEN, Color(0.4, 0.9, 0.5), &"shop_restock", 1.0)
	_relic(&"tip_jar", "Tip Jar", "The first visit to each shop pays $%d for every shop visited this run." % roundi(TIP_PER_SHOP),
			R.RARE, F.TIP_JAR, Color(0.5, 1.0, 0.55), &"shop_tip", TIP_PER_SHOP)
	_relic(&"safecrackers_stethoscope", "Safecracker's Stethoscope", "The vault crack pays double.",
			R.RARE, F.STETHOSCOPE, Color(0.85, 0.9, 0.95), &"vault_double", 1.0)
	_relic(&"bottomless_sack", "Bottomless Loot Sack", "Smash & Grab pays double.",
			R.RARE, F.LOOT_SACK, Color(1.0, 0.82, 0.25), &"grab_double", 1.0)
	# Shared legendary.
	_relic(&"molten_blower", "Molten Blower", "All ores and crystals sell for +50%.",
			R.LEGENDARY, F.BLOWER, Color(1.0, 0.45, 0.1), &"value_all", 0.0, ALL_MULT)
	_relic(&"mother_lode_map", "Mother Lode Map", "An arrow points to the nearest relic block below.",
			R.LEGENDARY, F.LODE_MAP, Color(0.85, 0.7, 0.45), &"relic_compass", 1.0)
	_relic(&"rigged_wheel", "Rigged Wheel", "The lucky wheel always lands on its jackpot.",
			R.LEGENDARY, F.RIGGED_WHEEL, Color(1.0, 0.25, 0.6), &"wheel_rigged", 1.0)
	_relic(&"xray_goggles", "X-Ray Goggles", "See the gambler's nugget through his cans.",
			R.LEGENDARY, F.XRAY_GOGGLES, Color(0.4, 1.0, 0.45), &"gambler_xray", 1.0)
	_relic(&"old_miners_pick", "Old Miner's Pick", "Every gift the old miner offers is rainbow foiled (+25%).",
			R.LEGENDARY, F.MINERS_PICK, Color(0.75, 0.7, 0.65), &"miner_foil_all", 1.0)
	_relic(&"all_seeing_eye", "All-Seeing Eye", "Standing at an eye totem shows the nearest other eye, and an arrow points to it.",
			R.LEGENDARY, F.ALL_SEEING_EYE, Color(1.0, 0.8, 0.3), &"eye_sight", 1.0)
	_relic(&"phoenix_feather", "Phoenix Feather", "A crash or an empty tank has a %d%% chance to bring you back with a full hull and tank. Burns up when it does." % roundi(PHOENIX_CHANCE * 100.0),
			R.LEGENDARY, F.PHOENIX_FEATHER, Color(1.0, 0.5, 0.15), &"phoenix", PHOENIX_CHANCE)
	_relic(&"twin_gift", "Twin Gift", "Take %d of the old miner's gifts instead of 1." % (1 + TWIN_GIFT_EXTRA),
			R.LEGENDARY, F.TWIN_GIFT, Color(0.95, 0.35, 0.3), &"miner_picks_extra", TWIN_GIFT_EXTRA)
	_relic(&"encore_horn", "Encore Horn", "The lucky wheel and the gambler pay double.",
			R.LEGENDARY, F.ENCORE_HORN, Color(0.95, 0.75, 0.3), &"games_double", 1.0)
	_relic(&"echo_idol", "Echo Idol", "The next %d artifacts you find each bring another one along (same rarity or lower)." % ECHO_FINDS,
			R.LEGENDARY, F.ECHO_IDOL, Color(0.55, 0.85, 0.8), &"echo_finds", ECHO_FINDS)
	# Basic machine: gold and fuel.
	_relic(&"lucky_dice", "Lucky Dice", "Every block you dig has a %d%% chance to drop a gold nugget." % roundi(LUCKY_CHANCE * 100.0),
			R.COMMON, F.LUCKY_DICE, Color(0.95, 0.92, 0.85), &"lucky_chance", LUCKY_CHANCE, 0.0, &"basic")
	_relic(&"gold_pan", "Gold Pan", "Gold sells for +%d%%." % roundi(GOLD_PAN_MULT * 100.0),
			R.COMMON, F.GOLD_PAN, gold, &"value_gold", 0.0, GOLD_PAN_MULT, &"basic")
	_relic(&"coal_stoker", "Coal Stoker", "Every coal ore you mine gives +%d fuel." % roundi(STOKER_FUEL),
			R.COMMON, F.COAL_STOKER, Items.color(&"coal"), &"fuel_per_coal", STOKER_FUEL, 0.0, &"basic")
	_relic(&"gas_card", "Gas Card", "Fill-ups at gas stations are free.",
			R.RARE, F.GAS_CARD, Color(1.0, 0.45, 0.1), &"free_fuel", 1.0, 0.0, &"basic")
	_relic(&"twin_nugget_charm", "Twin Nugget Charm", "+%d%% chance a gold ore drops one more." % roundi(TWIN_NUGGET_CHANCE * 100.0),
			R.RARE, F.TWIN_NUGGET, gold, &"double_gold", TWIN_NUGGET_CHANCE, 0.0, &"basic")
	_relic(&"gold_hopper", "Gold Hopper", "Gold takes no cargo room.",
			R.RARE, F.GOLD_HOPPER, gold, &"gold_cargo_free", 1.0, 0.0, &"basic")
	_relic(&"gold_reserve", "Gold Reserve", "When the tank runs dry, a gold from your cargo burns for %d fuel." % roundi(RESERVE_FUEL),
			R.LEGENDARY, F.GOLD_RESERVE, gold, &"gold_reserve", RESERVE_FUEL, 0.0, &"basic")
	_relic(&"midas_touch", "Midas Touch", "Every ore you mine has a %d%% chance to drop as gold." % roundi(MIDAS_CHANCE * 100.0),
			R.LEGENDARY, F.MIDAS_TOUCH, gold, &"midas_chance", MIDAS_CHANCE, 0.0, &"basic")
	_relic(&"alchemists_carburetor", "Alchemist's Carburetor", "Every %d fuel burned, a gold nugget pops out." % roundi(CARBURETOR_FUEL),
			R.LEGENDARY, F.CARBURETOR, gold, &"carburetor_fuel", CARBURETOR_FUEL, 0.0, &"basic")
	return _all


static func _relic(id: StringName, display_name: String, description: String, rarity: R, form: F, color: Color,
		stat: StringName, add: float, mult := 0.0, machine := &"") -> void:
	var data := ArtifactData.new(id, display_name, description, rarity, form, color, stat, mult)
	data.add = add
	data.machine = machine
	_all.append(data)


## The Miner's `count` gifts (MINER_OFFER, more with the Miner's Bell) to
## choose from at a depth: relics for different items found down to
## MINER_LOOKAHEAD below, one of them foiled (RAINBOW: +25%; all of them
## with `foil_all`, the Old Miner's Pick).
static func miner_offer(rng: RandomNumberGenerator, depth: int, count := MINER_OFFER, foil_all := false) -> Array[ArtifactData]:
	var items: Array[StringName] = []
	for item: StringName in Items.CRYSTALS + Items.ORES:
		if Items.min_depth(item) <= depth + MINER_LOOKAHEAD:
			items.append(item)
	var offer: Array[ArtifactData] = []
	while offer.size() < count and not items.is_empty():
		offer.append(miner_gift(items.pop_at(rng.randi_range(0, items.size() - 1))))
	var foiled := offer[rng.randi_range(0, offer.size() - 1)]
	for data in offer:
		if foil_all or data == foiled:
			set_foil(data, ArtifactData.Foil.RAINBOW)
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


## A ground relic adding a share of the base value: kind &"ore" or &"crystal".
static func _base_relic(kind: StringName) -> ArtifactData:
	var data: ArtifactData
	if kind == &"ore":
		data = ArtifactData.new(&"miners_lamp", "Miner's Lamp", "", R.COMMON, F.MINERS_LAMP,
				Items.color(&"copper"), &"base_ore", 0.0)
	else:
		data = ArtifactData.new(&"cutters_loupe", "Cutter's Loupe", "", R.COMMON, F.CUTTERS_LOUPE,
				Items.color(&"amethyst"), &"base_crystal", 0.0)
	data.add = BASE_SHARE[kind]
	_describe_gift(data)
	return data


static func _describe_gift(data: ArtifactData) -> void:
	var share := roundi(data.add * 100.0)
	match data.stat:
		&"base_ore": data.description = "Every ore sells for +%d%% of its base value." % share
		&"base_crystal": data.description = "Every crystal sells for +%d%% of its base value." % share
		_:
			var money: float = Items.DATA[data.item].value * data.add
			data.description = "%s sells for +%d%% of its base value (+$%s)." % [Items.display_name(data.item), share,
					str(roundi(money)) if is_equal_approx(money, roundf(money)) else "%.1f" % money]


static func find(id: StringName) -> ArtifactData:
	for data in all():
		if data.id == id:
			return data
	return null

