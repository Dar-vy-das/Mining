class_name UpgradeData
extends Resource
## A car part sold in shop caves. Parts are unique to each car: every
## UpgradeData in res://data/parts/<machine id>/ is loaded for that machine
## (sorted by `order`). Each level bought adds `add` and `mult` to `stat` on
## the car (see StatBlock). Parts last for the run only.
## COMMON parts are basic stat upgrades with several levels and are sold in
## every shop. RARE parts are drastic one-offs (one level), and each shop
## only stocks a couple of them (ShopScreen.RARES_PER_SHOP).

enum Rarity { COMMON, RARE }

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
## Price of each level; the number of entries is the max level.
@export var costs: PackedInt32Array = []


func max_level() -> int:
	return costs.size()


func is_maxed(level: int) -> bool:
	return level >= max_level()


## Price of the next level after `level`, or -1 when maxed.
func cost(level: int) -> int:
	return -1 if is_maxed(level) else costs[level]


func is_rare() -> bool:
	return rarity == Rarity.RARE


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
