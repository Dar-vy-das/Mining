class_name Player
extends CharacterBody2D
## Mining car. Drives left/right, digs the block it pushes against, digs
## straight down while "dig_down" is held.
## Has hull (HP) and fuel; all tunable numbers live in `stats` so artifacts,
## machines and difficulty can modify them.

## Pogo Springs bounced the car off a long fall.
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
## Pile Driver: shorter falls (in blocks) don't hammer the ground.
const STOMP_MIN_FALL := 0.9
## Pogo Springs: a landing from at least POGO_MIN_FALL blocks bounces the car
## back up at POGO_BOUNCE of its impact speed, at most POGO_MAX_SPEED (a small
## hop, well under a block).
const POGO_MIN_FALL := 2.0
const POGO_BOUNCE := 0.4
const POGO_MAX_SPEED := 600.0
## Seconds between drill hits. Each hit deals drill_damage() and costs fuel_per_hit.
const DRILL_TICK := 0.1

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
	&"fuel_saving": 0.0,   # fuel per second saved on idle/drive/dig use
	&"fall_damage": 1.0,   # fall damage multiplier
	&"drill_reach": 0.0,   # extra blocks drilled behind the target (Long Drill part)
	&"drill_width": 0.0,   # extra blocks drilled on each side of the target (Wide Drill part)
	&"extra_life": 0.0,    # deaths the car survives once each (Ejector Seat part)
	&"bedrock_drill": 0.0, # 1+: bedrock can be dug (Bedrock Breaker part, Terrain.BEDROCK_DRILL_HEALTH)
	&"rotor_saw": 0.0,     # 1+: while flying, blocks beside and above take drill damage, free (Rotor Saw part)
	&"fly_side_dig": 0.0,  # 1+: while flying, drill sideways into walls (Gyro Bore relic)
	&"roof_drill": 0.0,    # 1+: holding fly_up under a ceiling drills it (Roof Drill part)
	&"cargo": 20.0,        # ores / crystals the inventory holds (Cargo Rack part)
	&"gem_double": 0.0,    # chance a mined crystal drops a second gem (Idol Scale relic)
	# double_<item>: chance a mined <item> drops one more (above 1: more than one);
	# Basic machine: double_gold 0.5, raised by the Gold Sieve part. Unset = 0.
	&"shop_compass": 0.0,  # 1+: an arrow points to the nearest shop (Trader's Compass part)
	&"relic_compass": 0.0, # 1+: an arrow points to the nearest relic block (Relic Dowser part)
	&"gold_finder": 0.0,   # 1+: an arrow points to the nearest gold ore below (Gold Sniffer part)
	&"magnet_range": 0.0,  # blocks around the car dropped ore / gems fly in from (Magnet part)
	&"stomp": 0.0,         # damage dealt to the ground under the wheels per block fallen on landing (Pile Driver part)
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

	_saw_floor(delta)
	_rotor_saw(delta)
	_use_fuel(delta, dir)
	_visual.facing = facing
	_visual.drilling = _is_digging
	_visual.drill_down = digging_down
	_visual.drill_reach = int(stats.get_value(&"drill_reach"))
	_visual.drill_width = int(stats.get_value(&"drill_width"))
	_visual.springs = stats.get_value(&"fall_damage") <= 0.0
	_visual.ejector_seats = ejections_left()
	_visual.flamethrower = Run.upgrade_level(&"flamethrower_drill") > 0
	_visual.turbos = Run.upgrade_level(&"turbo_drill") > 0
	_visual.rotor = fly_speed > 0.0
	_visual.roof_drill = stats.get_value(&"roof_drill") > 0.0
	_visual.drill_up = _is_digging and _dig_cell.y < _current_cell().y
	_visual.chainsaw = stats.get_value(&"wheel_saw") > 0.0
	_visual.pile_driver = stats.get_value(&"stomp") > 0.0
	_visual.carbide_tip = stats.get_value(&"bedrock_drill") > 0.0
	_visual.rotor_saw = stats.get_value(&"rotor_saw") > 0.0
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
	var damage := maxf(0.0, impact_speed - SAFE_LANDING_SPEED) * FALL_DAMAGE_PER_SPEED
	take_damage(damage * stats.get_value(&"fall_damage"), "Fell too far")
	# Pogo Springs (no fall damage): a long fall bounces the car a little.
	if stats.get_value(&"fall_damage") <= 0.0 and fall_blocks >= POGO_MIN_FALL and not is_dead:
		velocity.y = -minf(impact_speed * POGO_BOUNCE, POGO_MAX_SPEED)
		bounced.emit()
	# Pile Driver: the landing hammers the blocks under the wheels, harder
	# the further the car fell (a full block at least).
	var stomp := stats.get_value(&"stomp")
	if stomp > 0.0 and fall_blocks >= STOMP_MIN_FALL and terrain != null and not is_dead:
		for cell in wheel_cells():
			terrain.damage_block(cell, stomp * fall_blocks, &"drill", Vector2i.DOWN)


## Idle/driving fuel use over time. Drilling instead pays per hit (see _hit).
func _use_fuel(delta: float, dir: int) -> void:
	if _is_digging:
		return
	var rate := drive_fuel_use if dir != 0 else idle_fuel_use
	rate = maxf(0.1, rate - stats.get_value(&"fuel_saving"))
	if _flying:
		rate += FLY_FUEL_USE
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
func _hit(cell: Vector2i) -> void:
	_spend_fuel(stats.get_value(&"fuel_per_hit"))
	if is_dead:
		return
	drilled.emit()
	var direction := cell - _current_cell()
	if terrain.health(cell) - terrain.damage_at(cell) <= drill_damage(cell) + 0.001:
		_is_digging = false
		_dig_cell = NO_TARGET
	for target in drill_cells(cell, direction):
		if target == cell or terrain.is_diggable(target):
			terrain.damage_block(target, drill_damage(target), &"drill", direction)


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
## car (rotor_cells) takes drill damage. Hits cost no fuel and no ticks:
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
				terrain.damage_block(cell, drill_damage(cell), &"drill", cell - here)


## The cells the Rotor Saw reaches: both sides, above, and the upper corners.
func rotor_cells() -> Array[Vector2i]:
	var cell := _current_cell()
	return [cell + Vector2i.LEFT, cell + Vector2i.RIGHT, cell + Vector2i.UP,
			cell + Vector2i(-1, -1), cell + Vector2i(1, -1)]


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


## Damage per drill hit on the block at cell: (drill power + material bonus) / 10.
func drill_damage(cell: Vector2i) -> float:
	var material := terrain.material_of(cell)
	var power := stats.get_value(&"drill_power")
	if material:
		power += stats.get_value(StringName("dig_" + material))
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
