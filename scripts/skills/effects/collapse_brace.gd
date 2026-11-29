extends Skill
## The collapse moves 12% slower per level, and each pick freezes it for 6 seconds.


func _on_level(_level: int) -> void:
	collapse.speed_multiplier *= 0.88
	collapse.frozen_time += 6.0
