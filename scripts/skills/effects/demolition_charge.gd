extends Skill
## Active: the ability button blasts every diggable block around the machine.
## Bigger radius and shorter cooldown each level.

const BASE_COOLDOWN := 18.0

var _cooldown := 0.0


func radius() -> int:
	return 1 + level


func cooldown_time() -> float:
	return BASE_COOLDOWN * pow(0.8, level - 1)


func _on_level(new_level: int) -> void:
	if new_level == 1:
		Events.publish(&"ability_unlocked", {"action": &"ability", "label": "BOMB"})


func _process(delta: float) -> void:
	if player.is_dead:
		return
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		Events.publish(&"ability_cooldown", {"action": &"ability", "remaining": _cooldown})
	elif Input.is_action_just_pressed(&"ability"):
		_detonate()


func _detonate() -> void:
	var center := terrain.cell_at(player.global_position)
	var r := radius()
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			if Vector2(dx, dy).length() > r + 0.5:
				continue
			var cell := center + Vector2i(dx, dy)
			if terrain.is_diggable(cell):
				terrain.remove_block(cell, &"skill", Vector2i(dx, dy))
	Fx.burst(terrain, player.global_position, (r + 0.5) * Terrain.BLOCK_SIZE, Color(1, 0.5, 0.1), 0.5)
	_cooldown = cooldown_time()
