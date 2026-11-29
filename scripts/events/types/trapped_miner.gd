extends GameEvent
## A miner trapped underground offers a reward for the rescue.


func prompt() -> String:
	return "RESCUE"


func interact() -> void:
	var savings := roundi(6 + Run.depth / 10.0)
	dialog.open("Trapped Miner", "\"You found me! Take whatever helps.\"", [
		{"text": "Spare parts: repair to full", "callback": _reward.bind(func() -> void: player.heal(player.max_hull()))},
		{"text": "Fuel canisters: refuel to full", "callback": _reward.bind(func() -> void: player.add_fuel(player.max_fuel()))},
		{"text": "Their savings: +%d crystals" % savings, "callback": _reward.bind(func() -> void: Run.add_crystals(savings))},
	])


func _reward(effect: Callable) -> void:
	effect.call()
	finish()
	visible = false


func _draw_icon() -> void:
	draw_rect(Rect2(-12, -6, 24, 34), Color(0.2, 0.4, 0.8))     # body
	draw_rect(Rect2(-12, 28, 10, 12), Color(0.25, 0.2, 0.15))   # legs
	draw_rect(Rect2(2, 28, 10, 12), Color(0.25, 0.2, 0.15))
	draw_circle(Vector2(0, -18), 12, Color(0.95, 0.8, 0.6))
	draw_rect(Rect2(-14, -32, 28, 10), Color(1.0, 0.85, 0.1))   # helmet
	draw_circle(Vector2(0, -30), 4, Color(1, 1, 0.7))
