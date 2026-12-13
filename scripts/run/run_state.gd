extends Node
## Autoload "Run": state of the current run (depth, time, money, artifacts,
## shop upgrades, outcome).
## Reset at the start of every run by the game scene.

signal ended(reason: String)
signal money_changed(money: int)
signal artifacts_changed(artifacts: int)
signal inventory_changed

var seed := 0
var elapsed := 0.0
var depth := 0
var max_depth := 0
var is_over := false
## Money earned from mining this run (only lasts for the run).
var money := 0
## Total money earned this run.
var money_earned := 0
## Artifact blocks dug up this run (each reveals a unique artifact).
var artifacts := 0
## Shop parts bought this run: UpgradeData.id -> level.
var upgrades: Dictionary = {}
## Ores and crystals picked up and not sold yet: item id -> count. Sold at
## the next shop; lost if the run ends.
var inventory: Dictionary = {}
var end_reason := ""
## Ticks spent this run (moves and drill hits, see Ticks).
var ticks := 0


func reset(run_seed: int = 0) -> void:
	seed = run_seed if run_seed != 0 else randi()
	elapsed = 0.0
	depth = 0
	max_depth = 0
	is_over = false
	end_reason = ""
	money = 0
	money_earned = 0
	ticks = 0
	artifacts = 0
	upgrades.clear()
	inventory.clear()
	inventory_changed.emit()
	money_changed.emit(money)
	artifacts_changed.emit(artifacts)


func _process(delta: float) -> void:
	if not is_over:
		elapsed += delta


func update_depth(metres: int) -> void:
	depth = metres
	max_depth = maxi(max_depth, metres)


func add_money(amount: int) -> void:
	if is_over or amount <= 0:
		return
	money += amount
	money_earned += amount
	money_changed.emit(money)


func spend_money(amount: int) -> bool:
	if amount > money:
		return false
	money -= amount
	money_changed.emit(money)
	return true


## Items in the inventory (all kinds together).
func cargo_count() -> int:
	var total := 0
	for item: StringName in inventory:
		total += inventory[item]
	return total


func add_item(item: StringName, amount := 1) -> void:
	if is_over or amount <= 0:
		return
	inventory[item] = inventory.get(item, 0) + amount
	inventory_changed.emit()


## Takes `amount` of `item` out of the inventory (as much as there is).
func remove_item(item: StringName, amount := 1) -> void:
	var left: int = inventory.get(item, 0) - amount
	if left > 0:
		inventory[item] = left
	else:
		inventory.erase(item)
	inventory_changed.emit()


## Empties the inventory and returns what was in it.
func take_inventory() -> Dictionary:
	var taken := inventory
	inventory = {}
	inventory_changed.emit()
	return taken


func upgrade_level(id: StringName) -> int:
	return upgrades.get(id, 0)


func add_artifact(amount: int = 1) -> void:
	if is_over or amount <= 0:
		return
	artifacts += amount
	artifacts_changed.emit(artifacts)


func end(reason: String) -> void:
	if is_over:
		return
	is_over = true
	end_reason = reason
	ended.emit(reason)
