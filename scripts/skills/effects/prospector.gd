extends Skill
## Crystals are worth 35% more and dig 25% faster per level.


func _on_level(_level: int) -> void:
	player.stats.add_modifier(&"crystal_value", 0.0, 0.35, source())
	player.stats.add_modifier(&"dig_crystal", 0.0, 0.25, source())
