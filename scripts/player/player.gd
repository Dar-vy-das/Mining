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
## Battering Ram hit the wall at `cell`.
signal rammed(cell: Vector2i)
## Gold Odometer: a gold nugget falls at `at` (world).
signal odometer_gold(at: Vector2)
## Alchemist's Carburetor: burnt fuel turned into a gold nugget at `at` (world).
signal carburetor_gold(at: Vector2)
## Gold Reserve: the tank ran dry and a cargo gold burned for `fuel`.
signal reserve_burned(fuel: float)
## Phoenix Feather: a crash or an empty tank brought the car back.
signal revived

const NO_TARGET := Vector2i(1 << 30, 1 << 30)
## Helicopter Wings: how fast the car reaches its climb speed (units/s²), and
## the extra fuel per second it burns while flying.
const FLY_ACCELERATION := 3200.0
const FLY_FUEL_USE := 1.0
## Wheel centres from the car's centre (x), for Spiked Wheels.
const WHEEL_X := 18.0
## Fall damage: falls of up to SAFE_FALL_BLOCKS are free; every block more
## deals FALL_DAMAGE_PER_BLOCK (times the fall_damage stat: Crash Helmet).
## Gold Tread: its wheel power counts while the cargo holds this much gold.
const TREAD_GOLD := 10
const SAFE_FALL_BLOCKS := 2
const FALL_DAMAGE_PER_BLOCK := 8.0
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
## Long Drill / Wide Drill: every extra block a hit reaches (behind or beside
## the target) takes this share of the hit's damage.
const EXTRA_DRILL_SHARE := 0.5
const REBOUND_EVERY := 4
const REBOUND_BONUS := 0.5
## Deep Bore: each block broken digging straight down adds a stack of
## BORE_STACK_POWER drill power, up to BORE_MAX_STACKS.
const BORE_STACK_POWER := 2.0
const BORE_MAX_STACKS := 10
## Gold Rush: breaking gold ore gives the next RUSH_HITS drill hits RUSH_POWER more.
const RUSH_HITS := 3
const RUSH_POWER := 10.0
## Battering Ram: driving RAM_MIN_RUN+ cells straight into a wall hits it for
## RAM_MULT x dig damage.
const RAM_MIN_RUN := 2
const RAM_MULT := 3.0
## Road Fury: each cell driven straight adds FURY_STACK_POWER wheel power, up
## to FURY_MAX_STACKS.
const FURY_STACK_POWER := 2.0
const FURY_MAX_STACKS := 10
## Gold Grinder: cutting gold ore with the wheels doubles the next GRINDER_CUTS cuts.
const GRINDER_CUTS := 5
## Gold Odometer: a gold nugget every ODOMETER_CELLS cells driven.
const ODOMETER_CELLS := 15
## Scrap Trailer: what the towed cart adds.
const TRAILER_CARGO := 10.0
const TRAILER_FUEL := 50.0
const TRAILER_WHEEL_POWER := 5.0
## Spiked Wheels: every wheel cut deals wheel_saw x WHEEL_SAW_MULT x dig
## damage, only while the car rolls; rolling onto a new cell bites its floor
## for WHEEL_BITE x that. Standing still (drilling a wall) the wheels don't cut.
const WHEEL_SAW_MULT := 1.5
const WHEEL_BITE := 3.0
## An empty tank stalls the car: it stops dead (input ignored, nothing
## animates) and after STALL_TIME seconds stalled the run ends.
const STALL_TIME := 5.0

@export var acceleration := 2400.0
@export var gravity := 2400.0
@export var max_fall_speed := 1600.0
@export_group("Fuel use per second")
@export var idle_fuel_use := 0.0
@export var drive_fuel_use := 0.5

var stats := StatBlock.new({
	&"max_hull": 100.0,
	&"max_fuel": 100.0,
	&"move_speed": 360.0,
	&"drill_power": 10.0,  # damage per drill hit = (drill_power + dig_<material>) / 10
	&"fuel_per_hit": 0.5,  # fuel used by each drill hit
	&"dig_soil": 0.0,      # extra drill power per material
	&"dig_rock": 0.0,
	&"dig_crystal": 0.0,
	&"dig_ore": 0.0,
	&"dig_valuable": 0.0,  # extra drill power on ores and crystals (Ore Bit part)
	&"fuel_saving": 0.0,   # fuel per second saved on idle/drive/dig use
	&"drill_reach": 0.0,   # extra blocks drilled behind the target (Long Drill part)
	&"drill_width": 0.0,   # extra blocks drilled on each side of the target (Wide Drill part)
	&"bedrock_drill": 0.0, # 1+: bedrock can be dug (Bedrock Breaker part, Terrain.BEDROCK_DRILL_HEALTH)
	&"rotor_saw": 0.0,     # 1+: while flying, blocks beside and above take drill damage, free (Rotor Saw part)
	&"fault_line": 0.0,    # 1+: a drilled-out block shatters touching blocks of its kind (Fault Line part)
	&"rebound_hammer": 0.0, # 1+: every REBOUND_EVERY-th drill hit deals more (Rebound Hammer part)
	&"deep_bore": 0.0,     # 1+: digging straight down stacks drill power (Deep Bore part)
	&"gold_rush": 0.0,     # 1+: breaking gold ore powers up the next drill hits (Gold Rush part)
	&"fuel_per_gold": 0.0, # fuel restored for every gold collected (Gold Burner part)
	&"cargo": 20.0,        # ores / crystals the inventory holds (Cargo Rack part)
	&"gem_double": 0.0,    # chance a mined crystal drops a second gem (Idol Scale relic)
	# double_<item>: chance a mined <item> drops one more (above 1: more than one);
	# Basic machine: double_gold 0.5, raised by the Twin Nugget Charm relic. Unset = 0.
	&"shop_compass": 0.0,  # 1+: an arrow points to the nearest shop (Trader's Compass part)
	&"station_radar": 0.0, # 1+: an arrow points to the nearest gas station (Gas Radar part)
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
	&"wheel_saw": 0.0,     # share of drill damage the wheels deal to the floor while driving (Spiked Wheels part)
	&"wheel_power": 0.0,   # extra drill power on wheel cuts (Scrap Trailer)
	&"battering_ram": 0.0, # 1+: driving RAM_MIN_RUN+ cells into a wall rams it (Battering Ram part)
	&"wide_plough": 0.0,   # 1+: the wheels also cut the floor cell ahead (Wide Plough part)
	&"trailer": 0.0,       # 1+: a towed cart: rolls over 1-block holes, more cargo / tank / wheel power (Scrap Trailer part)
	&"gold_grinder": 0.0,  # 1+: wheel-cut gold doubles the next GRINDER_CUTS cuts (Gold Grinder part)
	&"road_fury": 0.0,     # 1+: driving straight stacks wheel power (Road Fury part)
	&"gold_odometer": 0.0, # 1+: a gold nugget every ODOMETER_CELLS cells driven (Gold Odometer part)
	&"side_power": 0.0,    # extra drill power drilling sideways (Side Bit part)
	&"gold_ballast": 0.0,  # sideways drill power per gold in cargo, at most this much (Gold Ballast part)
	# Stand-ins for the fuel commons on machines without fuel:
	&"gold_tread": 0.0,    # wheel power while the cargo holds TREAD_GOLD+ gold (Gold Tread part)
	&"fly_speed": 0.0,     # climb speed while holding fly_up, 0 = can't fly (Helicopter Wings part)
	&"money_per_soil": 0.0, # money per plain block dug: dirt / clay (Gravedigger Shovel relic)
	&"money_per_rock": 0.0, # stone / granite (Rock Crusher relic)
	&"free_fuel": 0.0,     # 1+: gas station fill-ups cost nothing (Gas Card relic)
	&"free_repair": 0.0,   # 1+: repair shop repairs cost nothing (5 Year Warranty relic)
	&"miner_offer_extra": 0.0, # more gifts in the old miner's offer (Miner's Bell relic)
	&"shop_stock": 0.0,    # 1+: shops stock more parts (Loyalty Card relic)
	&"shop_discount": 0.0, # share off shop prices (Haggler's Horn relic)
	&"shop_repair": 0.0,   # hull repaired on the first visit to each shop (Emergency Kit relic)
	&"shop_restock": 0.0,  # 1+: every shop can restock its parts once (Restock Token relic)
	&"shop_tip": 0.0,      # money per shop visited, paid on the first visit to a shop (Tip Jar relic)
	&"crystal_cargo_free": 0.0, # 1+: crystals take no cargo room (Cargo Compactor relic)
	&"gold_cargo_free": 0.0, # 1+: gold takes no cargo room (Gold Hopper relic)
	&"fall_damage": 1.0,   # share of fall damage taken (Crash Helmet relic: -50%)
	&"relic_repair": 0.0,  # hull repaired by every relic block dug (Welding Torch relic)
	&"wheel_raffle": 0.0,  # 1+: the lucky wheel's prizes are doubled (Raffle Ticket relic)
	&"wheel_rigged": 0.0,  # 1+: the lucky wheel lands on its jackpot (Rigged Wheel relic)
	&"gambler_xray": 0.0,  # 1+: the gambler's nugget shows through the cans (X-Ray Goggles relic)
	&"miner_foil_all": 0.0, # 1+: every gift on offer is foiled (Old Miner's Pick relic)
	&"miner_picks_extra": 0.0, # more of the miner's gifts taken (Twin Gift relic)
	&"games_double": 0.0,  # 1+: the lucky wheel and the gambler pay double (Encore Horn relic)
	&"vault_double": 0.0,  # 1+: the vault crack pays double (Safecracker's Stethoscope relic)
	&"grab_double": 0.0,  # 1+: Smash & Grab pays double (Bottomless Loot Sack relic)
	&"echo_finds": 0.0,    # artifacts found after the Echo Idol that bring another (ArtifactManager.echo_left counts down)
	&"relic_compass": 0.0, # 1+: an arrow points to the nearest relic block (Mother Lode Map relic)
	&"eye_sight": 0.0,     # 1+: an eye totem shows the nearest other eye (All-Seeing Eye relic)
	&"phoenix": 0.0,       # chance a crash / empty tank brings the car back, once (Phoenix Feather relic)
	&"fuel_per_coal": 0.0, # fuel from every coal ore mined (Coal Stoker relic)
	&"gold_reserve": 0.0,  # fuel a cargo gold burns for when the tank runs dry (Gold Reserve relic)
	&"midas_chance": 0.0,  # chance a mined ore drops as gold (Midas Touch relic)
	&"carburetor_fuel": 0.0, # a gold nugget for every this much fuel burned (Alchemist's Carburetor relic)
	&"gold_pick": 0.0,     # 1+: gold ore breaks in one hit (Gold Pick part)
	&"coal_chance": 0.0,   # chance per stone block dug to drop a lump of coal (Canary Cage relic)
	&"lucky_chance": 0.0,  # chance per block dug to drop a gold nugget (Lucky Dice relic)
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
## Cells driven along the floor in one direction without stopping or turning
## (Battering Ram, Road Fury), and the direction.
var run_cells := 0
var _run_dir := 0
var _last_column := 0
## Gold Odometer: cells driven toward the next nugget.
var odometer := 0
## Gold Grinder: doubled wheel cuts left.
var grinder_cuts := 0
## Scrap Trailer: the car is rolling over a 1-block hole.
var _bridging := false
## Alchemist's Carburetor: fuel burned toward the next gold nugget.
var carburetor_burned := 0.0
## Phoenix Feather: it has burned up (brought the car back once).
var phoenix_used := false
## Seconds stalled on an empty tank (see STALL_TIME).
var stall_time := 0.0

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


func heal(amount: float) -> void:
	if is_dead:
		return
	hull = minf(hull + amount, max_hull())
	hull_changed.emit(hull, max_hull())


func add_fuel(amount: float) -> void:
	if is_dead or not uses_fuel:
		return
	fuel = minf(fuel + amount, max_fuel())
	if fuel > 0.0:
		stall_time = 0.0
	fuel_changed.emit(fuel, max_fuel())


## The tank ran dry: the car stands dead until fuel comes back or STALL_TIME runs out.
func is_stalled() -> bool:
	return uses_fuel and not infinite_fuel and fuel <= 0.0


## Ends the car. A crash or an empty tank (`revivable`; not the worm) may
## bring it back instead with the Phoenix Feather.
func die(reason: String, revivable := true) -> void:
	if is_dead:
		return
	if revivable and _phoenix_revives():
		return
	is_dead = true
	velocity = Vector2.ZERO
	_stop_digging()
	_visual.modulate = Color(0.45, 0.45, 0.45)
	died.emit(reason)


## Phoenix Feather: a PHOENIX_CHANCE roll; on success the feather burns up
## and the car comes back with a full hull and tank.
func _phoenix_revives() -> bool:
	if phoenix_used or randf() >= stats.get_value(&"phoenix"):
		return false
	phoenix_used = true
	hull = max_hull()
	fuel = max_fuel()
	stall_time = 0.0
	hull_changed.emit(hull, max_hull())
	fuel_changed.emit(fuel, max_fuel())
	revived.emit()
	return true


func _physics_process(delta: float) -> void:
	if is_dead or terrain == null:
		return
	var stalled := is_stalled()
	_visual.stalled = stalled
	if stalled:
		stall_time += delta
		if stall_time >= STALL_TIME:
			die("Out of fuel")
			return
	else:
		stall_time = 0.0
	var dir := 0 if stalled else int(signf(Input.get_axis(&"move_left", &"move_right")))
	var dig_down := not stalled and Input.is_action_pressed(&"dig_down")
	var fly_speed := stats.get_value(&"fly_speed")
	var up := not stalled and Input.is_action_pressed(&"fly_up") and not dig_down
	_flying = fly_speed > 0.0 and up
	if dir != 0:
		facing = dir

	var target := _find_dig_target(dir, dig_down)
	if target != NO_TARGET:
		_dig(target, delta)
	else:
		_stop_digging()

	var move_speed := stats.get_value(&"move_speed")
	var digging_down := _is_digging and _dig_cell.y > _current_cell().y
	_bridging = _over_small_hole(dir, dig_down)
	if digging_down or (dig_down and is_on_floor()):
		velocity.x = _pull_to_column_center(move_speed)
	elif _is_digging:
		velocity.x = 0.0
	elif stalled:
		velocity.x = 0.0
	else:
		velocity.x = move_toward(velocity.x, dir * move_speed, acceleration * delta)
	if _flying:
		velocity.y = move_toward(velocity.y, -fly_speed, FLY_ACCELERATION * delta)
		_fall_start_y = global_position.y  # a flight never counts as a fall
	elif _bridging:
		velocity.y = 0.0
		_fall_start_y = global_position.y
	else:
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

	var was_on_floor := is_grounded()
	var impact_speed := velocity.y
	move_and_slide()
	if was_on_floor and not is_grounded():
		_fall_start_y = global_position.y
	elif not is_grounded():
		_fall_start_y = minf(_fall_start_y, global_position.y)
	elif not was_on_floor:
		_on_landed(impact_speed)

	if bore_stacks > 0 and (_flying or _current_cell().x != _bore_column):
		bore_stacks = 0
	_track_driving(dir)
	_saw_floor(delta, dir)
	_rotor_saw(delta)
	_use_fuel(delta, dir)
	_visual.facing = facing
	_visual.drilling = _is_digging
	_visual.drill_down = digging_down
	_visual.drill_reach = int(stats.get_value(&"drill_reach"))
	_visual.drill_width = int(stats.get_value(&"drill_width"))
	_visual.springs = stats.get_value(&"pogo_stomp") > 0.0
	_visual.pogo_charge = pogo_charge()
	_visual.rotor = fly_speed > 0.0
	_visual.chainsaw = stats.get_value(&"wheel_saw") > 0.0
	_visual.trailer = stats.get_value(&"trailer") > 0.0
	_visual.battering_ram = stats.get_value(&"battering_ram") > 0.0
	_visual.pile_driver = _visual.springs
	_visual.carbide_tip = stats.get_value(&"bedrock_drill") > 0.0
	_visual.rotor_saw = stats.get_value(&"rotor_saw") > 0.0
	_visual.hammer_ready = hammer_ready()
	terrain.bedrock_health = Terrain.BEDROCK_DRILL_HEALTH if _visual.carbide_tip else 0
	_visual.driving = is_grounded() and (absf(velocity.x) > 20.0 or (dir != 0 and _visual.chainsaw))
	_visual.flying = _flying


func _on_stat_changed(stat: StringName) -> void:
	match stat:
		&"trailer":
			_fit_trailer()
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
		take_damage(fall_damage(fall_blocks), "Fell too far")
	elif fall_blocks >= POGO_MIN_FALL and not is_dead:
		_pogo_stomp(fall_blocks)


## Hull damage a landing after `fall_blocks` deals (flat): FALL_DAMAGE_PER_BLOCK
## for every whole block past SAFE_FALL_BLOCKS.
func fall_damage(fall_blocks: float) -> float:
	var blocks := floori(fall_blocks + 0.25) - SAFE_FALL_BLOCKS
	return maxf(0.0, blocks * FALL_DAMAGE_PER_BLOCK) * stats.get_value(&"fall_damage")


## Pogo Stomp: hits pogo_cells for dig damage + POGO_DAMAGE_PER_BLOCK per
## block fallen, then hops the car back up (hold fly_up to fly on).
func _pogo_stomp(fall_blocks: float) -> void:
	for cell in pogo_cells(fall_blocks):
		if terrain.is_diggable(cell):
			terrain.damage_block(cell, drill_damage(cell) + POGO_DAMAGE_PER_BLOCK * fall_blocks, &"drill", Vector2i.DOWN)
	var hop := (POGO_HOP + stats.get_value(&"pogo_hop")) * Terrain.BLOCK_SIZE
	velocity.y = -sqrt(2.0 * gravity * hop)
	bounced.emit()


## Pogo Stomp tier of the fall so far (0: too short, 1: 1 block, 2: 3 wide,
## 3: 5 wide): the springs glow brighter as it rises.
func pogo_charge() -> int:
	if stats.get_value(&"pogo_stomp") <= 0.0 or is_grounded() or _flying:
		return 0
	var fallen := (global_position.y - _fall_start_y) / Terrain.BLOCK_SIZE
	if fallen >= POGO_WIDEST_FALL:
		return 3
	if fallen >= POGO_WIDE_FALL:
		return 2
	return 1 if fallen >= POGO_MIN_FALL else 0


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


## Scrap Trailer: the towed cart adds TRAILER_CARGO cargo, TRAILER_FUEL tank
## and TRAILER_WHEEL_POWER wheel power while fitted.
func _fit_trailer() -> void:
	var fuel_before := max_fuel()
	stats.remove_source(&"scrap_trailer")
	if stats.get_value(&"trailer") > 0.0:
		stats.add_modifier(&"cargo", TRAILER_CARGO, 0.0, &"scrap_trailer")
		stats.add_modifier(&"max_fuel", TRAILER_FUEL, 0.0, &"scrap_trailer")
		stats.add_modifier(&"wheel_power", TRAILER_WHEEL_POWER, 0.0, &"scrap_trailer")
	add_fuel(max_fuel() - fuel_before)


## On the floor, or rolling over a 1-block hole with the Scrap Trailer.
func is_grounded() -> bool:
	return is_on_floor() or _bridging


## Scrap Trailer: while driving (not digging down), a hole one block wide
## under the car is bridged - the cart behind and the floor ahead hold it up.
func _over_small_hole(dir: int, dig_down: bool) -> bool:
	if stats.get_value(&"trailer") <= 0.0 or dir == 0 or dig_down or _flying or velocity.y < -1.0:
		return false
	if not (is_on_floor() or _bridging):
		return false
	var below := _current_cell() + Vector2i.DOWN
	return not terrain.has_block(below) and terrain.has_block(below - Vector2i(dir, 0)) and terrain.has_block(below + Vector2i(dir, 0))


## Counts cells driven along the floor: run_cells (straight, cleared by
## stopping or turning; Battering Ram, Road Fury) and the Gold Odometer.
func _track_driving(dir: int) -> void:
	var column := _current_cell().x
	if column != _last_column:
		var step := signi(column - _last_column)
		if is_grounded() and not _flying and absi(column - _last_column) == 1:
			run_cells = run_cells + 1 if step == _run_dir else 1
			_run_dir = step
			_count_odometer()
			_wheel_bite()
		else:
			run_cells = 0
		_last_column = column
	if dir != _run_dir or (not is_grounded() and not _bridging):
		run_cells = 0


func _count_odometer() -> void:
	if stats.get_value(&"gold_odometer") <= 0.0:
		return
	odometer += 1
	if odometer >= ODOMETER_CELLS:
		odometer = 0
		odometer_gold.emit(global_position - Vector2(_run_dir * Terrain.BLOCK_SIZE * 0.6, 20.0))


## Road Fury stacks now (each FURY_STACK_POWER wheel power).
func fury_stacks() -> int:
	return mini(run_cells, FURY_MAX_STACKS) if stats.get_value(&"road_fury") > 0.0 else 0


## Cargo room in use: every ore and crystal carried, but crystals ride free
## with the Cargo Compactor and gold with the Gold Hopper.
func cargo_load() -> int:
	var total := 0
	for item: StringName in Run.inventory:
		if takes_cargo(item):
			total += Run.inventory[item]
	return total


## Whether `item` takes a cargo slot (crystals don't with the Cargo
## Compactor, gold doesn't with the Gold Hopper).
func takes_cargo(item: StringName) -> bool:
	if item == &"gold" and stats.get_value(&"gold_cargo_free") > 0.0:
		return false
	return not (stats.get_value(&"crystal_cargo_free") > 0.0 and Items.CRYSTALS.has(item))


## Gold Tread: its wheel power while the cargo holds TREAD_GOLD+ gold.
func tread_power() -> float:
	return stats.get_value(&"gold_tread") if Run.inventory.get(&"gold", 0) >= TREAD_GOLD else 0.0


## Gold Ballast: sideways drill power from the gold in cargo.
func ballast_power() -> float:
	return minf(float(Run.inventory.get(&"gold", 0)), stats.get_value(&"gold_ballast"))


## Driving / flying fuel use over time (standing still is free). Drilling instead pays per hit (see _hit).
func _use_fuel(delta: float, dir: int) -> void:
	if _is_digging:
		return
	var rate := drive_fuel_use if dir != 0 else idle_fuel_use
	if rate > 0.0:
		rate = maxf(0.1, rate - stats.get_value(&"fuel_saving"))
	if _flying:
		rate += maxf(0.0, FLY_FUEL_USE - stats.get_value(&"fly_fuel_saving"))
	_spend_fuel(rate * delta)


## Burns fuel. Alchemist's Carburetor: every carburetor_fuel burned drops a
## gold nugget. Gold Reserve: a dry tank burns a cargo gold for gold_reserve
## fuel instead of ending the run.
func _spend_fuel(amount: float) -> void:
	if is_dead or not uses_fuel or infinite_fuel or amount <= 0.0:
		return
	fuel -= amount
	var per_nugget := stats.get_value(&"carburetor_fuel")
	if per_nugget > 0.0:
		carburetor_burned += amount
		while carburetor_burned >= per_nugget:
			carburetor_burned -= per_nugget
			carburetor_gold.emit(global_position - Vector2(facing * Terrain.BLOCK_SIZE * 0.6, 20.0))
	var reserve := stats.get_value(&"gold_reserve")
	if fuel <= 0.0 and reserve > 0.0 and Run.inventory.get(&"gold", 0) > 0:
		Run.remove_item(&"gold")
		fuel += reserve
		reserve_burned.emit(reserve)
	if fuel <= 0.0:
		fuel = 0.0
		_stop_digging()  # the car stalls (see STALL_TIME)
	fuel_changed.emit(fuel, max_fuel())


func _current_cell() -> Vector2i:
	return terrain.cell_at(global_position)


func _find_dig_target(dir: int, dig_down: bool) -> Vector2i:
	var cell := _current_cell()
	if not is_grounded():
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
		if cell.y == _current_cell().y and run_cells >= RAM_MIN_RUN and stats.get_value(&"battering_ram") > 0.0:
			if _ram(cell):
				return
	_drill_timer += delta
	while _drill_timer >= DRILL_TICK and _dig_cell == cell and not is_dead:
		_drill_timer -= DRILL_TICK
		_hit(cell)


## One drill hit: costs fuel and deals drill_damage() to the block. Damage
## stays on the block (Terrain.damage_at) if the drill moves away.
## Battering Ram: a run-up into a wall hits it for RAM_MULT x dig damage
## (sideways bonuses included). True if the block broke.
func _ram(cell: Vector2i) -> bool:
	var direction := cell - _current_cell()
	run_cells = 0
	rammed.emit(cell)
	var broke := terrain.damage_block(cell, drill_damage(cell, side_power()) * RAM_MULT, &"drill", direction)
	if broke:
		_stop_digging()
	return broke


## Extra drill power drilling sideways: Side Bit and Gold Ballast.
func side_power() -> float:
	return stats.get_value(&"side_power") + ballast_power()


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
	if direction.y == 0:
		bonus += side_power()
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
		var share := 1.0 if target == cell else EXTRA_DRILL_SHARE
		if not terrain.damage_block(target, drill_damage(target, bonus) * power_scale * share, &"drill", direction):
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
	if fury_stacks() > 0:
		list.append({"id": &"road_fury", "text": "FURY x%d" % fury_stacks(), "color": Color(1, 0.4, 0.25)})
	if grinder_cuts > 0:
		list.append({"id": &"gold_grinder", "text": "GRINDER %d" % grinder_cuts, "color": Color(1, 0.82, 0.2)})
	if stats.get_value(&"gold_odometer") > 0.0:
		list.append({"id": &"gold_odometer", "text": "ODO %d/%d" % [odometer, ODOMETER_CELLS], "color": Color(0.85, 0.8, 0.7)})
	if tread_power() > 0.0:
		list.append({"id": &"gold_tread", "text": "TREAD +%d" % int(tread_power()), "color": Color(1, 0.82, 0.2)})
	if ballast_power() > 0.0:
		list.append({"id": &"gold_ballast", "text": "BALLAST +%d" % int(ballast_power()), "color": Color(1, 0.82, 0.2)})
	return list


## Spiked Wheels: while rolling along the floor, every DRILL_TICK the
## blocks under the wheels take a cut (no fuel, no ticks: driving pays its
## ticks), so the car cuts into the floor as it goes. A car standing still
## (pushing into a wall it drills) doesn't cut the floor.
func _saw_floor(delta: float, _dir: int) -> void:
	var share := stats.get_value(&"wheel_saw")
	var rolling := absf(velocity.x) >= 20.0
	if share <= 0.0 or not is_grounded() or _flying or not rolling:
		_saw_timer = 0.0
		return
	_saw_timer += delta
	while _saw_timer >= DRILL_TICK:
		_saw_timer -= DRILL_TICK
		_cut_floor(share)


## Spiked Wheels: rolling onto a new cell, the wheels bite its floor (WHEEL_BITE cuts at once).
func _wheel_bite() -> void:
	var share := stats.get_value(&"wheel_saw")
	if share > 0.0 and not _flying:
		_cut_floor(share * WHEEL_BITE)


## One wheel cut: wheel_cells take share x dig damage (+ wheel_power and
## Road Fury stacks), doubled while Gold Grinder cuts are left; cutting out
## gold ore refills them.
func _cut_floor(share: float) -> void:
	var power := stats.get_value(&"wheel_power") + fury_stacks() * FURY_STACK_POWER + tread_power()
	if grinder_cuts > 0:
		share *= 2.0
		grinder_cuts -= 1
	var struck_gold := false
	for cell in wheel_cells():
		if not terrain.is_diggable(cell):
			continue
		var block := terrain.get_block(cell)
		if terrain.damage_block(cell, drill_damage(cell, power) * share * WHEEL_SAW_MULT, &"drill", Vector2i.DOWN):
			struck_gold = struck_gold or block == Terrain.Block.GOLD
	if struck_gold and stats.get_value(&"gold_grinder") > 0.0:
		grinder_cuts = GRINDER_CUTS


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


## The floor cells the wheels cut: under the car's two wheels (one if both
## are on it). The Wide Plough widens the cut to the car + the Scrap Trailer
## behind (if fitted) + one more cell ahead.
func wheel_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: float in [-WHEEL_X, WHEEL_X]:
		var cell := terrain.cell_at(global_position + Vector2(x, _half_size.y + 4.0))
		if not cells.has(cell):
			cells.append(cell)
	var below := _current_cell() + Vector2i.DOWN
	if stats.get_value(&"wide_plough") > 0.0:
		if stats.get_value(&"trailer") > 0.0 and not cells.has(below - Vector2i(facing, 0)):
			cells.append(below - Vector2i(facing, 0))
		if not cells.has(below + Vector2i(facing, 0)):
			cells.append(below + Vector2i(facing, 0))
	return cells


## Every cell one drill hit on `cell` reaches: the target, `drill_reach` more
## behind it (along `direction`) and `drill_width` more on each side of each
## (all but the target take EXTRA_DRILL_SHARE of the damage, see _hit).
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
## Gold Pick: gold ore breaks in one hit.
func drill_damage(cell: Vector2i, bonus_power := 0.0) -> float:
	if stats.get_value(&"gold_pick") > 0.0 and terrain.get_block(cell) == Terrain.Block.GOLD:
		return float(terrain.health(cell))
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
