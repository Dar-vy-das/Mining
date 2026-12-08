class_name UpgradeData
extends Resource
## A car part sold in shop caves. Parts are unique to each car: every
## UpgradeData in res://data/parts/<machine id>/ is loaded for that machine
## (sorted by `order`). Each level bought adds `add` and `mult` to `stat` on
## the car (see StatBlock). Parts last for the run only.
## COMMON parts are basic stat upgrades with several levels. RARE parts are
## drastic one-offs (one level). LEGENDARY parts are wilder one-offs that only
## turn up in a shop's foil slot. See ShopScreen for what each shop stocks.
## A FOIL copy of a part also fits its foil bonus (foil_effect()).

enum Rarity { COMMON, RARE, LEGENDARY }

const RARITY_NAME: Array[String] = ["COMMON", "RARE", "LEGENDARY"]
const RARITY_COLOR: Array[Color] = [Color(0.85, 0.8, 0.7), Color(0.3, 1, 0.95), Color(1, 0.72, 0.15)]
## Share of one level's effect a foil copy adds on top, unless the part
## sets its own foil bonus.
const FOIL_SHARE := 0.5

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
@export_group("Foil")
## Extra bonus a foil copy fits. All empty / zero: FOIL_SHARE more of the
## part's own effect. foil_stat empty with an add / mult set: the part's stat.
@export var foil_stat: StringName
@export var foil_add := 0.0
@export var foil_mult := 0.0
## What the foil bonus does, shown in the shop (default "+50% effect").
@export var foil_description := ""


func max_level() -> int:
	return costs.size()


func is_maxed(level: int) -> bool:
	return level >= max_level()


## Price of the next level after `level`, or -1 when maxed.
func cost(level: int) -> int:
	return -1 if is_maxed(level) else costs[level]


## A one-off part (rare or legendary): one level, bought once.
func is_rare() -> bool:
	return rarity != Rarity.COMMON


func is_legendary() -> bool:
	return rarity == Rarity.LEGENDARY


func rarity_name() -> String:
	return RARITY_NAME[rarity]


func rarity_color() -> Color:
	return RARITY_COLOR[rarity]


## The foil bonus as [stat, add, mult].
func foil_effect() -> Array:
	if foil_stat == &"" and foil_add == 0.0 and foil_mult == 0.0:
		return [stat, add * FOIL_SHARE, mult * FOIL_SHARE]
	return [foil_stat if foil_stat != &"" else stat, foil_add, foil_mult]


func foil_text() -> String:
	return foil_description if foil_description != "" else "+%d%% effect" % roundi(FOIL_SHARE * 100.0)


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
