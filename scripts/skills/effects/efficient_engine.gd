extends Skill
## -15% fuel consumption per level, and +15 max fuel.


func _on_level(_level: int) -> void:
	player.stats.add_modifier(&"fuel_use", 0.0, -0.15, source())
	player.stats.add_modifier(&"max_fuel", 15.0, 0.0, source())
	player.add_fuel(15.0)
