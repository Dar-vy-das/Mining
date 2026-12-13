class_name Player
extends CharacterBody2D
## Mining car. Drives left/right, digs the block it pushes against, digs
## straight down while "dig_down" is held.
## Has hull (HP) and fuel; all tunable numbers live in `stats` so artifacts,
## machines and difficulty can modify them.

## Pogo Stomp hopped the car back up after a long fall.
signal bounced
## One drill hit (it spends Ticks.DRILL_HIT).
signal drilled
signal hull_changed(hull: float, max_hull: float)
signal fuel_changed(fuel: float, max_fuel: float)
signal died(reason: String)
## The Ejector Seat saved the car from `reason` (it lives on).
signal ejected(reason: String)

const NO_TARGET := Vector2i(1 << 30, 1 << 30)
## Helicopter Wings: how fast the car reaches its climb speed (units/s²), and
## the extra fuel per second it burns while flying.
const FLY_ACCELERATION := 3200.0
const FLY_FUEL_USE := 2.0
## Wheel centres from the car's centre (x), for Chainsaw Wheels.
const WHEEL_X := 18.0
## Roof Drill: reaches a ceiling at most this far above the car's top (px).
const ROOF_REACH := 30.0
## Landing faster than this (units/s) damages the hull.
const SAFE_LANDING_SPEED := 1000.0
const FALL_DAMAGE_PER_SPEED := 0.06
## Pogo Stomp: a landing from at least POGO_MIN_FALL blocks hits the blocks
## below for dig damage + POGO_DAMAGE_PER_BLOCK per block fallen (1 block
## wide, 3 from POGO_WIDE_FALL, 5 from POGO_WIDEST_FALL) and hops the car
## POGO_HOP blocks back up (+ pogo_hop: Spring Coil). No fall damage at all.
const POGO_MIN_FALL := 2.0
const POGO_DAMAGE_PER_BLOCK := 2.0
const POGO_WIDE_FALL := 5.0
const POGO_WIDEST_FALL := 9.0
const POGO_HOP := 1.0
## Seconds between drill hits. Each hit deals drill_damage() and costs fuel_per_hit.
const DRILL_TICK := 0.1
## Rebound Hammer: every REBOUND_EVERY-th drill hit deals REBOUND_BONUS more.
const REBOUND_EVERY := 4
const REBOUND_BONUS := 0.5
## Deep Bore: each block broken digging straight down adds a stack of
## BORE_STACK_POWER drill power, up to BORE_MAX_STACKS.
const BORE_STACK_POWER := 2.0
const BORE_MAX_STACKS := 10
## Gold Rush: breaking gold ore gives the next RUSH_HITS drill hits RUSH_POWER more.
const RUSH_HITS := 3
const RUSH_POWER := 10.0

@export var acceleration := 2400.0
@export var gravity := 2400.0
@export var max_fall_speed := 1600.0
@export_group("Fuel use per second")
@export var idle_fuel_use := 0.5
@export var drive_fuel_use := 1.0

var stats := StatBlock.new({
	&"max_hull": 100.0,
	&"max_fuel": 100.0,
	&"move_speed": 360.0,
	&"drill_power": 10.0,  # damage per drill hit = (drill_power + dig_<material>) / 10
	&"fuel_per_hit": 1.0,  # fuel used by each drill hit
	&"dig_soil": 0.0,      # extra drill power per material
	&"dig_rock": 0.0,
	&"dig_crystal": 0.0,
	&"dig_ore": 0.0,
	&"dig_valuable": 0.0,  # extra drill power on ores and crystals (Ore Bit part)
	&"fuel_saving": 0.0,   # fuel per second saved on idle/drive/dig use
	&"fall_damage": 1.0,   # fall damage multiplier
	&"drill_reach": 0.0,   # extra blocks drilled behind the target (Long Drill part)
	&"drill_width": 0.0,   # extra blocks drilled on each side of the target (Wide Drill part)
	&"extra_life": 0.0,    # deaths the car survives once each (Ejector Seat part)
	&"bedrock_drill": 0.0, # 1+: bedrock can be dug (Bedrock Breaker part, Terrain.BEDROCK_DRILL_HEALTH)
	&"rotor_saw": 0.0,     # 1+: while flying, blocks beside and above take drill damage, free (Rotor Saw part)
	&"fly_side_dig": 0.0,  # 1+: while flying, drill sideways into walls (Gyro Bore relic)
	&"roof_drill": 0.0,    # 1+: holding fly_up under a ceiling drills it (Roof Drill part)
	&"fault_line": 0.0,    # 1+: a drilled-out block shatters touching blocks of its kind (Fault Line part)
	&"rebound_hammer": 0.0, # 1+: every REBOUND_EVERY-th drill hit deals more (Rebound Hammer part)
	&"deep_bore": 0.0,     # 1+: digging straight down stacks drill power (Deep Bore part)
	&"gold_rush": 0.0,     # 1+: breaking gold ore powers up the next drill hits (Gold Rush part)
	&"fuel_per_gold": 0.0, # fuel restored for every gold collected (Gold Burner part)
	&"cargo": 20.0,        # ores / crystals the inventory holds (Cargo Rack part)
	&"gem_double": 0.0,    # chance a mined crystal drops a second gem (Idol Scale relic)
	# double_<item>: chance a mined <item> drops one more (above 1: more than one);
	# Basic machine: double_gold 0.5, raised by the Gold Sieve part. Unset = 0.
	&"shop_compass": 0.0,  # 1+: an arrow points to the nearest shop (Trader's Compass part)
	&"relic_compass": 0.0, # 1+: an arrow points to the nearest relic block (Relic Dowser part)
	&"gold_finder": 0.0,   # 1+: an arrow points to the nearest gold ore below (Gold Sniffer part)
	&"magnet_range": 0.0,  # blocks around the car dropped ore / gems fly in from (Magnet part)
	&"pogo_stomp": 0.0,    # 1+: long landings stomp the ground and hop back up, no fall damage (Pogo Stomp part)
	&"pogo_hop": 0.0,      # extra blocks the Pogo Stomp hop climbs (Spring Coil part)
	&"lookout": 0.0,       # 1+: the camera zooms out while flying (Lookout Rotor part)
	&"skyhook": 0.0,       # 1+: magnet range doubles while flying (Skyhook Magnet part)
	&"rotor_reach": 0.0,   # extra blocks the Rotor Saw reaches (Long Blades part)
	&"rotor_power": 0.0,   # extra drill power on Rotor Saw hits (Saw Teeth part)
	&"fuel_per_gold_flying": 0.0, # fuel for every gold collected while flying (Gold Lift part)
	&"fly_fuel_saving": 0.0, # flying fuel per second saved (Lean Mixture part)
	&"wheel_saw": 0.0,     # share of drill damage the wheels deal to the floor while driving (Chainsaw Wheels part)
	&"fly_speed": 0.0,     # climb speed while holding fly_up, 0 = can't fly (Helicopter Wings part)
	&"fuel_pickup": 0.0,   # extra fuel from every fuel can (shop upgrade)
	&"fuel_gain": 0.35,    # share of a fuel cache's amount a can gives (Twin Tanks relic: x2 = 70%)
	&"fuel_money": 0.0,    # money paid for every fuel can (Golden Nozzle relic)
	&"money_per_soil": 0.0, # money per plain block dug: dirt / clay (Gravedigger Shovel relic)
	&"money_per_rock": 0.0, # stone / granite (Rock Crusher relic)
	&"lucky_chance": 0.0,  # chance per block dug to pay Artifacts.LUCKY_MONEY (Lucky Dice relic)
	&"fuel_per_soil": 0.0, # fuel gained per block of a material
	&"fuel_per_rock": 0.0,
	&"fuel_per_crystal": 0.0,
	&"fuel_per_ore": 0.0,
	&"value_ore": 1.0,     # price multipliers (see Items.value_of); flat
	&"value_crystal": 1.0, # per-item bonuses use income_<item>, e.g. income_gold
	&"value_all": 1.0,
	&"machine_value": 1.0, # set by the machine type
	# value_<item> (per-item price multiplier, e.g. value_gold) is added in _init.
})
## The machine being driven (set with apply_machine before the run).
var machine: MachineData
## False for machines that don't run on fuel: no drain, no refuelling.
var uses_fuel := true
var hull := 0.0
## Deaths the Ejector Seat has already saved the car from.
var ejections := 0
var _flying := false
var _saw_timer := 0.0
var _rotor_timer := 0.0
var fuel := 0.0
var terrain: Terrain
var facing := 1
var is_dead := false
## Cheats (Dev panel, cheat builds only): no hull damage / no fuel use.
var god_mode := false
var infinite_fuel := false

var _is_digging := false
var _dig_cell := NO_TARGET
var _drill_timer := 0.0
var _fall_start_y := 0.0
## Rebound Hammer: drill hits since the last strong one (0 .. REBOUND_EVERY - 1).
var hammer_count := 0
## Deep Bore: stacks built in the column bore_column.
var bore_stacks := 0
var _bore_column := 0
## Gold Rush: powered drill hits left.
var rush_hits := 0

@onready var _visual: CarVisual = $Visual
@onready var _half_size: Vector2 = ($CollisionShape2D.shape as RectangleShape2D).size / 2.0


func _init() -> void:
	for item: StringName in Items.DATA:
		stats.set_base(StringName("value_" + item), 1.0)


func _ready() -> void:
	hull = max_hull()
	fuel = max_fuel()
	stats.changed.connect(_on_stat_changed)


## Sets up the car as a machine: its stat overrides, item prices and fuel use.
func apply_machine(data: MachineData) -> void:
	machine = data
	uses_fuel = data.uses_fuel
	for stat: StringName in data.stats:
		stats.set_base(stat, float(data.stats[stat]))
	for item: StringName in data.item_value:
		stats.set_base(StringName("value_" + item), float(data.item_value[item]))
	_visual.body_color = data.color
	hull = max_hull()
	fuel = max_fuel()
	hull_changed.emit(hull, max_hull())
	fuel_changed.emit(fuel, max_fuel())


func max_hull() -> float:
	return stats.get_value(&"max_hull")


func max_fuel() -> float:
	return stats.get_value(&"max_fuel")


func is_digging() -> bool:
	return _is_digging


## True while holding fly_up with Helicopter Wings.
func is_flying() -> bool:
	return _flying


## Blocks dropped ore and gems fly in from (Skyhook Magnet: x2 while flying).
func magnet_range() -> float:
	var blocks := stats.get_value(&"magnet_range")
	if _flying and stats.get_value(&"skyhook") > 0.0:
		blocks *= 2.0
	return blocks


## World y of the top of the car.
func top_y() -> float:
	return global_position.y - _half_size.y


func take_damage(amount: float, cause := "Hull destroyed") -> void:
	if is_dead or god_mode or amount <= 0.0:
		return
	hull -= amount
	hull_changed.emit(hull, max_hull())
	# Listeners (e.g. effects) may react and heal before the death check.
	Events.publish(&"player_damaged", {"amount": amount, "hull": hull, "max_hull": max_hull()})
	if hull <= 0.0:
		hull = 0.0
		die(cause)


## Fits one level of a shop part: adds its stat modifier (times `boost`: a
## rainbow foil part gives more). A bigger hull or tank comes repaired /
## filled by the amount it grew.
func apply_upgrade(data: UpgradeData, boost := 1.0) -> void:
	_fit(data.stat, data.add * boost, data.mult * boost, StringName("upgrade_" + data.id))


func _fit(stat: StringName, add: float, mult: float, source: StringName) -> void:
	var hull_before := max_hull()
	var fuel_before := max_fuel()
	stats.add_modifier(stat, add, mult, source)
	heal(max_hull() - hull_before)
	add_fuel(max_fuel() - fuel_before)


## Ejections the Ejector Seat has left.
func ejections_left() -> int:
	return maxi(0, int(stats.get_value(&"extra_life")) - ejections)


func heal(amount: float) -> void:
	if is_dead:
		return
	hull = minf(hull + amount, max_hull())
	hull_changed.emit(hull, max_hull())


func add_fuel(amount: float) -> void:
	if is_dead or not uses_fuel:
		return
	fuel = minf(fuel + amount, max_fuel())
	fuel_changed.emit(fuel, max_fuel())


## Ends the car, unless the Ejector Seat has an ejection left (and the death
## isn't `forced` - the worm and the Die cheat are): then it lives on with
## half its hull and fuel.
func die(reason: String, forced := false) -> void:
	if is_dead:
		return
	if not forced and ejections_left() > 0:
		ejections += 1
		hull = maxf(hull, max_hull() * 0.5)
		hull_changed.emit(hull, max_hull())
		if uses_fuel:
			fuel = maxf(fuel, max_fuel() * 0.5)
			fuel_changed.emit(fuel, max_fuel())
		ejected.emit(reason)
		return
	is_dead = true
	velocity = Vector2.ZERO
	_stop_digging()
	_visual.modulate = Color(0.45, 0.45, 0.45)
	died.emit(reason)


func _physics_process(delta: float) -> void:
	if is_dead or terrain == null:
		return
	var dir := int(signf(Input.get_axis(&"move_left", &"move_right")))
	var dig_down := Input.is_action_pressed(&"dig_down")
	var fly_speed := stats.get_value(&"fly_speed")
	var up := Input.is_action_pressed(&"fly_up") and not dig_down
	_flying = fly_speed > 0.0 and up
	if dir != 0:
		facing = dir

	var target := _find_dig_target(dir, dig_down, up)
	if target != NO_TARGET:
		_dig(target, delta)
	else:
		_stop_digging()

	var move_speed := stats.get_value(&"move_speed")
	var digging_down := _is_digging and _dig_cell.y > _current_cell().y
	if digging_down or (dig_down and is_on_floor()):
		velocity.x = _pull_to_column_center(move_speed)
	elif _is_digging:
		velocity.x = 0.0
	else:
		velocity.x = move_toward(velocity.x, dir * move_speed, acceleration * delta)
	if _flying and _is_digging and _dig_cell.y == _current_cell().y:
		velocity.y = 0.0  # Gyro Bore: hover while drilling a wall
		_fall_start_y = global_position.y
	elif _flying:
		velocity.y = move_toward(velocity.y, -fly_speed, FLY_ACCELERATION * delta)
		_fall_start_y = global_position.y  # a flight never counts as a fall
	else:
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

	var was_on_floor := is_on_floor()
	var impact_speed := velocity.y
	move_and_slide()
	if was_on_floor and not is_on_floor():
		_fall_start_y = global_position.y
	elif not is_on_floor():
		_fall_start_y = minf(_fall_start_y, global_position.y)
	elif not was_on_floor:
		_on_landed(impact_speed)

	if bore_stacks > 0 and (_flying or _current_cell().x != _bore_column):
		bore_stacks = 0
	_saw_floor(delta)
	_rotor_saw(delta)
	_use_fuel(delta, dir)
	_visual.facing = facing
	_visual.drilling = _is_digging
	_visual.drill_down = digging_down
	_visual.drill_reach = int(stats.get_value(&"drill_reach"))
	_visual.drill_width = int(stats.get_value(&"drill_width"))
	_visual.springs = stats.get_value(&"pogo_stomp") > 0.0
	_visual.ejector_seats = ejections_left()
	_visual.flamethrower = Run.upgrade_level(&"flamethrower_drill") > 0
	_visual.turbos = Run.upgrade_level(&"turbo_drill") > 0
	_visual.rotor = fly_speed > 0.0
	_visual.roof_drill = stats.get_value(&"roof_drill") > 0.0
	_visual.drill_up = _is_digging and _dig_cell.y < _current_cell().y
	_visual.chainsaw = stats.get_value(&"wheel_saw") > 0.0
	_visual.pile_driver = _visual.springs
	_visual.carbide_tip = stats.get_value(&"bedrock_drill") > 0.0
	_visual.rotor_saw = stats.get_value(&"rotor_saw") > 0.0
	_visual.hammer_ready = hammer_ready()
	terrain.bedrock_health = Terrain.BEDROCK_DRILL_HEALTH if _visual.carbide_tip else 0
	_visual.driving = is_on_floor() and absf(velocity.x) > 20.0
	_visual.flying = _flying


func _on_stat_changed(stat: StringName) -> void:
	match stat:
		&"max_hull":
			hull = minf(hull, max_hull())
			hull_changed.emit(hull, max_hull())
		&"max_fuel":
			fuel = minf(fuel, max_fuel())
			fuel_changed.emit(fuel, max_fuel())


func _on_landed(impact_speed: float) -> void:
	var fall_blocks := (global_position.y - _fall_start_y) / Terrain.BLOCK_SIZE
	Events.publish(&"player_landed", {
		"impact_speed": impact_speed,
		"fall_blocks": fall_blocks,
		"cell": _current_cell(),
	})
	if stats.get_value(&"pogo_stomp") <= 0.0:
		var damage := maxf(0.0, impact_speed - SAFE_LANDING_SPEED) * FALL_DAMAGE_PER_SPEED
		take_damage(damage * stats.get_value(&"fall_damage"), "Fell too far")
	elif fall_blocks >= POGO_MIN_FALL and not is_dead:
		_pogo_stomp(fall_blocks)


## Pogo Stomp: hits pogo_cells for dig damage + POGO_DAMAGE_PER_BLOCK per
## block fallen, then hops the car back up (hold fly_up to fly on).
func _pogo_stomp(fall_blocks: float) -> void:
	for cell in pogo_cells(fall_blocks):
		if terrain.is_diggable(cell):
			terrain.damage_block(cell, drill_damage(cell) + POGO_DAMAGE_PER_BLOCK * fall_blocks, &"drill", Vector2i.DOWN)
	var hop := (POGO_HOP + stats.get_value(&"pogo_hop")) * Terrain.BLOCK_SIZE
	velocity.y = -sqrt(2.0 * gravity * hop)
	bounced.emit()


## The blocks a Pogo Stomp after `fall_blocks` hits: the one under the car,
## widened to 3 / 5 by longer falls.
func pogo_cells(fall_blocks: float) -> Array[Vector2i]:
	var half := 0
	if fall_blocks >= POGO_WIDEST_FALL:
		half = 2
	elif fall_blocks >= POGO_WIDE_FALL:
		half = 1
	var below := _current_cell() + Vector2i.DOWN
	var cells: Array[Vector2i] = []
	for dx in range(-half, half + 1):
		cells.append(below + Vector2i(dx, 0))
	return cells


## Idle/driving fuel use over time. Drilling instead pays per hit (see _hit).
func _use_fuel(delta: float, dir: int) -> void:
	if _is_digging:
		return
	var rate := drive_fuel_use if dir != 0 else idle_fuel_use
	rate = maxf(0.1, rate - stats.get_value(&"fuel_saving"))
	if _flying:
		rate += maxf(0.0, FLY_FUEL_USE - stats.get_value(&"fly_fuel_saving"))
	_spend_fuel(rate * delta)


func _spend_fuel(amount: float) -> void:
	if is_dead or not uses_fuel or infinite_fuel or amount <= 0.0:
		return
	fuel -= amount
	fuel_changed.emit(maxf(fuel, 0.0), max_fuel())
	if fuel <= 0.0:
		fuel = 0.0
		die("Out of fuel")


func _current_cell() -> Vector2i:
	return terrain.cell_at(global_position)


func _find_dig_target(dir: int, dig_down: bool, up := false) -> Vector2i:
	var cell := _current_cell()
	# Roof Drill: holding up right under a ceiling drills it (on the floor or
	# flying into it with Helicopter Wings).
	if up and stats.get_value(&"roof_drill") > 0.0:
		var above := cell + Vector2i.UP
		var ceiling := terrain.cell_center(above).y + Terrain.BLOCK_SIZE / 2.0
		if terrain.is_diggable(above) and top_y() - ceiling < ROOF_REACH:
			return above
	if not is_on_floor():
		# Gyro Bore: while flying, drill into the wall beside the car.
		if _flying and dir != 0 and stats.get_value(&"fly_side_dig") > 0.0:
			var wall := cell + Vector2i(dir, 0)
			if terrain.is_diggable(wall) and _is_touching(wall, dir):
				return wall
		return NO_TARGET
	if dig_down:
		var below := cell + Vector2i.DOWN
		return below if terrain.is_diggable(below) else NO_TARGET
	if dir != 0:
		var side := cell + Vector2i(dir, 0)
		if terrain.is_diggable(side) and _is_touching(side, dir):
			return side
	return NO_TARGET


## True when the car's side is pressed against the given neighbouring cell.
func _is_touching(side: Vector2i, dir: int) -> bool:
	var cell_edge := terrain.cell_center(side).x - dir * Terrain.BLOCK_SIZE / 2.0
	var car_edge := global_position.x + dir * _half_size.x
	return absf(cell_edge - car_edge) < 4.0


func _dig(cell: Vector2i, delta: float) -> void:
	if not _is_digging or cell != _dig_cell:
		_is_digging = true
		_dig_cell = cell
		_drill_timer = 0.0
	_drill_timer += delta
	while _drill_timer >= DRILL_TICK and _dig_cell == cell and not is_dead:
		_drill_timer -= DRILL_TICK
		_hit(cell)


## One drill hit: costs fuel and deals drill_damage() to the block. Damage
## stays on the block (Terrain.damage_at) if the drill moves away.
## Path parts: Rebound Hammer makes every REBOUND_EVERY-th hit stronger,
## Deep Bore and Gold Rush add drill power (bonus_power), and Fault Line
## shatters the touching blocks of the same kind as each block it breaks.
func _hit(cell: Vector2i) -> void:
	_spend_fuel(stats.get_value(&"fuel_per_hit"))
	if is_dead:
		return
	drilled.emit()
	var direction := cell - _current_cell()
	var power_scale := 1.0
	if stats.get_value(&"rebound_hammer") > 0.0:
		hammer_count += 1
		if hammer_count >= REBOUND_EVERY:
			hammer_count = 0
			power_scale += REBOUND_BONUS
	var bonus := bonus_power()
	if rush_hits > 0:
		rush_hits -= 1
	if terrain.health(cell) - terrain.damage_at(cell) <= drill_damage(cell, bonus) * power_scale + 0.001:
		_is_digging = false
		_dig_cell = NO_TARGET
	var fault := stats.get_value(&"fault_line") > 0.0
	var struck_gold := false
	for target in drill_cells(cell, direction):
		if target != cell and not terrain.is_diggable(target):
			continue
		var block := terrain.get_block(target)
		var block_health := terrain.health(target)
		if not terrain.damage_block(target, drill_damage(target, bonus) * power_scale, &"drill", direction):
			continue
		struck_gold = struck_gold or block == Terrain.Block.GOLD
		if fault:
			_fault_line(target, block, block_health)
	# Deep Bore: the target is gone (drilled, or shattered by Fault Line).
	if direction != Vector2i.DOWN:
		bore_stacks = 0
	elif stats.get_value(&"deep_bore") > 0.0 and not terrain.has_block(cell):
		bore_stacks = mini(bore_stacks + 1, BORE_MAX_STACKS)
		_bore_column = cell.x
	if struck_gold and stats.get_value(&"gold_rush") > 0.0:
		rush_hits = RUSH_HITS


## Fault Line: each block touching `cell` of the same kind takes damage equal
## to the broken block's health (so it shatters too). It doesn't chain.
func _fault_line(cell: Vector2i, block: int, block_health: int) -> void:
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var next := cell + step
		if terrain.get_block(next) == block and terrain.is_diggable(next):
			terrain.damage_block(next, float(block_health), &"drill", step)


## Extra drill power on the next drill hit: Deep Bore stacks and Gold Rush.
func bonus_power() -> float:
	var power := bore_stacks * BORE_STACK_POWER
	if rush_hits > 0:
		power += RUSH_POWER
	return power


## Rebound Hammer: the next drill hit is the strong one.
func hammer_ready() -> bool:
	return stats.get_value(&"rebound_hammer") > 0.0 and hammer_count == REBOUND_EVERY - 1


## Running path-part counters for the HUD (beside the artifacts): each
## {"id", "text", "color"}; only the parts fitted (and, for buffs, active).
func buffs() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if stats.get_value(&"rebound_hammer") > 0.0:
		var pips := ""
		for i in REBOUND_EVERY:
			pips += "●" if i < hammer_count else "○"
		list.append({"id": &"rebound_hammer", "text": "HAMMER " + pips,
				"color": Color(1, 0.55, 0.2) if hammer_ready() else Color(0.85, 0.8, 0.7)})
	if bore_stacks > 0:
		list.append({"id": &"deep_bore", "text": "BORE x%d" % bore_stacks, "color": Color(0.5, 0.85, 1)})
	if rush_hits > 0:
		list.append({"id": &"gold_rush", "text": "GOLD RUSH %d" % rush_hits, "color": Color(1, 0.82, 0.2)})
	return list


## Chainsaw Wheels: while driving along the floor, every DRILL_TICK the
## blocks under the wheels take wheel_saw x drill damage (no fuel), so the
## car cuts into the floor as it goes.
func _saw_floor(delta: float) -> void:
	var share := stats.get_value(&"wheel_saw")
	if share <= 0.0 or not is_on_floor() or _is_digging or absf(velocity.x) < 20.0:
		_saw_timer = 0.0
		return
	_saw_timer += delta
	while _saw_timer >= DRILL_TICK:
		_saw_timer -= DRILL_TICK
		for cell in wheel_cells():
			if terrain.is_diggable(cell):
				terrain.damage_block(cell, drill_damage(cell) * share, &"drill", Vector2i.DOWN)


## Rotor Saw: while flying, every DRILL_TICK each block beside and above the
## car (rotor_cells) takes dig damage (+ rotor_power: Saw Teeth). Hits cost no fuel and no ticks:
## flying itself does (FLY_FUEL_USE, Ticks.MOVE per cell).
func _rotor_saw(delta: float) -> void:
	if not _flying or stats.get_value(&"rotor_saw") <= 0.0:
		_rotor_timer = 0.0
		return
	_rotor_timer += delta
	while _rotor_timer >= DRILL_TICK:
		_rotor_timer -= DRILL_TICK
		var here := _current_cell()
		for cell in rotor_cells():
			if terrain.is_diggable(cell):
				terrain.damage_block(cell, drill_damage(cell, stats.get_value(&"rotor_power")), &"drill", cell - here)


## The cells the Rotor Saw reaches: every cell up to 1 + rotor_reach (Long
## Blades) away beside and above the car (sides, above, upper corners).
func rotor_cells() -> Array[Vector2i]:
	var cell := _current_cell()
	var reach := 1 + int(stats.get_value(&"rotor_reach"))
	var cells: Array[Vector2i] = []
	for dy in range(-reach, 1):
		for dx in range(-reach, reach + 1):
			if dx != 0 or dy != 0:
				cells.append(cell + Vector2i(dx, dy))
	return cells


## The floor cells under the car's two wheels (one if both are on it).
func wheel_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: float in [-WHEEL_X, WHEEL_X]:
		var cell := terrain.cell_at(global_position + Vector2(x, _half_size.y + 4.0))
		if not cells.has(cell):
			cells.append(cell)
	return cells


## Every cell one drill hit on `cell` reaches: the target, `drill_reach` more
## behind it (along `direction`) and `drill_width` more on each side of each.
func drill_cells(cell: Vector2i, direction: Vector2i) -> Array[Vector2i]:
	var reach := int(stats.get_value(&"drill_reach"))
	var width := int(stats.get_value(&"drill_width"))
	var side := Vector2i(absi(direction.y), absi(direction.x))
	var cells: Array[Vector2i] = []
	for r in reach + 1:
		var center := cell + direction * r
		for w in range(-width, width + 1):
			cells.append(center + side * w)
	return cells


## Damage per drill hit on the block at cell: (drill power + material bonus
## + bonus_power) / 10.
func drill_damage(cell: Vector2i, bonus_power := 0.0) -> float:
	var material := terrain.material_of(cell)
	var power := stats.get_value(&"drill_power") + bonus_power
	if material:
		power += stats.get_value(StringName("dig_" + material))
		if material == &"ore" or material == &"crystal":
			power += stats.get_value(&"dig_valuable")
		# Ores and gems also get the bonus of the rock / soil they sit in.
		var host: StringName = Terrain.BLOCK_DATA[terrain.get_block(cell)].get("host", &"")
		if host:
			power += stats.get_value(StringName("dig_" + host))
	return maxf(1.0, power) / 10.0


func _stop_digging() -> void:
	_is_digging = false
	_dig_cell = NO_TARGET


func _pull_to_column_center(move_speed: float) -> float:
	var center_x := terrain.cell_center(_current_cell()).x
	return clampf((center_x - global_position.x) * 12.0, -move_speed, move_speed)
