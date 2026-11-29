extends Skill
## Rock blocks you drill have a 10% chance to hide a geode: a random crystal
## goes into the cargo hold (one of the 3 best crystals for the current depth).

const CHANCE := 0.1


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(payload: Dictionary) -> void:
	if payload.source != &"drill" or Terrain.BLOCK_DATA[payload.block].material != &"rock":
		return
	if randf() >= CHANCE:
		return
	var allowed := Items.crystals_at(Run.depth)
	var crystal: StringName = allowed[randi_range(maxi(0, allowed.size() - 3), allowed.size() - 1)]
	if player.cargo.add(crystal) > 0:
		Fx.burst(terrain, terrain.cell_center(payload.cell), 50.0, Items.color(crystal))
