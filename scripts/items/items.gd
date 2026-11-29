class_name Items
extends RefCounted
## Resources the machine collects into its cargo hold and sells at shops.
## Blocks name their item in Terrain.BLOCK_DATA ("item").

const DATA := {
	&"clay": {"name": "Clay", "value": 1, "material": &"soil", "color": Color(0.66, 0.42, 0.3)},
	&"stone": {"name": "Stone", "value": 2, "material": &"rock", "color": Color(0.55, 0.55, 0.58)},
	&"granite": {"name": "Granite", "value": 5, "material": &"rock", "color": Color(0.6, 0.4, 0.45)},
	&"quartz": {"name": "Quartz", "value": 8, "material": &"crystal", "color": Color(0.95, 0.9, 1.0)},
	&"amethyst": {"name": "Amethyst", "value": 20, "material": &"crystal", "color": Color(0.7, 0.4, 0.95)},
	&"ruby": {"name": "Ruby", "value": 50, "material": &"crystal", "color": Color(0.95, 0.15, 0.3)},
	&"diamond": {"name": "Diamond", "value": 120, "material": &"crystal", "color": Color(0.55, 0.95, 1.0)},
}

const CRYSTALS: Array[StringName] = [&"quartz", &"amethyst", &"ruby", &"diamond"]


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
