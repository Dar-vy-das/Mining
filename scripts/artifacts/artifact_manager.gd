class_name ArtifactManager
extends Node
## The artifacts owned this run. Digging up an artifact block rolls one the
## run doesn't own yet (weighted by rarity; an item's artifact only once the
## run has reached that item's depth) and applies its price bonus.

signal found(data: ArtifactData)

## Paid instead when no artifact is left to find.
const SPARE_VALUE := 100

var owned: Array[ArtifactData] = []

var _rng := RandomNumberGenerator.new()
var _player: Player


func setup(player: Player, run_seed: int) -> void:
	_player = player
	_rng.seed = hash([run_seed, &"artifacts"])


func has(id: StringName) -> bool:
	return owned.any(func(data: ArtifactData) -> bool: return data.id == id)


## Artifacts that can still be dug up now.
func available() -> Array[ArtifactData]:
	var result: Array[ArtifactData] = []
	for data in Artifacts.all():
		if not has(data.id) and data.min_depth <= Run.max_depth:
			result.append(data)
	return result


## A random artifact not owned yet, or null when none is left.
func roll() -> ArtifactData:
	var candidates := available()
	var weights := candidates.map(func(data: ArtifactData) -> float: return ArtifactData.RARITY_WEIGHT[data.rarity])
	var i := WeightedRandom.pick_index(weights, _rng)
	return candidates[i] if i != -1 else null


func grant(data: ArtifactData) -> void:
	if has(data.id):
		return
	owned.append(data)
	_player.stats.add_modifier(data.stat, 0.0, data.mult, data.source())
	found.emit(data)
	Events.publish(&"artifact_found", {"id": data.id})
	Dev.print_line("Artifact: %s (%s) - %s" % [data.display_name, data.rarity_name(), data.description])
