extends Skill
## Every dug block (from any source) restores fuel.

const FUEL_PER_BLOCK := 0.5


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(_payload: Dictionary) -> void:
	player.add_fuel(FUEL_PER_BLOCK * level)
