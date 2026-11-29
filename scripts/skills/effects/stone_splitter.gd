extends Skill
## Rock (stone, granite, brick) digs 40% faster per level.


func _on_level(_level: int) -> void:
	player.stats.add_modifier(&"dig_rock", 0.0, 0.4, source())
