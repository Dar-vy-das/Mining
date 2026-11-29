extends Skill
## Landing after a fall of 2+ blocks shatters the ground below (3 wide, +2 per
## level) and halves fall damage.

const MIN_FALL_BLOCKS := 1.8


func _ready() -> void:
	Events.subscribe(&"player_landed", _on_landed)


func _on_level(new_level: int) -> void:
	if new_level == 1:
		player.stats.add_modifier(&"fall_damage", 0.0, -0.5, source())


func _on_landed(payload: Dictionary) -> void:
	if payload.fall_blocks < MIN_FALL_BLOCKS:
		return
	var cell: Vector2i = payload.cell
	var half_width := level
	for dx in range(-half_width, half_width + 1):
		for dy in [1, 2]:
			var target := cell + Vector2i(dx, dy)
			if terrain.is_diggable(target):
				terrain.remove_block(target, &"skill", Vector2i.DOWN)
	Fx.burst(terrain, terrain.cell_center(cell + Vector2i.DOWN), 60.0 + 50.0 * level, Color(0.95, 0.85, 0.5))
