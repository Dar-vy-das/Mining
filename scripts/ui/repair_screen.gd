class_name RepairScreen
extends StationScreen
## The mechanic's repair shop (Mechanics, NPC kind &"repair"): the gas
## station's screen selling hull instead of fuel. A repair always patches the
## hull up to full; you pay per hull point, PRICE_BASE + PRICE_PER_METRE x
## depth (rounded up). Short of cash, he patches what your cash covers. Every
## machine can use it. He stays: every visit opens it again.

const PRICE_BASE := 0.5
const PRICE_PER_METRE := 0.01
const REPAIR_LINES: Array[String] = [
	"\"WHAT DID YOU DO TO IT?! NEVER MIND. CASH FIRST.\"",
	"\"DUCT TAPE AND PRAYERS! MOSTLY DUCT TAPE!\"",
	"\"I CAN FIX IT! I CAN FIX ANYTHING! PROBABLY!\"",
	"\"HOLD STILL, I'M WELDING! DON'T LOOK AT THE SPARKS!\"",
]


## Price of one hull point at `depth` (metres).
static func price_per_hull(depth: int) -> float:
	return PRICE_BASE + PRICE_PER_METRE * maxi(depth, 0)


## What a repair gives: {amount: hull restored, cost: money}. All that's
## missing if `money` covers it, else as much as `money` pays for.
static func quote(player: Player, depth: int, money: int) -> Dictionary:
	var missing := maxf(0.0, player.max_hull() - player.hull)
	if player.stats.get_value(&"free_repair") > 0.0:
		return {"amount": missing, "cost": 0}  # Lifetime Warranty
	var per := price_per_hull(depth)
	var cost := ceili(missing * per - 0.0001)
	if cost <= money:
		return {"amount": missing, "cost": cost}
	var amount := floorf(money / per)
	return {"amount": amount, "cost": mini(money, ceili(amount * per - 0.0001))}


## Repairs (as far as the cash goes): pays and returns the hull restored.
static func repair(player: Player, depth: int) -> float:
	var offer := quote(player, depth, Run.money)
	if offer.amount <= 0.0 or (offer.cost > 0 and not Run.spend_money(offer.cost)):
		return 0.0
	player.heal(offer.amount)
	return offer.amount


func deal() -> Dictionary:
	return quote(_player, _depth, Run.money)


func _buy() -> float:
	return repair(_player, _depth)


func _lines() -> Array[String]:
	return REPAIR_LINES


func _title_text() -> String:
	return "REPAIR SHOP"


func _title_colors() -> Array[Color]:
	return [W.NEON_CYAN, Color(0.55, 0.8, 1.0), W.HAZARD]


func _refresh() -> void:
	var offer := deal()
	_tank.text = "HULL  %d / %d" % [roundi(_player.hull), roundi(_player.max_hull())]
	_price.text = "$%.2f A PATCH  ·  YOUR CASH $%d" % [price_per_hull(_depth), Run.money]
	var full: bool = offer.amount >= _player.max_hull() - _player.hull - 0.01
	if _player.hull >= _player.max_hull() - 0.01:
		_fill.text = "NOT A SCRATCH ON IT"
	elif offer.amount <= 0.0:
		_fill.text = "NO CASH, NO FIX"
	else:
		_fill.text = "FIX IT UP  +%d  ·  FREE!" % roundi(offer.amount) if offer.cost == 0 \
				else ("FIX IT UP  +%d  ·  $%d" if full else "ALL YOUR CASH  +%d  ·  $%d") % [roundi(offer.amount), offer.cost]
	_fill.disabled = offer.amount <= 0.0
