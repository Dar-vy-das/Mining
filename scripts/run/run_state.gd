extends Node
## Autoload "Run": state of the current run (XP, level, depth, time, outcome).
## Reset at the start of every run by the game scene.

signal xp_changed(xp: float, needed: float, level: int)
signal leveled_up(level: int)
signal ended(reason: String)
signal crystals_changed(crystals: int)
signal keys_changed(keys: int)

var seed := 0
var level := 1
var xp := 0.0
var elapsed := 0.0
var depth := 0
var max_depth := 0
var is_over := false
## Crystals currently held (spendable in events, banked at the end of the run).
var crystals := 0
## Total crystals collected this run.
var crystals_collected := 0
var keys := 0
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
	crystals = 0
	crystals_collected = 0
	keys = 0
	crystals_changed.emit(crystals)
	keys_changed.emit(keys)
	xp_changed.emit(xp, xp_needed(), level)


func _process(delta: float) -> void:
	if not is_over:
		elapsed += delta


## XP required to go from the current level to the next.
func xp_needed(for_level: int = level) -> float:
	var n := for_level - 1
	return 15.0 + n * 12.0 + pow(n, 1.6) * 3.0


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


func add_crystals(amount: int) -> void:
	if is_over or amount <= 0:
		return
	crystals += amount
	crystals_collected += amount
	crystals_changed.emit(crystals)


func spend_crystals(amount: int) -> bool:
	if amount > crystals:
		return false
	crystals -= amount
	crystals_changed.emit(crystals)
	return true


func add_key() -> void:
	keys += 1
	keys_changed.emit(keys)


func use_key() -> bool:
	if keys <= 0:
		return false
	keys -= 1
	keys_changed.emit(keys)
	return true


func end(reason: String) -> void:
	if is_over:
		return
	is_over = true
	end_reason = reason
	ended.emit(reason)
