extends GameEvent
## Mineral Shop: buys the cargo hold's resources and sells supplies, cargo
## space and (pricey) interactive skills. Can be used many times.

var _racks_bought := 0
var _skills_bought := 0


func prompt() -> String:
	return "SHOP"


func interact() -> void:
	var cargo := player.cargo
	var value := Items.cargo_value(cargo, player.stats)
	var repair := price(25)
	var refuel := price(15)
	var rack := price(60 * pow(1.7, _racks_bought))
	var skill := price(250 * pow(1.8, _skills_bought))
	var m := Run.money
	dialog.open("Mineral Shop", "%s\nCargo %d/%d  ·  You have $%d" % [_cargo_summary(), cargo.used(), cargo.capacity, m], [
		{"text": "Sell all cargo  +$%d" % value, "enabled": not cargo.is_empty(), "callback": _sell_all},
		{"text": "Repair 40 hull  —  $%d" % repair, "enabled": m >= repair and player.hull < player.max_hull(),
				"callback": _buy.bind(repair, func() -> void: player.heal(40.0), true)},
		{"text": "Refuel 50  —  $%d" % refuel, "enabled": m >= refuel and player.fuel < player.max_fuel(),
				"callback": _buy.bind(refuel, func() -> void: player.add_fuel(50.0), true)},
		{"text": "Cargo rack +10 space  —  $%d" % rack, "enabled": m >= rack,
				"callback": _buy.bind(rack, _add_rack, true)},
		{"text": "Machine module (skill)  —  $%d" % skill,
				"enabled": m >= skill and not skills.offer(1, SkillData.Pool.EVENT).is_empty(),
				"callback": _buy.bind(skill, _offer_skill, false)},
		{"text": "Leave"},
	])


func _cargo_summary() -> String:
	if player.cargo.is_empty():
		return "\"Bring me stone and crystals!\""
	var lines := PackedStringArray()
	for id: StringName in player.cargo.ids():
		lines.append("%s x%d  ($%d each)" % [Items.display_name(id), player.cargo.count(id), Items.sell_value(id, player.stats)])
	return "\n".join(lines)


func _sell_all() -> void:
	var value := Items.cargo_value(player.cargo, player.stats)
	player.cargo.clear()
	Run.add_money(value)
	Events.publish(&"cargo_sold", {"value": value})
	Fx.burst(get_parent(), global_position, 90.0, Color(0.4, 1.0, 0.5))
	interact.call_deferred()


func _buy(cost: int, effect: Callable, reopen: bool) -> void:
	if not Run.spend_money(cost):
		return
	effect.call()
	if reopen:
		interact.call_deferred()


func _add_rack() -> void:
	_racks_bought += 1
	player.stats.add_modifier(&"cargo_capacity", 10.0, 0.0, &"shop_rack")


func _offer_skill() -> void:
	_skills_bought += 1
	offer_skills("MINERAL SHOP", "Choose a machine module")


func _draw_icon() -> void:
	draw_rect(Rect2(-34, -10, 68, 50), Color(0.45, 0.3, 0.15))          # counter
	draw_rect(Rect2(-34, -10, 68, 8), Color(0.6, 0.42, 0.2))
	draw_circle(Vector2(0, -26), 14, Color(0.95, 0.8, 0.6))              # head
	draw_rect(Rect2(-16, -44, 32, 8), Color(0.3, 0.2, 0.5))               # hat
	draw_rect(Rect2(-30, 4, 20, 16), Color(0.85, 0.75, 0.2))              # scales
	draw_colored_polygon(PackedVector2Array([Vector2(16, 0), Vector2(24, -8), Vector2(32, 0), Vector2(24, 8)]),
			Color(0.7, 0.9, 1.0))
