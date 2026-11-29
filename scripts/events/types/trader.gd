extends GameEvent
## Sells repairs, fuel and skills for crystals. Can be used many times.

var _skills_bought := 0


func prompt() -> String:
	return "TRADE"


func interact() -> void:
	var repair := price(4)
	var refuel := price(3)
	var skill := price(14 * pow(1.6, _skills_bought))
	var c := Run.crystals
	dialog.open("Trader", "\"Crystals for supplies, friend.\"\nYou have %d crystals." % c, [
		{"text": "Repair 40 hull  —  %d" % repair, "enabled": c >= repair and player.hull < player.max_hull(),
				"callback": _buy.bind(repair, func() -> void: player.heal(40.0), true)},
		{"text": "Refuel 50  —  %d" % refuel, "enabled": c >= refuel and player.fuel < player.max_fuel(),
				"callback": _buy.bind(refuel, func() -> void: player.add_fuel(50.0), true)},
		{"text": "Buy a skill  —  %d" % skill, "enabled": c >= skill and not skills.offer(1).is_empty(),
				"callback": _buy.bind(skill, _offer_skill, false)},
		{"text": "Leave"},
	])


func _buy(cost: int, effect: Callable, reopen: bool) -> void:
	if not Run.spend_crystals(cost):
		return
	effect.call()
	if reopen:
		interact.call_deferred()


func _offer_skill() -> void:
	_skills_bought += 1
	offer_skills("TRADER", "Pick your purchase", SkillData.Rarity.COMMON)


func _draw_icon() -> void:
	draw_rect(Rect2(-34, -10, 68, 50), Color(0.45, 0.3, 0.15))         # counter
	draw_rect(Rect2(-34, -10, 68, 8), Color(0.6, 0.42, 0.2))
	draw_circle(Vector2(0, -26), 14, Color(0.95, 0.8, 0.6))             # head
	draw_rect(Rect2(-16, -44, 32, 8), Color(0.3, 0.2, 0.5))              # hat
	draw_colored_polygon(PackedVector2Array([Vector2(16, 0), Vector2(24, -8), Vector2(32, 0), Vector2(24, 8)]),
			Color(0.7, 0.9, 1.0))                                           # crystal on counter
