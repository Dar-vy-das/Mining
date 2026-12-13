class_name UpgradeData
extends Resource
## A car part sold in shop caves. Parts are unique to each car: every
## UpgradeData in res://data/parts/<machine id>/ is loaded for that machine
## (sorted by `order`). Each level bought adds `add` and `mult` to `stat` on
## the car (see StatBlock). Parts last for the run only.
## COMMON parts are basic stat upgrades with several levels. RARE parts are
## drastic one-offs (one level). LEGENDARY parts are the wildest one-offs,
## always shown foiled (looks only) and only in a shop's wild slot. Upgrades
## are linear: every level adds the same. See ShopScreen for stock and prices.

enum Rarity { COMMON, RARE, LEGENDARY }

const RARITY_NAME: Array[String] = ["COMMON", "RARE", "LEGENDARY"]
## Shop colours: common gray, rare blue, legendary gold.
const RARITY_COLOR: Array[Color] = [Color(0.7, 0.72, 0.75), Color(0.3, 0.6, 1.0), Color(1.0, 0.72, 0.15)]

const PARTS_DIR := "res://data/parts/"

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var order := 0
@export var color := Color(0.8, 0.8, 0.8)
@export var rarity := Rarity.COMMON
## Player stat changed per level, e.g. &"drill_power".
@export var stat: StringName
@export var add := 0.0
@export var mult := 0.0
## How many times the part can be fitted (rare and legendary parts: usually
## once); 0 = no limit. The price depends on the shop and the rarity (ShopScreen.price()).
@export var levels := 1
## A part that must be fitted first for this one to turn up in shops (&"": none).
@export var requires: StringName

## The playstyles' key parts (drilling, flying, driving); every path part
## requires one of them. Once one is fitted the others never turn up again
## (ShopScreen._can_fit), so a run follows one playstyle.
const KEY_PARTS: Array[StringName] = [&"long_drill", &"helicopter_wings", &"spiked_wheels"]


## The key part fitted this run, or &"" while no playstyle is chosen.
static func chosen_playstyle() -> StringName:
	for id in KEY_PARTS:
		if Run.upgrade_level(id) > 0:
			return id
	return &""
## Only for machines that run on fuel (fuel savings and refills).
@export var fuel_only := false
## Only stocked once this item can be dug (Run.depth >= Items.min_depth), e.g.
## the Gold Pick waits for gold.
@export var needs_item: StringName
## Only for machines that don't run on fuel: the stand-in for a fuel part
## of the same path (so every machine gets 3 commons a path).
@export var no_fuel_only := false
## Show the stat as a percentage (0.5 = "50%") in the shop.
@export var percent := false


func max_level() -> int:
	return levels


func is_unlimited() -> bool:
	return levels <= 0


func is_maxed(level: int) -> bool:
	return not is_unlimited() and level >= max_level()


## A one-off part (rare or legendary): one level, bought once.
func is_rare() -> bool:
	return rarity != Rarity.COMMON


func is_legendary() -> bool:
	return rarity == Rarity.LEGENDARY


func rarity_name() -> String:
	return RARITY_NAME[rarity]


func rarity_color() -> Color:
	return RARITY_COLOR[rarity]


## The parts of a machine (none if it has no parts folder).
static func load_for(machine_id: StringName) -> Array[UpgradeData]:
	var result: Array[UpgradeData] = []
	var dir := PARTS_DIR + String(machine_id) + "/"
	if machine_id == &"" or not DirAccess.dir_exists_absolute(dir):
		return result
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres") or file.ends_with(".res"):
			var data := load(dir + file) as UpgradeData
			if data:
				result.append(data)
	result.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.order < b.order)
	return result
