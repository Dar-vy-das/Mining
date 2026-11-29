extends GameEvent
## Grants an interactive skill at the cost of a permanent curse on the machine.

const CURSES := [
	{"text": "-20 max hull", "stat": &"max_hull", "add": -20.0, "mult": 0.0},
	{"text": "+0.3 fuel/s use", "stat": &"fuel_saving", "add": -0.3, "mult": 0.0},
	{"text": "-2 drill power", "stat": &"drill_power", "add": -2.0, "mult": 0.0},
	{"text": "-50 move speed", "stat": &"move_speed", "add": -50.0, "mult": 0.0},
]

var _curse: Dictionary


func _ready() -> void:
	super()
	_curse = CURSES[randi() % CURSES.size()]


func prompt() -> String:
	return "PRAY"


func interact() -> void:
	dialog.open("Shrine", "An ancient shrine hums with power.\nIt offers a powerful gift — and a curse:\n%s" % _curse.text, [
		{"text": "Pray  (machine skill, %s)" % _curse.text, "callback": _pray},
		{"text": "Leave"},
	])


func _pray() -> void:
	player.stats.add_modifier(_curse.stat, _curse.add, _curse.mult, StringName("curse_%d" % cell.y))
	finish()
	offer_skills("SHRINE", "The shrine grants a gift")


func _draw_icon() -> void:
	draw_rect(Rect2(-28, 20, 56, 20), Color(0.4, 0.4, 0.45))
	draw_rect(Rect2(-14, -30, 28, 52), Color(0.55, 0.55, 0.6))
	draw_circle(Vector2(0, -38), 12, Color(0.8, 0.5, 1.0) if not used else Color(0.4, 0.4, 0.4))
