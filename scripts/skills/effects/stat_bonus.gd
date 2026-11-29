extends Skill
## Generic basic skill: applies the SkillData's stat_modifiers once per level.
## Raising max hull/fuel also repairs/refuels by the same amount.


func _on_level(_level: int) -> void:
	for mod: Dictionary in data.stat_modifiers:
		var add: float = mod.get("add", 0.0)
		player.stats.add_modifier(mod.stat, add, mod.get("mult", 0.0), source())
		if add > 0.0:
			match mod.stat:
				&"max_hull":
					player.heal(add)
				&"max_fuel":
					player.add_fuel(add)
