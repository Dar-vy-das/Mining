extends Skill
## Drilling a block has a chance to also dig the next block in the same direction.

const CHANCE_PER_LEVEL := 0.25


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(payload: Dictionary) -> void:
	if payload.source != &"drill" or payload.direction == Vector2i.ZERO:
		return
	if randf() >= CHANCE_PER_LEVEL * level:
		return
	var next: Vector2i = payload.cell + payload.direction
	if terrain.is_diggable(next):
		terrain.remove_block(next, &"skill", payload.direction)
		Fx.burst(terrain, terrain.cell_center(next), 34.0, Color(0.6, 0.9, 1.0))
