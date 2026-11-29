extends GameEvent
## Locked vault. A key is hidden somewhere above; opening it gives crystals
## and a rare-or-better skill.


func prompt() -> String:
	return "OPEN"


func interact() -> void:
	if Run.keys <= 0:
		dialog.open("Vault", "A sealed vault. The lock needs a vault key —\none is hidden in the rock above.", [{"text": "Leave"}])
		return
	dialog.open("Vault", "Your key fits the lock.", [
		{"text": "Open the vault", "callback": _open},
		{"text": "Leave"},
	])


func _open() -> void:
	if not Run.use_key():
		return
	var reward := roundi((20 + Run.depth / 5.0) * player.stats.get_value(&"crystal_value"))
	Run.add_crystals(reward)
	Fx.burst(get_parent(), global_position, 120.0, Color(1, 0.85, 0.3), 0.6)
	finish()
	offer_skills("VAULT", "+%d crystals and a treasure" % reward)


func _draw_icon() -> void:
	draw_rect(Rect2(-34, -30, 68, 70), Color(0.35, 0.35, 0.4))
	draw_rect(Rect2(-28, -24, 56, 58), Color(0.5, 0.5, 0.56))
	draw_circle(Vector2(0, 4), 14, Color(1.0, 0.8, 0.2) if not used else Color(0.3, 0.3, 0.3))
	draw_rect(Rect2(-3, 0, 6, 14), Color(0.2, 0.2, 0.2))
