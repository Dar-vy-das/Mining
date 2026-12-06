class_name BreakFx
extends Node2D
## Effect for every destroyed tile (Terrain.block_broken): chunks of the
## block's colours (and its ore / gem colour) burst out and fall with gravity,
## and a puff of dust swells and fades. Drilled blocks throw their debris away
## from the drill; blocks the worm eats just crumble.
## All particles live in one array and are drawn by this node in a single
## _draw, so the worm eating dozens of blocks at once stays cheap.

const GRAVITY := 1900.0
## Particles beyond this are dropped (oldest first).
const MAX_PARTICLES := 700
const CHUNKS := 9
## Fewer chunks per block when the worm eats it (it eats many at once).
const WORM_CHUNKS := 4
const DUST_PUFFS := 3
const CHUNK_LIFE := Vector2(0.35, 0.7)
const DUST_LIFE := Vector2(0.3, 0.5)

var _terrain: Terrain
## Each: {pos, vel, life, max_life, size, color, dust}
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	_rng.randomize()
	if not terrain.block_broken.is_connected(_on_block_broken):
		terrain.block_broken.connect(_on_block_broken)


func particle_count() -> int:
	return _particles.size()


func _on_block_broken(cell: Vector2i, block: int, source: StringName, direction: Vector2i) -> void:
	var data: Dictionary = Terrain.BLOCK_DATA[block]
	var base: Color = data.color
	var colors: Array[Color] = [base, base.darkened(0.3), base.lightened(0.15)]
	if data.has("gem"):
		colors.append(data.gem)
		colors.append(data.gem.lightened(0.3))
	elif data.has("ore"):
		colors.append(data.ore)
		colors.append(data.ore)
	elif data.has("artifact"):
		colors.append(Color(1, 0.8, 0.3))
	var center := to_local(_terrain.cell_center(cell))
	var half := Terrain.BLOCK_SIZE / 2.0
	var by_worm := source == &"worm"
	var push := Vector2(direction) * 260.0
	for i in (WORM_CHUNKS if by_worm else CHUNKS):
		var offset := Vector2(_rng.randf_range(-half, half), _rng.randf_range(-half, half)) * 0.7
		var vel := offset.normalized() * _rng.randf_range(120.0, 380.0) + Vector2(0, -_rng.randf_range(150.0, 420.0))
		_add({
			"pos": center + offset, "vel": vel + push,
			"life": _rng.randf_range(CHUNK_LIFE.x, CHUNK_LIFE.y),
			"size": _rng.randf_range(7.0, 15.0),
			"color": colors[_rng.randi() % colors.size()], "dust": false,
		})
	for i in (1 if by_worm else DUST_PUFFS):
		_add({
			"pos": center + Vector2(_rng.randf_range(-half, half), _rng.randf_range(-half, half)) * 0.4,
			"vel": Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-70.0, -20.0)),
			"life": _rng.randf_range(DUST_LIFE.x, DUST_LIFE.y),
			"size": _rng.randf_range(22.0, 34.0),
			"color": base.lightened(0.25), "dust": true,
		})


func _add(p: Dictionary) -> void:
	p.max_life = p.life
	_particles.append(p)
	if _particles.size() > MAX_PARTICLES:
		_particles = _particles.slice(_particles.size() - MAX_PARTICLES)


func _process(delta: float) -> void:
	if _particles.is_empty():
		return
	var alive: Array[Dictionary] = []
	for p in _particles:
		p.life -= delta
		if p.life <= 0.0:
			continue
		if p.dust:
			p.vel *= 1.0 - 3.0 * delta
		else:
			p.vel.y += GRAVITY * delta
		p.pos += p.vel * delta
		alive.append(p)
	_particles = alive
	queue_redraw()


func _draw() -> void:
	for p in _particles:
		var t: float = p.life / p.max_life  # 1 → 0
		if p.dust:
			var radius: float = p.size * (1.6 - 0.6 * t)
			draw_circle(p.pos, radius, Color(p.color, 0.35 * t))
		else:
			var s: float = p.size * (0.4 + 0.6 * t)
			draw_rect(Rect2(p.pos - Vector2(s, s) / 2.0, Vector2(s, s)), Color(p.color, minf(1.0, t * 2.0)))
