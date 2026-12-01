extends Node
## Autoload "Profile": progress kept between runs — banked artifacts, relics
## (permanent machine upgrades bought with artifacts in the Workshop) and records.
## Money only matters within a run and is not kept.

signal changed

const SAVE_PATH := "user://profile.json"

## Relics: permanent upgrades bought with artifacts. cost = base_cost * (level + 1).
const UPGRADES := {
	&"relic_plating": {"name": "Ancient Plating", "desc": "+15% max hull", "stat": &"max_hull", "add": 0.0, "mult": 0.15, "max": 5, "cost": 1},
	&"relic_tank": {"name": "Bottomless Flask", "desc": "+15% max fuel", "stat": &"max_fuel", "add": 0.0, "mult": 0.15, "max": 5, "cost": 1},
	&"relic_drill": {"name": "Runic Drill", "desc": "+10% drill power", "stat": &"drill_power", "add": 0.0, "mult": 0.1, "max": 5, "cost": 2},
	&"relic_tome": {"name": "Miner's Tome", "desc": "+15% XP", "stat": &"xp_gain", "add": 0.0, "mult": 0.15, "max": 5, "cost": 2},
	&"relic_idol": {"name": "Golden Idol", "desc": "+10% all prices", "stat": &"value_all", "add": 0.0, "mult": 0.1, "max": 5, "cost": 3},
}

## Set false (e.g. in tests) to keep the profile in memory only.
var persist := true

## Artifacts found in runs; spent on relic upgrades.
var artifacts := 0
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
	return upgrade_level(id) < UPGRADES[id].max and artifacts >= upgrade_cost(id)


func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	artifacts -= upgrade_cost(id)
	upgrades[id] = upgrade_level(id) + 1
	save_profile()
	changed.emit()
	return true


## Applies relics to a machine's stats at the start of a run.
func apply_upgrades(stats: StatBlock) -> void:
	for id: StringName in UPGRADES:
		var def: Dictionary = UPGRADES[id]
		for i in upgrade_level(id):
			stats.add_modifier(def.stat, def.add, def.mult, &"workshop")


## Keeps the artifacts found in a run and records stats.
func bank_run(run_artifacts: int, depth: int) -> void:
	artifacts += run_artifacts
	best_depth = maxi(best_depth, depth)
	runs += 1
	save_profile()
	changed.emit()


func load_profile() -> void:
	if not persist:
		return
	var data := SaveSystem.load_data(SAVE_PATH, {"artifacts": 0, "best_depth": 0, "runs": 0, "upgrades": {}})
	artifacts = int(data.artifacts)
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
		"artifacts": artifacts, "best_depth": best_depth, "runs": runs, "upgrades": saved_upgrades})
