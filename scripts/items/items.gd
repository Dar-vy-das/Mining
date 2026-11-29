class_name Items
extends RefCounted
## Resources the machine collects into its cargo hold and sells at shops.
## Blocks name their item in Terrain.BLOCK_DATA ("item").

## min_depth: crystals and ores never generate above this depth (metres).
const DATA := {
	&"clay": {"name": "Clay", "value": 1, "material": &"soil", "color": Color(0.66, 0.42, 0.3)},
	&"stone": {"name": "Stone", "value": 2, "material": &"rock", "color": Color(0.55, 0.55, 0.58)},
	&"granite": {"name": "Granite", "value": 5, "material": &"rock", "color": Color(0.6, 0.4, 0.45)},
	&"quartz": {"name": "Quartz", "value": 8, "material": &"crystal", "color": Color(0.95, 0.9, 1.0), "min_depth": 0},
	&"topaz": {"name": "Topaz", "value": 14, "material": &"crystal", "color": Color(1.0, 0.75, 0.2), "min_depth": 15},
	&"amethyst": {"name": "Amethyst", "value": 25, "material": &"crystal", "color": Color(0.7, 0.4, 0.95), "min_depth": 40},
	&"emerald": {"name": "Emerald", "value": 45, "material": &"crystal", "color": Color(0.2, 0.85, 0.4), "min_depth": 80},
	&"ruby": {"name": "Ruby", "value": 70, "material": &"crystal", "color": Color(0.95, 0.15, 0.3), "min_depth": 130},
	&"sapphire": {"name": "Sapphire", "value": 110, "material": &"crystal", "color": Color(0.2, 0.4, 1.0), "min_depth": 190},
	&"diamond": {"name": "Diamond", "value": 180, "material": &"crystal", "color": Color(0.55, 0.95, 1.0), "min_depth": 260},
	&"black_opal": {"name": "Black Opal", "value": 300, "material": &"crystal", "color": Color(0.45, 0.25, 0.7), "min_depth": 350},
	&"coal": {"name": "Coal", "value": 3, "material": &"ore", "color": Color(0.15, 0.15, 0.17), "min_depth": 0},
	&"copper": {"name": "Copper Ore", "value": 6, "material": &"ore", "color": Color(0.85, 0.48, 0.25), "min_depth": 10},
	&"iron": {"name": "Iron Ore", "value": 10, "material": &"ore", "color": Color(0.52, 0.26, 0.2), "min_depth": 30},
	&"silver": {"name": "Silver Ore", "value": 22, "material": &"ore", "color": Color(0.85, 0.87, 0.9), "min_depth": 80},
	&"gold": {"name": "Gold Ore", "value": 40, "material": &"ore", "color": Color(1.0, 0.82, 0.2), "min_depth": 150},
	&"platinum": {"name": "Platinum Ore", "value": 75, "material": &"ore", "color": Color(0.75, 0.9, 0.95), "min_depth": 250},
}

## Crystals from cheapest to most valuable.
const CRYSTALS: Array[StringName] = [
	&"quartz", &"topaz", &"amethyst", &"emerald", &"ruby", &"sapphire", &"diamond", &"black_opal",
]

## Ores from cheapest to most valuable.
const ORES: Array[StringName] = [&"coal", &"copper", &"iron", &"silver", &"gold", &"platinum"]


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
	return DATA[id].name


static func color(id: StringName) -> Color:
	return DATA[id].color


## Sell price of one unit, including the player's sell-value bonuses.
static func sell_value(id: StringName, stats: StatBlock) -> int:
	var def: Dictionary = DATA[id]
	var mult := stats.get_value(&"sell_value") * stats.get_value(StringName("value_" + def.material))
	return maxi(1, roundi(def.value * mult))


## Total sell price of everything in the inventory.
static func cargo_value(cargo: Inventory, stats: StatBlock) -> int:
	var total := 0
	for id: StringName in cargo.ids():
		total += sell_value(id, stats) * cargo.count(id)
	return total
