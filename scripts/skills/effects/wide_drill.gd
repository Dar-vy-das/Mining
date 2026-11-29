extends Skill
## Drilling down also digs the blocks to the left and right of the hole,
## carving a 3-wide shaft.


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(payload: Dictionary) -> void:
	if payload.source != &"drill" or payload.direction != Vector2i.DOWN:
		return
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		var cell: Vector2i = payload.cell + side
		if terrain.is_diggable(cell):
			terrain.remove_block(cell, &"skill", side)
