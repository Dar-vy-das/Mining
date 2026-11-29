extends Skill
## Rock blocks you drill have a 10% chance to hide a geode: a random crystal
## goes into the cargo hold (deeper = better crystals).

const CHANCE := 0.1


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(payload: Dictionary) -> void:
	if payload.source != &"drill" or Terrain.BLOCK_DATA[payload.block].material != &"rock":
		return
	if randf() >= CHANCE:
		return
	var best := clampi(int(Run.depth / 80.0), 0, Items.CRYSTALS.size() - 1)
	var crystal: StringName = Items.CRYSTALS[randi_range(0, best)]
	if player.cargo.add(crystal) > 0:
		Fx.burst(terrain, terrain.cell_center(payload.cell), 50.0, Items.color(crystal))
