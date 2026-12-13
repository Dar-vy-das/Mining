class_name FuelPump
extends RefCounted
## Buying fuel (gas stations and the shop's pump): a fill-up always tops the
## tank up to full; you pay for the fuel added, PRICE_BASE + PRICE_PER_METRE
## x depth a unit (rounded up). Short of cash, you get what your cash buys.

const PRICE_BASE := 0.1
const PRICE_PER_METRE := 0.002


## Price of one unit of fuel at `depth` (metres).
static func price_per_fuel(depth: int) -> float:
	return PRICE_BASE + PRICE_PER_METRE * maxi(depth, 0)


## What a fill-up gives: {amount: fuel added, cost: money}. All that's
## missing if `money` covers it, else as much as `money` buys (all of it, free,
## with the Gas Card relic).
static func quote(player: Player, depth: int, money: int) -> Dictionary:
	var missing := maxf(0.0, player.max_fuel() - player.fuel)
	if player.stats.get_value(&"free_fuel") > 0.0:
		return {"amount": missing, "cost": 0}  # Gas Card
	var per := price_per_fuel(depth)
	var cost := ceili(missing * per - 0.0001)
	if cost <= money:
		return {"amount": missing, "cost": cost}
	var amount := money / per
	return {"amount": amount, "cost": mini(money, ceili(amount * per - 0.0001))}


## Fills the tank (as far as the cash goes): pays and returns the fuel added.
static func fill(player: Player, depth: int) -> float:
	var deal := quote(player, depth, Run.money)
	if deal.amount <= 0.0 or (deal.cost > 0 and not Run.spend_money(deal.cost)):
		return 0.0
	player.add_fuel(deal.amount)
	return deal.amount
