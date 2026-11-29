extends Skill
## Drilled blocks sometimes explode, digging the blocks around them.

const CHANCE_PER_LEVEL := 0.12


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(payload: Dictionary) -> void:
	if payload.source != &"drill" or randf() >= CHANCE_PER_LEVEL * level:
		return
	var center: Vector2i = payload.cell
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var cell := center + offset
		if terrain.is_diggable(cell):
			terrain.remove_block(cell, &"skill", offset)
	Fx.burst(terrain, terrain.cell_center(center), 110.0, Color(1.0, 0.55, 0.15))
