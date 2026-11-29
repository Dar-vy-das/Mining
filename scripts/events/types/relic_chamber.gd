extends GameEvent
## Ancient relic: a free interactive skill (rare or better when available).


func prompt() -> String:
	return "TAKE"


func interact() -> void:
	finish()
	offer_skills("ANCIENT RELIC", "Its power flows into your machine", SkillData.Rarity.RARE)


func _draw_icon() -> void:
	draw_rect(Rect2(-26, 18, 52, 22), Color(0.45, 0.4, 0.35))
	if not used:
		draw_circle(Vector2(0, -4), 26, Color(0.4, 1.0, 0.8, 0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -26), Vector2(14, -2), Vector2(0, 18), Vector2(-14, -2)]),
			Color(0.4, 1.0, 0.8) if not used else Color(0.4, 0.4, 0.4))
