class_name Drops
extends Node2D
## Mined ores and crystals drop as loose pickups (like in a block game): they
## pop out of the broken block, fall with gravity, bounce and rest on the
## ground, bobbing. Driving into one (within PICKUP_RADIUS of the car) picks
## it up into the inventory (`collected`) if there is room in the cargo hold
## (player stat cargo); a full hold leaves drops lying. The Junk Magnet part
## (magnet_range, blocks) pulls drops within range to the car, through rock. Drops the worm's
## head passes over are eaten; drops in pruned rows are gone.
## All drops are drawn by this node in one _draw.

signal collected(item: StringName, at: Vector2)

const GRAVITY := 1800.0
const RADIUS := 11.0
## Car centre to drop centre distance that picks a drop up.
const PICKUP_RADIUS := 52.0
## How fast magnetised drops fly to the car (speeds up as they go).
const MAGNET_SPEED := 500.0
const MAGNET_ACCEL := 1600.0
## Ignore pickups for this long after a drop pops out, so it visibly flies.
const PICKUP_DELAY := 0.15

var _terrain: Terrain
var _player: Player
## Each: {item, pos, vel, age, magnet}
var _drops: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _time := 0.0


func setup(terrain: Terrain, player: Player) -> void:
	_terrain = terrain
	_player = player
	_rng.randomize()
	if not terrain.rows_pruned.is_connected(_on_rows_pruned):
		terrain.rows_pruned.connect(_on_rows_pruned)


func count() -> int:
	return _drops.size()


## Drops `item` at world position `at` with a little upward pop.
func spawn(item: StringName, at: Vector2) -> void:
	_drops.append({
		"item": item, "pos": to_local(at), "age": 0.0, "magnet": false,
		"vel": Vector2(_rng.randf_range(-70.0, 70.0), -_rng.randf_range(220.0, 320.0)),
	})
	queue_redraw()


## Picks up every drop at once (cheats, tests).
func collect_all() -> void:
	var all := _drops
	_drops = []
	for drop in all:
		collected.emit(drop.item, to_global(drop.pos))
	queue_redraw()


## Removes the drops inside a world rect (the worm's head eats them).
func eat_in(rect: Rect2) -> void:
	var before := _drops.size()
	_drops = _drops.filter(func(d: Dictionary) -> bool: return not rect.has_point(to_global(d.pos)))
	if _drops.size() != before:
		queue_redraw()


func _on_rows_pruned(to_row: int) -> void:
	var top := to_row * Terrain.BLOCK_SIZE
	_drops = _drops.filter(func(d: Dictionary) -> bool: return to_global(d.pos).y >= top)


func _process(delta: float) -> void:
	_time += delta
	if _drops.is_empty() or _terrain == null:
		return
	var car := to_local(_player.global_position) if _player else Vector2.INF
	var room := int(_player.stats.get_value(&"cargo")) - Run.cargo_count() if _player else 0
	var can_pick := _player != null and not _player.is_dead and room > 0
	var magnet := _player.stats.get_value(&"magnet_range") * Terrain.BLOCK_SIZE if _player else 0.0
	var kept: Array[Dictionary] = []
	for drop in _drops:
		drop.age += delta
		var to_car: Vector2 = car - drop.pos
		var distance := to_car.length()
		if can_pick and drop.age >= PICKUP_DELAY:
			if distance <= PICKUP_RADIUS and room > 0:
				room -= 1
				collected.emit(drop.item, to_global(drop.pos))
				continue
			if magnet > 0.0 and distance <= magnet + PICKUP_RADIUS:
				drop.magnet = true
		if drop.magnet and can_pick and room > 0:
			var speed := maxf(drop.vel.length() + MAGNET_ACCEL * delta, MAGNET_SPEED)
			drop.vel = to_car.normalized() * speed
			drop.pos += drop.vel * delta
		else:
			drop.magnet = false
			_fall(drop, delta)
		kept.append(drop)
	_drops = kept
	queue_redraw()


## Gravity, bouncing off the ground and walls, resting on the floor.
func _fall(drop: Dictionary, delta: float) -> void:
	drop.vel.y = minf(drop.vel.y + GRAVITY * delta, 1400.0)
	var next: Vector2 = drop.pos + drop.vel * delta
	# Walls.
	if drop.vel.x != 0.0 and _solid(next + Vector2(signf(drop.vel.x) * RADIUS, 0)):
		drop.vel.x *= -0.3
		next.x = drop.pos.x
	# Floor (and ceiling).
	if drop.vel.y > 0.0 and _solid(next + Vector2(0, RADIUS)):
		var cell := _terrain.cell_at(to_global(next + Vector2(0, RADIUS)))
		next.y = to_local(_terrain.cell_center(cell)).y - Terrain.BLOCK_SIZE / 2.0 - RADIUS
		drop.vel.y = -drop.vel.y * 0.35 if drop.vel.y > 220.0 else 0.0
		drop.vel.x *= 0.6
	elif drop.vel.y < 0.0 and _solid(next - Vector2(0, RADIUS)):
		drop.vel.y = 0.0
		next.y = drop.pos.y
	drop.pos = next


func _solid(local_pos: Vector2) -> bool:
	return _terrain.has_block(_terrain.cell_at(to_global(local_pos)))


func _draw() -> void:
	for drop in _drops:
		var item: StringName = drop.item
		var color := Items.color(item)
		var resting: bool = drop.vel == Vector2.ZERO
		var at: Vector2 = drop.pos + Vector2(0, sin(_time * 4.0 + drop.pos.x * 0.05) * 3.0 if resting else 0.0)
		var outline := color.darkened(0.55)
		draw_circle(at, RADIUS + 5.0, Color(color.lightened(0.3), 0.18 + 0.08 * sin(_time * 6.0 + drop.pos.x)))
		if Items.DATA[item].material == &"crystal":
			# A cut gem, turning.
			var w := RADIUS * (0.55 + 0.45 * absf(cos(_time * 2.5 + drop.pos.x)))
			var gem := PackedVector2Array([at + Vector2(0, -RADIUS), at + Vector2(w, 0), at + Vector2(0, RADIUS), at + Vector2(-w, 0)])
			draw_colored_polygon(gem, outline)
			var inner := PackedVector2Array()
			for p in gem:
				inner.append(at + (p - at) * 0.72)
			draw_colored_polygon(inner, color)
			draw_circle(at + Vector2(-w * 0.25, -RADIUS * 0.35), 2.0, Color(1, 1, 1, 0.9))
		else:
			# A lumpy ore nugget.
			for lump: Vector3 in [Vector3(-4, 2, 7), Vector3(4, 1, 7), Vector3(0, -4, 6.5)]:
				draw_circle(at + Vector2(lump.x, lump.y), lump.z + 1.5, outline)
			for lump: Vector3 in [Vector3(-4, 2, 7), Vector3(4, 1, 7), Vector3(0, -4, 6.5)]:
				draw_circle(at + Vector2(lump.x, lump.y), lump.z, color)
			draw_circle(at + Vector2(-2, -5), 2.0, color.lightened(0.5))
