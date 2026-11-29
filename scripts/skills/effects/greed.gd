extends Skill
## +60% XP per level, but the collapse moves 10% faster per level.


func _on_level(_level: int) -> void:
	player.stats.add_modifier(&"xp_gain", 0.0, 0.6, source())
	collapse.speed_multiplier *= 1.1
