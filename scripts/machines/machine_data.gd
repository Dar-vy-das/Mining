class_name MachineData
extends Resource
## A mining machine the player picks before a dive. Every MachineData in
## res://data/machines/ is loaded automatically (sorted by `order`).

const MACHINE_DIR := "res://data/machines/"

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
## Position in the machine list (lowest first).
@export var order := 0
@export var color := Color(0.96, 0.72, 0.15)
## Whether the machine runs on fuel. If false it never runs out, has no fuel
## bar, no gas stations or shop pump, and no fuel parts (UpgradeData.fuel_only).
@export var uses_fuel := true
## Base stat overrides on top of Player defaults, e.g. {&"max_fuel": 150.0}.
## double_<item> is the chance a mined <item> drops a second one (Basic: gold 50%).
@export var stats: Dictionary = {}
## Price multiplier per item id, applied after flat bonuses,
## e.g. {&"gold": 2.0} doubles gold (stacks with the Miner's Gold Spiked Helmet).
## No machine uses it now.
@export var item_value: Dictionary = {}


## Ability lines shown on the machine card.
func abilities() -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append("Runs on fuel (%d tank)" % int(stats.get(&"max_fuel", 100.0)) if uses_fuel else "No fuel needed")
	for stat: StringName in stats:
		if String(stat).begins_with("double_"):
			var item := StringName(String(stat).trim_prefix("double_"))
			lines.append("%s: %d%% chance to drop twice" % [Items.display_name(item), roundi(float(stats[stat]) * 100.0)])
	for item: StringName in item_value:
		lines.append("%s pays x%s" % [Items.display_name(item), String.num(float(item_value[item]))])
	return lines


static func load_all() -> Array[MachineData]:
	var result: Array[MachineData] = []
	for file in ResourceLoader.list_directory(MACHINE_DIR):
		if file.ends_with(".tres") or file.ends_with(".res"):
			var data := load(MACHINE_DIR + file) as MachineData
			if data:
				result.append(data)
	result.sort_custom(func(a: MachineData, b: MachineData) -> bool: return a.order < b.order)
	return result


## The machine with this id, or the first one if it doesn't exist.
static func find(machine_id: StringName) -> MachineData:
	var all := load_all()
	for data in all:
		if data.id == machine_id:
			return data
	return all[0] if not all.is_empty() else null
