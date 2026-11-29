extends Skill
## Rock blocks you drill have a 10% chance to hide a geode, paying out one of
## the 3 best crystals for the current depth.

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
	var value := Items.value_of(crystal, player.stats)
	Run.add_money(value)
	Fx.float_text(terrain, terrain.cell_center(payload.cell), "GEODE +$%d" % value, Items.color(crystal))
	Fx.burst(terrain, terrain.cell_center(payload.cell), 50.0, Items.color(crystal))
