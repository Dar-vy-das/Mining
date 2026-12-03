class_name UpgradeData
extends Resource
## A machine part sold in shop caves. Every UpgradeData in res://data/upgrades/
## is loaded automatically (sorted by `order`). Each level bought adds `add`
## and `mult` to `stat` on the car (see StatBlock). Levels last for the run only.

const UPGRADE_DIR := "res://data/upgrades/"

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var order := 0
@export var color := Color(0.8, 0.8, 0.8)
## Player stat changed per level, e.g. &"drill_power".
@export var stat: StringName
@export var add := 0.0
@export var mult := 0.0
## Price of each level; the number of entries is the max level.
@export var costs: PackedInt32Array = []
## Only sold for machines that run on fuel (e.g. a bigger fuel tank).
@export var needs_fuel := false


func max_level() -> int:
	return costs.size()


func is_maxed(level: int) -> bool:
	return level >= max_level()


## Price of the next level after `level`, or -1 when maxed.
func cost(level: int) -> int:
	return -1 if is_maxed(level) else costs[level]


func is_for(machine: MachineData) -> bool:
	return not needs_fuel or machine == null or machine.uses_fuel


static func load_all() -> Array[UpgradeData]:
	var result: Array[UpgradeData] = []
	for file in ResourceLoader.list_directory(UPGRADE_DIR):
		if file.ends_with(".tres") or file.ends_with(".res"):
			var data := load(UPGRADE_DIR + file) as UpgradeData
			if data:
				result.append(data)
	result.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.order < b.order)
	return result
