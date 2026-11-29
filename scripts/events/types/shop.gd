extends GameEvent
## Mineral Shop: spend money on repairs, fuel, machine upgrades (each shop
## stocks a few, price rises with every level bought) and pricey interactive
## machine modules. Can be used many times.

const STOCK_SIZE := 4

var _stock: Array = []
var _stocked := false
var _modules_bought := 0


func prompt() -> String:
	return "SHOP"


func interact() -> void:
	_ensure_stock()
	var repair := price(80)
	var refuel := price(50)
	var module := price(600 + 400 * _modules_bought)
	var m := Run.money
	dialog.open("Mineral Shop", "\"Upgrades, repairs, fuel — all for cash.\"\nYou have $%d" % m, [
		{"text": "Repair 40 hull  —  $%d" % repair, "enabled": m >= repair and player.hull < player.max_hull(),
				"callback": _buy.bind(repair, func() -> void: player.heal(40.0), interact)},
		{"text": "Refuel 50  —  $%d" % refuel, "enabled": m >= refuel and player.fuel < player.max_fuel(),
				"callback": _buy.bind(refuel, func() -> void: player.add_fuel(50.0), interact)},
		{"text": "Machine upgrades (%d)" % _stock.size(), "enabled": not _stock.is_empty(), "callback": _show_upgrades},
		{"text": "Machine module (skill)  —  $%d" % module,
				"enabled": m >= module and not skills.offer(1, SkillData.Pool.EVENT).is_empty(),
				"callback": _buy.bind(module, _offer_module, Callable())},
		{"text": "Leave"},
	])


## Price of the next level of a shop upgrade: base + half the base per level owned.
func upgrade_cost(data: SkillData) -> int:
	return price(data.base_price + ceili(data.base_price / 2.0) * skills.level_of(data.id))


func _show_upgrades() -> void:
	var options := []
	for data: SkillData in _stock:
		var level := skills.level_of(data.id)
		var maxed := level >= data.max_level
		var cost := upgrade_cost(data)
		options.append({
			"text": "%s  %d/%d  —  %s\n%s" % [data.display_name, level, data.max_level,
					"MAX" if maxed else "$%d" % cost, data.description],
			"enabled": not maxed and Run.money >= cost,
			"callback": _buy.bind(cost, skills.acquire.bind(data), _show_upgrades),
		})
	options.append({"text": "Back", "callback": interact})
	dialog.open("Machine Upgrades", "You have $%d" % Run.money, options)


func _ensure_stock() -> void:
	if not _stocked:
		_stocked = true
		_stock = skills.offer(STOCK_SIZE, SkillData.Pool.SHOP)


## Spends money, applies the effect, then optionally reopens a menu.
func _buy(cost: int, effect: Callable, reopen: Callable) -> void:
	if not Run.spend_money(cost):
		return
	effect.call()
	if reopen.is_valid():
		reopen.call_deferred()


func _offer_module() -> void:
	_modules_bought += 1
	offer_skills("MINERAL SHOP", "Choose a machine module")


func _draw_icon() -> void:
	draw_rect(Rect2(-34, -10, 68, 50), Color(0.45, 0.3, 0.15))          # counter
	draw_rect(Rect2(-34, -10, 68, 8), Color(0.6, 0.42, 0.2))
	draw_circle(Vector2(0, -26), 14, Color(0.95, 0.8, 0.6))              # head
	draw_rect(Rect2(-16, -44, 32, 8), Color(0.3, 0.2, 0.5))               # hat
	draw_rect(Rect2(-30, 4, 16, 16), Color(0.55, 0.55, 0.6))              # spare parts
	draw_rect(Rect2(14, 2, 14, 18), Color(0.9, 0.15, 0.1))                # fuel can
