extends Node
## Autoload "Profile": progress kept between runs — banked money, Workshop
## upgrades (passive machine bonuses bought before a dive) and records.

signal changed

const SAVE_PATH := "user://profile.json"

## Passive upgrades bought in the Workshop. cost = base_cost * (level + 1).
const UPGRADES := {
	&"armor": {"name": "Armor Plating", "desc": "+10 max hull", "stat": &"max_hull", "add": 10.0, "mult": 0.0, "max": 5, "cost": 80},
	&"tank": {"name": "Bigger Tank", "desc": "+10 max fuel", "stat": &"max_fuel", "add": 10.0, "mult": 0.0, "max": 5, "cost": 80},
	&"bits": {"name": "Drill Bits", "desc": "+8% dig speed", "stat": &"drill_power", "add": 0.0, "mult": 0.08, "max": 5, "cost": 120},
	&"engine": {"name": "Tuned Engine", "desc": "-6% fuel use", "stat": &"fuel_use", "add": 0.0, "mult": -0.06, "max": 5, "cost": 120},
	&"hold": {"name": "Cargo Hold", "desc": "+10 cargo space", "stat": &"cargo_capacity", "add": 10.0, "mult": 0.0, "max": 5, "cost": 120},
	&"lens": {"name": "Appraiser's Lens", "desc": "+8% sell prices", "stat": &"sell_value", "add": 0.0, "mult": 0.08, "max": 5, "cost": 160},
}

## Set false (e.g. in tests) to keep the profile in memory only.
var persist := true

var money := 0
var best_depth := 0
var runs := 0
var upgrades: Dictionary = {}  # StringName -> level


func _ready() -> void:
	load_profile()


func upgrade_level(id: StringName) -> int:
	return upgrades.get(id, 0)


func upgrade_cost(id: StringName) -> int:
	return UPGRADES[id].cost * (upgrade_level(id) + 1)


func can_buy(id: StringName) -> bool:
	return upgrade_level(id) < UPGRADES[id].max and money >= upgrade_cost(id)


func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	money -= upgrade_cost(id)
	upgrades[id] = upgrade_level(id) + 1
	save_profile()
	changed.emit()
	return true


## Applies Workshop upgrades to a machine's stats at the start of a run.
func apply_upgrades(stats: StatBlock) -> void:
	for id: StringName in UPGRADES:
		var def: Dictionary = UPGRADES[id]
		for i in upgrade_level(id):
			stats.add_modifier(def.stat, def.add, def.mult, &"workshop")


## Keeps the money left at the end of a run and records stats.
func bank_run(run_money: int, depth: int) -> void:
	money += run_money
	best_depth = maxi(best_depth, depth)
	runs += 1
	save_profile()
	changed.emit()


func load_profile() -> void:
	if not persist:
		return
	var data := SaveSystem.load_data(SAVE_PATH, {"money": 0, "crystals": 0, "best_depth": 0, "runs": 0, "upgrades": {}})
	money = int(data.money) + int(data.crystals) * 10  # older saves stored crystals
	best_depth = int(data.best_depth)
	runs = int(data.runs)
	upgrades.clear()
	for id in data.upgrades:
		if UPGRADES.has(StringName(id)):
			upgrades[StringName(id)] = int(data.upgrades[id])
	changed.emit()


func save_profile() -> void:
	if not persist:
		return
	var saved_upgrades := {}
	for id: StringName in upgrades:
		saved_upgrades[String(id)] = upgrades[id]
	SaveSystem.save_data(SAVE_PATH, {
		"money": money, "best_depth": best_depth, "runs": runs, "upgrades": saved_upgrades})
