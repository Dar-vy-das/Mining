extends Skill
## Unlocks the thrust button: fly upward using fuel. Further levels make it
## stronger and cheaper.


func _on_level(new_level: int) -> void:
	if new_level == 1:
		player.stats.add_modifier(&"thrust", 1.0, 0.0, source())
		Events.publish(&"ability_unlocked", {"action": &"thrust"})
	else:
		player.stats.add_modifier(&"thrust", 0.0, 0.2, source())
		player.stats.add_modifier(&"thrust_fuel_use", 0.0, -0.25, source())
