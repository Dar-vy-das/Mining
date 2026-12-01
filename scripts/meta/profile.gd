extends Node
## Autoload "Profile": records kept between runs (best depth, runs played).
## There is no permanent progression: every run starts from scratch.

signal changed

const SAVE_PATH := "user://profile.json"

## Set false (e.g. in tests) to keep the profile in memory only.
var persist := true

var best_depth := 0
var runs := 0


func _ready() -> void:
	load_profile()


## Records the result of a finished run.
func record_run(depth: int) -> void:
	best_depth = maxi(best_depth, depth)
	runs += 1
	save_profile()
	changed.emit()


func load_profile() -> void:
	if not persist:
		return
	var data := SaveSystem.load_data(SAVE_PATH, {"best_depth": 0, "runs": 0})
	best_depth = int(data.best_depth)
	runs = int(data.runs)
	changed.emit()


func save_profile() -> void:
	if not persist:
		return
	SaveSystem.save_data(SAVE_PATH, {"best_depth": best_depth, "runs": runs})
