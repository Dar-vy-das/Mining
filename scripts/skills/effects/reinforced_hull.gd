extends Skill
## +25 max hull and repair 25 per level.


func _on_level(_level: int) -> void:
	player.stats.add_modifier(&"max_hull", 25.0, 0.0, source())
	player.heal(25.0)
