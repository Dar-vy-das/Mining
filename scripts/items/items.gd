class_name Items
extends RefCounted
## Valuable resources (ores and crystals). Mining one pays its value in money
## immediately. Blocks name their item in Terrain.BLOCK_DATA ("item").

## min_depth: crystals and ores never generate above this depth (metres).
const DATA := {
	&"quartz": {"name": "Quartz", "value": 20, "material": &"crystal", "color": Color(0.95, 0.9, 1.0), "min_depth": 0},
	&"topaz": {"name": "Topaz", "value": 40, "material": &"crystal", "color": Color(1.0, 0.75, 0.2), "min_depth": 15},
	&"amethyst": {"name": "Amethyst", "value": 60, "material": &"crystal", "color": Color(0.7, 0.4, 0.95), "min_depth": 40},
	&"emerald": {"name": "Emerald", "value": 80, "material": &"crystal", "color": Color(0.2, 0.85, 0.4), "min_depth": 80},
	&"ruby": {"name": "Ruby", "value": 100, "material": &"crystal", "color": Color(0.95, 0.15, 0.3), "min_depth": 130},
	&"sapphire": {"name": "Sapphire", "value": 120, "material": &"crystal", "color": Color(0.2, 0.4, 1.0), "min_depth": 190},
	&"diamond": {"name": "Diamond", "value": 140, "material": &"crystal", "color": Color(0.55, 0.95, 1.0), "min_depth": 260},
	&"black_opal": {"name": "Black Opal", "value": 160, "material": &"crystal", "color": Color(0.45, 0.25, 0.7), "min_depth": 350},
	&"coal": {"name": "Coal", "value": 10, "material": &"ore", "color": Color(0.15, 0.15, 0.17), "min_depth": 0},
	&"copper": {"name": "Copper Ore", "value": 20, "material": &"ore", "color": Color(0.85, 0.48, 0.25), "min_depth": 10},
	&"iron": {"name": "Iron Ore", "value": 30, "material": &"ore", "color": Color(0.52, 0.26, 0.2), "min_depth": 30},
	&"silver": {"name": "Silver Ore", "value": 40, "material": &"ore", "color": Color(0.85, 0.87, 0.9), "min_depth": 80},
	&"gold": {"name": "Gold Ore", "value": 50, "material": &"ore", "color": Color(1.0, 0.82, 0.2), "min_depth": 150},
	&"platinum": {"name": "Platinum Ore", "value": 60, "material": &"ore", "color": Color(0.75, 0.9, 0.95), "min_depth": 250},
}

## Crystals from cheapest to most valuable.
const CRYSTALS: Array[StringName] = [
	&"quartz", &"topaz", &"amethyst", &"emerald", &"ruby", &"sapphire", &"diamond", &"black_opal",
]

## Ores from cheapest to most valuable.
const ORES: Array[StringName] = [&"coal", &"copper", &"iron", &"silver", &"gold", &"platinum"]

## Bars: the blacksmith (Blacksmiths, SmithScreen) smelts BAR_ORES of an ore
## into one bar. A bar takes one cargo slot (its ores took BAR_ORES) and sells
## for its ores' price plus BAR_BONUS. Bar id -> its ore (not coal).
const BARS := {
	&"copper_bar": &"copper", &"iron_bar": &"iron", &"silver_bar": &"silver",
	&"gold_bar": &"gold", &"platinum_bar": &"platinum",
}
const BAR_ORES := 5
const BAR_BONUS := 0.2


## The bar `ore` smelts into (&"" for none, e.g. coal).
static func bar_of(ore: StringName) -> StringName:
	var bar := StringName(String(ore) + "_bar")
	return bar if BARS.has(bar) else &""


static func is_bar(id: StringName) -> bool:
	return BARS.has(id)


static func min_depth(id: StringName) -> int:
	return DATA[id].get("min_depth", 0)


## Crystals allowed at a depth.
static func crystals_at(depth: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in CRYSTALS:
		if min_depth(id) <= depth:
			result.append(id)
	return result


static func display_name(id: StringName) -> String:
	if BARS.has(id):
		return DATA[BARS[id]].name.trim_suffix(" Ore") + " Bar"
	return DATA[id].name


static func color(id: StringName) -> Color:
	if BARS.has(id):
		return DATA[BARS[id]].color
	return DATA[id].color


## Money paid for mining one unit:
##   (base value x (1 + base_<item> + base_<material> + base_all) + income_<item>)
##     x value_<item> x value_<material> x value_all x machine_value
## base_* are the Miner's gifts: shares of the base value, added up (linear,
## however many you own).
## income_<item> are flat bonuses (none yet); value_<item> is the machine's
## per-item multiplier (e.g. Basic: gold x2); the other value_* stats are
## multipliers from artifacts and machines (artifacts add +100% to
## value_<item>, +50% to value_ore / value_crystal / value_all).
## A bar sells for BAR_ORES of its ore, plus BAR_BONUS.
static func value_of(id: StringName, stats: StatBlock) -> int:
	if BARS.has(id):
		return roundi(BAR_ORES * value_of(BARS[id], stats) * (1.0 + BAR_BONUS))
	var def: Dictionary = DATA[id]
	var base_share := stats.get_value(StringName("base_" + id)) + stats.get_value(StringName("base_" + def.material)) \
			+ stats.get_value(&"base_all")
	var flat: float = def.value * (1.0 + base_share) + stats.get_value(StringName("income_" + id))
	var mult := stats.get_value(StringName("value_" + id)) * stats.get_value(StringName("value_" + def.material)) * stats.get_value(&"value_all") \
			* stats.get_value(&"machine_value")
	return maxi(1, roundi(flat * mult))
