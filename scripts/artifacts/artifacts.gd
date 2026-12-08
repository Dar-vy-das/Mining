class_name Artifacts
extends RefCounted
## The artifact set, the same for every machine. Each is unique (found at
## most once per run):
## - COMMON: one per ore and crystal, that item sells for double (x2).
## - RARE: all ores, or all crystals, sell for +50%.
## - LEGENDARY: ores and crystals both sell for +50%.
## - Fuel: Twin Tanks (RARE) doubles the fuel from fuel cans (they give half
##   without it); Golden Nozzle (COMMON) pays money for every fuel can.
## - Digging: Gravedigger Shovel (COMMON) pays for dirt / clay, Rock Crusher
##   (RARE) for stone / granite, Lucky Dice (COMMON) gives every block dug a
##   LUCKY_CHANCE to pay LUCKY_MONEY. Idol Scale (RARE): a mined crystal has
##   GEM_DOUBLE_CHANCE to drop a second gem.

const F := ArtifactData.Form
const R := ArtifactData.Rarity

## Price bonus of common (single item), rare (one type) and legendary (both types) artifacts.
const ITEM_MULT := 1.0
const TYPE_MULT := 0.5
const ALL_MULT := 0.5
## Twin Tanks: fuel can gain x2 (+100% on fuel_gain). Golden Nozzle: money per fuel can.
const FUEL_GAIN_MULT := 1.0
const FUEL_MONEY := 30.0
## Money per plain block dug: soil (dirt, clay) and rock (stone, granite).
const SOIL_MONEY := 1.0
const ROCK_MONEY := 2.0
## Lucky Dice: chance per block dug to pay LUCKY_MONEY.
const LUCKY_CHANCE := 0.05
const LUCKY_MONEY := 10
## Idol Scale: chance a mined crystal drops a second gem.
const GEM_DOUBLE_CHANCE := 0.2

## Each item's artifact: its form and the word in its name.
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

static var _all: Array[ArtifactData] = []


## Every artifact: commons in item order (crystals, then ores), then rares, then the legendary.
static func all() -> Array[ArtifactData]:
	if _all.is_empty():
		for item: StringName in Items.CRYSTALS + Items.ORES:
			_all.append(_item_artifact(item))
		_all.append(ArtifactData.new(&"junk_totem", "Junk Totem", "All ores sell for +50%.",
				R.RARE, F.JUNK_TOTEM, Items.color(&"copper"), &"value_ore", TYPE_MULT))
		_all.append(ArtifactData.new(&"crystal_fuel_can", "Crystal Fuel Can", "All crystals sell for +50%.",
				R.RARE, F.FUEL_CAN, Items.color(&"amethyst"), &"value_crystal", TYPE_MULT))
		_all.append(ArtifactData.new(&"molten_blower", "Molten Blower", "All ores and crystals sell for +50%.",
				R.LEGENDARY, F.BLOWER, Color(1.0, 0.45, 0.1), &"value_all", ALL_MULT))
		_all.append(ArtifactData.new(&"twin_tanks", "Twin Tanks", "Fuel cans give double fuel.",
				R.RARE, F.TWIN_TANKS, Color(0.8, 0.15, 0.1), &"fuel_gain", FUEL_GAIN_MULT))
		var nozzle := ArtifactData.new(&"golden_nozzle", "Golden Nozzle", "+$%d for every fuel can." % FUEL_MONEY,
				R.COMMON, F.GOLDEN_NOZZLE, Color(1.0, 0.8, 0.25), &"fuel_money", 0.0)
		nozzle.add = FUEL_MONEY
		_all.append(nozzle)
		var shovel := ArtifactData.new(&"gravedigger_shovel", "Gravedigger Shovel", "+$%d for every dirt or clay block (ore and gems in it too)." % SOIL_MONEY,
				R.COMMON, F.GRAVEDIGGER_SHOVEL, Color(0.55, 0.36, 0.2), &"money_per_soil", 0.0)
		shovel.add = SOIL_MONEY
		_all.append(shovel)
		var crusher := ArtifactData.new(&"rock_crusher", "Rock Crusher", "+$%d for every rock block (ore and gems in rock too)." % ROCK_MONEY,
				R.RARE, F.ROCK_CRUSHER, Color(0.45, 0.45, 0.48), &"money_per_rock", 0.0)
		crusher.add = ROCK_MONEY
		_all.append(crusher)
		var dice := ArtifactData.new(&"lucky_dice", "Lucky Dice", "Every block you dig has a %d%% chance to pay $%d." % [roundi(LUCKY_CHANCE * 100.0), LUCKY_MONEY],
				R.COMMON, F.LUCKY_DICE, Color(0.95, 0.92, 0.85), &"lucky_chance", 0.0)
		dice.add = LUCKY_CHANCE
		_all.append(dice)
		var scale := ArtifactData.new(&"idol_scale", "Idol Scale", "Every mined crystal has a %d%% chance to drop a second gem." % roundi(GEM_DOUBLE_CHANCE * 100.0),
				R.RARE, F.IDOL_SCALE, Color(0.85, 0.62, 0.25), &"gem_double", 0.0)
		scale.add = GEM_DOUBLE_CHANCE
		_all.append(scale)
	return _all


static func find(id: StringName) -> ArtifactData:
	for data in all():
		if data.id == id:
			return data
	return null


static func _item_artifact(item: StringName) -> ArtifactData:
	var form: Array = ITEM_FORMS[item]
	var item_name := Items.display_name(item).trim_suffix(" Ore")
	var data := ArtifactData.new(StringName(item + "_" + String(form[1]).to_lower().replace(" ", "_")), "%s %s" % [item_name, form[1]],
			"%s sells for double." % Items.display_name(item), R.COMMON, form[0], Items.color(item),
			StringName("value_" + item), ITEM_MULT)
	data.item = item
	return data
