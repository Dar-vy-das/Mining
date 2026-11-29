extends Skill
## Rock blocks you drill have a 10% chance to hide a geode worth crystals.

const CHANCE := 0.1


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(payload: Dictionary) -> void:
	if payload.source != &"drill" or Terrain.BLOCK_DATA[payload.block].material != &"rock":
		return
	if randf() < CHANCE:
		var value := roundi((2 + int(Run.depth / 40.0)) * player.stats.get_value(&"crystal_value"))
		Run.add_crystals(value)
		Fx.burst(terrain, terrain.cell_center(payload.cell), 50.0, Color(0.6, 0.95, 1.0))
