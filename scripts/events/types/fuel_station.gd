extends GameEvent
## Old fuel pump: one free refill.


func prompt() -> String:
	return "REFUEL"


func interact() -> void:
	dialog.open("Fuel Station", "An old pump. There's enough left for one refill.", [
		{"text": "Refuel to full", "callback": _refuel},
		{"text": "Leave"},
	])


func _refuel() -> void:
	player.add_fuel(player.max_fuel())
	Fx.burst(get_parent(), player.global_position, 70.0, Color(1, 0.7, 0.2))
	finish()


func _draw_icon() -> void:
	draw_rect(Rect2(-20, -30, 40, 70), Color(0.85, 0.2, 0.15))
	draw_rect(Rect2(-14, -22, 28, 18), Color(0.95, 0.95, 0.85))
	draw_rect(Rect2(20, -10, 10, 6), Color(0.2, 0.2, 0.2))
	draw_line(Vector2(28, -4), Vector2(28, 26), Color(0.15, 0.15, 0.15), 4.0)
