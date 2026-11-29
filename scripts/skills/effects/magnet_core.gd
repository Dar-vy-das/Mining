extends Skill
## Drilling an ore also tears loose every ore around it (radius 1, then 2).


func _ready() -> void:
	Events.subscribe(&"block_dug", _on_block_dug)


func _on_block_dug(payload: Dictionary) -> void:
	if payload.source != &"drill" or Terrain.BLOCK_DATA[payload.block].material != &"ore":
		return
	var center: Vector2i = payload.cell
	var found := false
	for dx in range(-level, level + 1):
		for dy in range(-level, level + 1):
			var cell := center + Vector2i(dx, dy)
			if terrain.material_of(cell) == &"ore":
				terrain.remove_block(cell, &"skill")
				found = true
	if found:
		Fx.burst(terrain, terrain.cell_center(center), 60.0 + 60.0 * level, Color(0.9, 0.6, 0.3))
