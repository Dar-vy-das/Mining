extends Node
## Autoload "Run": state of the current run (XP, level, depth, time, outcome).
## Reset at the start of every run by the game scene.

signal xp_changed(xp: float, needed: float, level: int)
signal leveled_up(level: int)
signal ended(reason: String)
signal money_changed(money: int)
signal artifacts_changed(artifacts: int)

var seed := 0
var level := 1
var xp := 0.0
var elapsed := 0.0
var depth := 0
var max_depth := 0
var is_over := false
## Money earned from mining this run (only lasts for the run).
var money := 0
## Total money earned this run.
var money_earned := 0
## Artifacts found this run (banked at the end, spent on relics in the Workshop).
var artifacts := 0
var end_reason := ""


func reset(run_seed: int = 0) -> void:
	seed = run_seed if run_seed != 0 else randi()
	level = 1
	xp = 0.0
	elapsed = 0.0
	depth = 0
	max_depth = 0
	is_over = false
	end_reason = ""
	money = 0
	money_earned = 0
	artifacts = 0
	money_changed.emit(money)
	artifacts_changed.emit(artifacts)
	xp_changed.emit(xp, xp_needed(), level)


func _process(delta: float) -> void:
	if not is_over:
		elapsed += delta


## XP required to go from the current level to the next.
func xp_needed(for_level: int = level) -> float:
	var n := for_level - 1
	return 30.0 + n * 25.0 + pow(n, 1.8) * 6.0


func add_xp(amount: float) -> void:
	if is_over or amount <= 0.0:
		return
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		leveled_up.emit(level)
	xp_changed.emit(xp, xp_needed(), level)


## Updates the current depth; returns how many new metres of max depth were reached.
func update_depth(metres: int) -> int:
	depth = metres
	var gained := maxi(0, metres - max_depth)
	max_depth = maxi(max_depth, metres)
	return gained


func add_money(amount: int) -> void:
	if is_over or amount <= 0:
		return
	money += amount
	money_earned += amount
	money_changed.emit(money)


func add_artifact(amount: int = 1) -> void:
	if is_over or amount <= 0:
		return
	artifacts += amount
	artifacts_changed.emit(artifacts)


func spend_money(amount: int) -> bool:
	if amount > money:
		return false
	money -= amount
	money_changed.emit(money)
	return true


func end(reason: String) -> void:
	if is_over:
		return
	is_over = true
	end_reason = reason
	ended.emit(reason)
