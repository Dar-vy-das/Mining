extends Node
## Autoload "Profile": records kept between runs (best depth, runs played)
## and the machine picked on the start screen. There is no permanent
## progression: every run starts from scratch.

signal changed

const SAVE_PATH := "user://profile.json"

## Set false (e.g. in tests) to keep the profile in memory only.
var persist := true

var best_depth := 0
var runs := 0
## Machine used for the next dive (MachineData.id).
var machine: StringName = &"basic"


func _ready() -> void:
	load_profile()


func selected_machine() -> MachineData:
	return MachineData.find(machine)


func select_machine(machine_id: StringName) -> void:
	machine = machine_id
	save_profile()
	changed.emit()


## Records the result of a finished run.
func record_run(depth: int) -> void:
	best_depth = maxi(best_depth, depth)
	runs += 1
	save_profile()
	changed.emit()


func load_profile() -> void:
	if not persist:
		return
	var data := SaveSystem.load_data(SAVE_PATH, {"best_depth": 0, "runs": 0, "machine": "basic"})
	best_depth = int(data.best_depth)
	runs = int(data.runs)
	machine = StringName(data.machine)
	changed.emit()


func save_profile() -> void:
	if not persist:
		return
	SaveSystem.save_data(SAVE_PATH, {"best_depth": best_depth, "runs": runs, "machine": String(machine)})
