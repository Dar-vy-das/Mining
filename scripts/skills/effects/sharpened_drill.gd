extends Skill
## +30% dig speed per level.


func _on_level(_level: int) -> void:
	player.stats.add_modifier(&"drill_power", 0.0, 0.3, source())
