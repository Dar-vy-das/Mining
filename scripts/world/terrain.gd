class_name Terrain
extends TileMapLayer
## Endless grid of diggable blocks, endless downward and sideways (no walls).
## Generated in CHUNK_SIZE x CHUNK_SIZE chunks on demand around the player
## (ensure_area), and pruned band by band far above the player. Everything in
## a chunk - blocks, artifacts, shop caves - comes from the world seed and its
## coordinates alone, so content doesn't depend on generation order and
## features crossing chunk edges line up. Chunk types (special rooms etc.) can
## later hook into _generate_chunk. Row 0 is depth 0 m; rows grow downward.
## There is no surface: the world starts `ceiling_rows` of rock above row 0
## and the player spawns in a small cave just above row 0, at column 0.
## Depth layers come from BiomeData resources in res://data/biomes/.
## If no TileSet is assigned, a placeholder one is generated (atlas x = Block).

## A chunk (CHUNK_SIZE x CHUNK_SIZE cells at chunk * CHUNK_SIZE) was generated.
signal chunk_generated(chunk: Vector2i)
## A block was placed or removed after generation (digging, the worm, edits).
signal cell_changed(cell: Vector2i)
## Rows above `to_row` were removed.
signal rows_pruned(to_row: int)
## A shop cave was carved; `rect` is its open interior in cells.
signal shop_placed(rect: Rect2i)
## A block was destroyed in play: drilled / effects (remove_block, with their
## source and direction) or eaten by the worm (carve, source &"worm"). Not
## sent for generation or other edits.
signal block_broken(cell: Vector2i, block: int, source: StringName, direction: Vector2i)
## A shop cave was eaten by the worm and is gone (no stall, no shop).
signal shop_destroyed(rect: Rect2i)

## Chunk edge in blocks. 16 x 80 px = 1280 px: the 720 x 1558 portrait view
## (9 x ~20 blocks) spans at most 2 x 3 chunks, and a chunk (256 blocks) is
## cheap to generate in one frame.
const CHUNK_SIZE := 16

enum Block {
	GRASS, DIRT, CLAY, STONE, GRANITE, BEDROCK, FUEL,
	QUARTZ, AMETHYST, RUBY, DIAMOND,
	TOPAZ, EMERALD, SAPPHIRE, BLACK_OPAL,
	COAL, COPPER, IRON, SILVER, GOLD, PLATINUM,
	ARTIFACT,
	BASALT, OBSIDIAN,
	EYE,
}

const BLOCK_SIZE := 80
## Looks per block type (subtle: tint, speckles, a pebble / root / crack /
## vein detail, mirrored ore and gems), so the ground doesn't tile visibly.
const TILE_VARIANTS := 4
## The blocks that fill most of the ground get more looks.
const COMMON_TILE_VARIANTS := 8
const COMMON_TILES: Array[int] = [Block.DIRT, Block.CLAY, Block.STONE, Block.GRANITE, Block.BASALT]
## "No cell" marker (e.g. a chunk without an artifact).
const NO_CELL := Vector2i(1 << 30, 1 << 30)
const BIOME_DIR := "res://data/biomes/"
## Artifacts: the first one is this many rows right below the spawn; after
## that each chunk holds one at a random cell with ARTIFACT_CHANCE (about one
## every 10 m in a 48-column stretch), never in a fuel column or shop cave.
const ARTIFACT_FIRST_ROW := 4
const ARTIFACT_CHANCE := 0.5
## No random artifacts above this row (the first one sits alone up there).
const ARTIFACT_MIN_ROW := 8
## Fuel columns guarantee you can never run dry: every FUEL_COLUMN_SPACING
## columns (one is the spawn column) there is a column with no caves or
## bedrock and a fuel cache every FUEL_ROW_SPACING rows. Each cache refills
## enough to dig through the hardest rock down to the next one (+25%).
const FUEL_COLUMN_SPACING := 8
const FUEL_ROW_SPACING := 8
const FUEL_FIRST_ROW := 6
const FUEL_MARGIN := 1.25
## Most a trip between caches can be: an artifact can push a cache one row up.
const FUEL_MAX_GAP := FUEL_ROW_SPACING + 1
## All-Seeing Eyes: a chunk holds one with EYE_CHANCE (none above
## EYE_MIN_ROW): an eye stone in the floor of an open EYE pocket (3 x 2) inside
## the chunk, never in a fuel column or a shop cave.
const EYE_CHANCE := 0.15
const EYE_MIN_ROW := 12
## Miner camps: a chunk without an eye holds one with MINER_CHANCE (none
## above MINER_MIN_ROW): an open 3 x 2 pocket on a bedrock floor inside the
## chunk where an old miner sits (Miners), never in a fuel column or a shop cave.
const MINER_CHANCE := 0.12
const MINER_MIN_ROW := 20
## Shop caves: a small (SHOP_HALF_WIDTH * 2 + 1) x SHOP_HEIGHT pocket centred on a fuel column
## (so digging down a fuel column passes through them). None above
## SHOP_FIRST_ROW (minimum depth); below it, every band of SHOP_SPACING rows
## holds one shop in every stretch of SHOP_SEGMENT columns (3 fuel columns),
## in one of its fuel columns picked at random.
const SHOP_FIRST_ROW := 30
const SHOP_SPACING := 20
const SHOP_SEGMENT := 24
const SHOP_HALF_WIDTH := 1
const SHOP_HEIGHT := 2

## Per-block data, keyed by Block.
##   health: drill hits (of 1 damage) to break it; each hit costs fuel. <= 0: unbreakable.  material: soil / rock / crystal / ore (per-material stats).
##   item: valuable resource paid out when mined (see Items).  gem / ore: placeholder art colour.
##   host: what an ore / gem sits in (soil / rock), so per-material bonuses for
##   the surrounding ground (e.g. money_per_rock) also count for it.
const BLOCK_DATA := {
	Block.GRASS: {"color": Color(0.36, 0.62, 0.23), "health": 3, "material": &"soil"},
	Block.DIRT: {"color": Color(0.55, 0.36, 0.2), "health": 3, "material": &"soil"},
	Block.CLAY: {"color": Color(0.66, 0.42, 0.3), "health": 5, "material": &"soil"},
	Block.STONE: {"color": Color(0.45, 0.45, 0.48), "health": 9, "material": &"rock"},
	Block.GRANITE: {"color": Color(0.5, 0.33, 0.38), "health": 16, "material": &"rock"},
	Block.BEDROCK: {"color": Color(0.17, 0.16, 0.2), "health": 0, "material": &"rock"},
	Block.FUEL: {"color": Color(0.55, 0.36, 0.2), "health": 2, "material": &"soil"},  # refuel: fuel_amount()
	Block.QUARTZ: {"color": Color(0.55, 0.36, 0.2), "health": 4, "material": &"crystal", "host": &"soil",
			"item": &"quartz", "gem": Color(0.95, 0.9, 1.0)},
	Block.AMETHYST: {"color": Color(0.55, 0.36, 0.2), "health": 5, "material": &"crystal", "host": &"soil",
			"item": &"amethyst", "gem": Color(0.7, 0.4, 0.95)},
	Block.RUBY: {"color": Color(0.45, 0.45, 0.48), "health": 8, "material": &"crystal", "host": &"rock",
			"item": &"ruby", "gem": Color(0.95, 0.15, 0.3)},
	Block.DIAMOND: {"color": Color(0.45, 0.45, 0.48), "health": 12, "material": &"crystal", "host": &"rock",
			"item": &"diamond", "gem": Color(0.55, 0.95, 1.0)},
	Block.TOPAZ: {"color": Color(0.55, 0.36, 0.2), "health": 4, "material": &"crystal", "host": &"soil",
			"item": &"topaz", "gem": Color(1.0, 0.75, 0.2)},
	Block.EMERALD: {"color": Color(0.45, 0.45, 0.48), "health": 7, "material": &"crystal", "host": &"rock",
			"item": &"emerald", "gem": Color(0.2, 0.85, 0.4)},
	Block.SAPPHIRE: {"color": Color(0.45, 0.45, 0.48), "health": 10, "material": &"crystal", "host": &"rock",
			"item": &"sapphire", "gem": Color(0.2, 0.4, 1.0)},
	Block.BLACK_OPAL: {"color": Color(0.5, 0.33, 0.38), "health": 13, "material": &"crystal", "host": &"rock",
			"item": &"black_opal", "gem": Color(0.45, 0.25, 0.7)},
	Block.COAL: {"color": Color(0.45, 0.45, 0.48), "health": 6, "material": &"ore", "host": &"rock",
			"item": &"coal", "ore": Color(0.12, 0.12, 0.14)},
	Block.COPPER: {"color": Color(0.45, 0.45, 0.48), "health": 7, "material": &"ore", "host": &"rock",
			"item": &"copper", "ore": Color(0.85, 0.48, 0.25)},
	Block.IRON: {"color": Color(0.45, 0.45, 0.48), "health": 9, "material": &"ore", "host": &"rock",
			"item": &"iron", "ore": Color(0.52, 0.26, 0.2)},
	Block.SILVER: {"color": Color(0.45, 0.45, 0.48), "health": 11, "material": &"ore", "host": &"rock",
			"item": &"silver", "ore": Color(0.88, 0.9, 0.93)},
	Block.GOLD: {"color": Color(0.5, 0.33, 0.38), "health": 12, "material": &"ore", "host": &"rock",
			"item": &"gold", "ore": Color(1.0, 0.82, 0.2)},
	Block.PLATINUM: {"color": Color(0.5, 0.33, 0.38), "health": 16, "material": &"ore", "host": &"rock",
			"item": &"platinum", "ore": Color(0.78, 0.92, 0.97)},
	Block.ARTIFACT: {"color": Color(0.36, 0.33, 0.3), "health": 8, "material": &"rock",
			"artifact": true},
	# Tough deep rock: basalt from Deep Rock down, obsidian from the Magma Belt.
	Block.BASALT: {"color": Color(0.24, 0.24, 0.27), "health": 24, "material": &"rock"},
	Block.OBSIDIAN: {"color": Color(0.13, 0.08, 0.18), "health": 36, "material": &"rock"},
	# All-Seeing Eye: a carved stone eye set in the floor of a small pocket;
	# unbreakable. Standing on it zooms the view out (see Game).
	Block.EYE: {"color": Color(0.4, 0.37, 0.34), "health": 0, "material": &"rock"},
}

## Rows of solid rock above row 0 (the top of the world). Multiple of CHUNK_SIZE.
@export var ceiling_rows := 16
## Half-width of the spawn cave, in blocks.
const SPAWN_CAVE_HALF_WIDTH := 4

var biomes: Array[BiomeData] = []
## Open interiors of the shop caves generated so far (not pruned or eaten).
var shops: Array[Rect2i] = []

var _noise := FastNoiseLite.new()
var _seed := 0
var _chunks: Dictionary = {}  # Vector2i chunk -> true, for generated (not pruned) chunks
var _miner_cache: Dictionary = {}  # Vector2i chunk -> Rect2i miner camp (empty: none)
var _pruned_to := 0     # first row not pruned yet (a chunk boundary); nothing above it generates
var _bottom_row := 0    # first row below every generated chunk
var _min_chunk_x := 0   # range of generated chunk columns (for the background)
var _max_chunk_x := -1
var _shop_cache: Dictionary = {}  # Vector2i(band, segment) -> Rect2i
var _eaten_shops: Dictionary = {}  # Rect2i -> true, shop caves the worm destroyed
var _damage: Dictionary = {}  # Vector2i -> damage dealt so far (kept until the block breaks)
var _background := Node2D.new()
var _overlay := Node2D.new()


func _ready() -> void:
	if tile_set == null:
		tile_set = _build_placeholder_tileset()
	_load_biomes()
	_background.z_index = -1
	_background.draw.connect(_draw_background)
	add_child(_background)
	_overlay.z_index = 1
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


## Clears and starts a new world from a seed.
func setup(world_seed: int) -> void:
	clear()
	assert(ceiling_rows % CHUNK_SIZE == 0, "ceiling_rows must be a multiple of CHUNK_SIZE")
	_seed = world_seed
	_noise.seed = world_seed
	_noise.frequency = 0.07
	_chunks.clear()
	_miner_cache.clear()
	_pruned_to = -ceiling_rows
	_bottom_row = -ceiling_rows
	_min_chunk_x = 0
	_max_chunk_x = -1
	_damage.clear()
	shops.clear()
	_shop_cache.clear()
	_eaten_shops.clear()
	var spawn := spawn_cell()
	ensure_area(Rect2i(spawn.x - 2 * CHUNK_SIZE, -ceiling_rows, 4 * CHUNK_SIZE, ceiling_rows + 40))
	_carve_spawn_cave()


## Generates every chunk overlapping `rect` (cells) that isn't generated yet,
## at most `budget` of them (-1: all). Chunks above the pruned rows (or the
## top of the world) are never generated. Returns true when the whole rect
## is generated.
func ensure_area(rect: Rect2i, budget := -1) -> bool:
	var top := maxi(rect.position.y, _pruned_to)
	if rect.end.y <= top or rect.size.x <= 0:
		return true
	var from := chunk_of(Vector2i(rect.position.x, top))
	var to := chunk_of(rect.end - Vector2i.ONE)
	var made := 0
	for cy in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			var chunk := Vector2i(cx, cy)
			if _chunks.has(chunk):
				continue
			if made == budget:
				return false
			_generate_chunk(chunk)
			made += 1
	return true


## Generates the chunk holding `cell` if needed.
func ensure_cell(cell: Vector2i) -> void:
	ensure_area(Rect2i(cell, Vector2i.ONE))


func is_generated(cell: Vector2i) -> bool:
	return _chunks.has(chunk_of(cell))


func is_chunk_generated(chunk: Vector2i) -> bool:
	return _chunks.has(chunk)


static func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK_SIZE)), floori(cell.y / float(CHUNK_SIZE)))


func chunk_count() -> int:
	return _chunks.size()


func pruned_to() -> int:
	return _pruned_to


## Places or removes (block -1) a block. Generates its chunk first, so the
## edit isn't overwritten by generation later.
func set_block(cell: Vector2i, block: int) -> void:
	ensure_cell(cell)
	_clear_damage(cell)
	if block == -1:
		erase_cell(cell)
	else:
		set_cell(cell, 0, tile_of(cell, block))
	cell_changed.emit(cell)


## Atlas tile for `block` at `cell`: the block's column, and one of
## TILE_VARIANTS looks picked from the cell's position (stable, so the world
## looks the same every time it generates).
static func tile_of(cell: Vector2i, block: int) -> Vector2i:
	# Integer hash mix, so neighbours (also above / below) don't correlate.
	var h := (cell.x * 374761393 + cell.y * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h ^= h >> 16
	return Vector2i(block, h % variants_of(block))


## How many looks a block type has.
static func variants_of(block: int) -> int:
	return COMMON_TILE_VARIANTS if COMMON_TILES.has(block) else TILE_VARIANTS


## Material of the block at cell (&"soil", &"rock", &"crystal"), or &"" if empty.
func material_of(cell: Vector2i) -> StringName:
	var block := get_block(cell)
	return &"" if block == -1 else BLOCK_DATA[block].material


## Removes every band of chunks lying wholly above `row` (far behind the
## player). Pruned rows never generate again.
func prune_above(row: int) -> void:
	var pruned := false
	while _pruned_to + CHUNK_SIZE <= mini(row, _bottom_row):
		var band := floori(_pruned_to / float(CHUNK_SIZE))
		for chunk: Vector2i in _chunks.keys():
			if chunk.y != band:
				continue
			_chunks.erase(chunk)
			var origin := chunk * CHUNK_SIZE
			for y in range(origin.y, origin.y + CHUNK_SIZE):
				for x in range(origin.x, origin.x + CHUNK_SIZE):
					erase_cell(Vector2i(x, y))
					_damage.erase(Vector2i(x, y))
		_pruned_to += CHUNK_SIZE
		pruned = true
	if pruned:
		shops = shops.filter(func(r: Rect2i) -> bool: return r.end.y + 1 > _pruned_to)
		_background.queue_redraw()
		rows_pruned.emit(_pruned_to)


func biome_at(row: int) -> BiomeData:
	var result: BiomeData = biomes[0] if biomes else null
	for biome in biomes:
		if biome.start_depth <= row:
			result = biome
	return result


# --- Queries -----------------------------------------------------------------

func cell_at(global_pos: Vector2) -> Vector2i:
	return local_to_map(to_local(global_pos))


func cell_center(cell: Vector2i) -> Vector2:
	return to_global(map_to_local(cell))


## Block at cell, or -1 if empty.
func get_block(cell: Vector2i) -> int:
	if get_cell_source_id(cell) == -1:
		return -1
	return get_cell_atlas_coords(cell).x


func has_block(cell: Vector2i) -> bool:
	return get_cell_source_id(cell) != -1


func is_diggable(cell: Vector2i) -> bool:
	return health(cell) > 0


## Health of the block at cell: damage needed to break it (0 if not diggable).
func health(cell: Vector2i) -> int:
	var block := get_block(cell)
	return 0 if block == -1 else BLOCK_DATA[block].health


## Depth in metres (blocks below the surface) at a world position.
func depth_at(global_pos: Vector2) -> int:
	return maxi(0, cell_at(global_pos).y + 1)


## Index in `shops` of the shop cave containing cell, or -1.
func shop_at(cell: Vector2i) -> int:
	var rect := _shop_rect_for(cell)
	return shops.find(rect) if rect.has_point(cell) else -1


func is_shop_cell(cell: Vector2i) -> bool:
	return shop_at(cell) != -1


func spawn_cell() -> Vector2i:
	return Vector2i(0, -1)


func spawn_position() -> Vector2:
	return cell_center(spawn_cell())


## Top of the world (the cave ceiling) in world y.
func top_y() -> float:
	return cell_center(Vector2i(0, -ceiling_rows)).y - BLOCK_SIZE / 2.0


# --- Digging -----------------------------------------------------------------

## Damage dealt to the block at cell so far. It stays when the drill moves
## away, so coming back continues where it left off.
func damage_at(cell: Vector2i) -> float:
	return _damage.get(cell, 0.0)


## Adds damage to a block; breaks it (remove_block) once damage reaches its health.
## Returns true if the block broke.
func damage_block(cell: Vector2i, amount: float, source: StringName = &"drill", direction := Vector2i.ZERO) -> bool:
	var block_health := health(cell)
	if block_health <= 0:
		return false
	var total := damage_at(cell) + amount
	if total >= block_health - 0.001:
		return remove_block(cell, source, direction)
	_damage[cell] = total
	_overlay.queue_redraw()
	return false


func _clear_damage(cell: Vector2i) -> void:
	if _damage.erase(cell):
		_overlay.queue_redraw()


## Removes a block and publishes "block_dug".
## source: &"drill" (player's drill) or &"skill" (game effects and cheats).
func remove_block(cell: Vector2i, source: StringName = &"drill", direction := Vector2i.ZERO) -> bool:
	var block := get_block(cell)
	if block == -1:
		return false
	erase_cell(cell)
	_clear_damage(cell)
	cell_changed.emit(cell)
	block_broken.emit(cell, block, source, direction)
	Events.publish(&"block_dug", {"cell": cell, "block": block, "source": source, "direction": direction})
	return true


## Silently removes every block within `radius` cells (round shape) of
## `center` and destroys any shop cave it reaches. Used by the Worm; pays nothing.
func carve(center: Vector2i, radius: int) -> void:
	ensure_area(Rect2i(center - Vector2i.ONE * (radius + 1), Vector2i.ONE * (radius * 2 + 3)))
	var reach := (radius + 0.5) * (radius + 0.5)
	var hit_shops: Array[Rect2i] = []
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var cell := center + Vector2i(dx, dy)
			if dx * dx + dy * dy > reach:
				continue
			var block := get_block(cell)
			if block != -1:
				set_block(cell, -1)
				block_broken.emit(cell, block, &"worm", Vector2i.ZERO)
			var shop := shop_at(cell)
			if shop != -1 and not hit_shops.has(shops[shop]):
				hit_shops.append(shops[shop])
	for rect in hit_shops:
		shops.erase(rect)
		_eaten_shops[rect] = true
		shop_destroyed.emit(rect)


# --- Generation & drawing ----------------------------------------------------

## The cave the player starts in: a rounded pocket above row 0, floor diggable.
func _carve_spawn_cave() -> void:
	var spawn := spawn_cell()
	for dx in range(-SPAWN_CAVE_HALF_WIDTH, SPAWN_CAVE_HALF_WIDTH + 1):
		var height := 3 if absi(dx) <= 2 else 2 if absi(dx) <= 3 else 1
		for dy in height:
			set_block(spawn + Vector2i(dx, -dy), -1)
		var floor_cell := Vector2i(spawn.x + dx, 0)
		if not is_diggable(floor_cell):
			set_block(floor_cell, Block.DIRT)

func _load_biomes() -> void:
	biomes.clear()
	for file in ResourceLoader.list_directory(BIOME_DIR):
		if file.ends_with(".tres") or file.ends_with(".res"):
			biomes.append(load(BIOME_DIR + file))
	biomes.sort_custom(func(a: BiomeData, b: BiomeData) -> bool: return a.start_depth < b.start_depth)
	assert(not biomes.is_empty(), "No biomes found in " + BIOME_DIR)


## Fills one chunk. Its RNG is seeded from the world seed and chunk coords.
func _generate_chunk(chunk: Vector2i) -> void:
	_chunks[chunk] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, chunk.x, chunk.y])
	var origin := chunk * CHUNK_SIZE
	var artifact := _artifact_in(chunk)
	for y in range(origin.y, origin.y + CHUNK_SIZE):
		for x in range(origin.x, origin.x + CHUNK_SIZE):
			var cell := Vector2i(x, y)
			if cell == artifact:
				set_cell(cell, 0, tile_of(cell, Block.ARTIFACT))
			else:
				_generate_cell(cell, rng)
	var eye := eye_cell(chunk)
	if eye != NO_CELL:
		set_cell(eye, 0, tile_of(eye, Block.EYE))
		for dy in range(1, 3):
			for dx in range(-1, 2):
				if eye + Vector2i(dx, -dy) != artifact:
					erase_cell(eye + Vector2i(dx, -dy))
	var camp := miner_rect(chunk)
	if camp.has_area():
		for x in range(camp.position.x, camp.end.x):
			for y in range(camp.position.y, camp.end.y):
				erase_cell(Vector2i(x, y))
			set_cell(Vector2i(x, camp.end.y), 0, tile_of(Vector2i(x, camp.end.y), Block.BEDROCK))
	_bottom_row = maxi(_bottom_row, origin.y + CHUNK_SIZE)
	_min_chunk_x = mini(_min_chunk_x, chunk.x)
	_max_chunk_x = maxi(_max_chunk_x, chunk.x)
	_register_shops(chunk)
	_background.queue_redraw()
	chunk_generated.emit(chunk)


## The miner camp (open pocket) of a chunk, inside it, or an empty Rect2i.
func miner_rect(chunk: Vector2i) -> Rect2i:
	if not _miner_cache.has(chunk):
		_miner_cache[chunk] = _find_miner(chunk)
	return _miner_cache[chunk]


## The miner camp containing cell, or an empty Rect2i.
func miner_at(cell: Vector2i) -> Rect2i:
	var camp := miner_rect(chunk_of(cell))
	return camp if camp.has_point(cell) else Rect2i()


func _find_miner(chunk: Vector2i) -> Rect2i:
	var origin := chunk * CHUNK_SIZE
	if origin.y + CHUNK_SIZE <= MINER_MIN_ROW or eye_cell(chunk) != NO_CELL:
		return Rect2i()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, &"miner", chunk.x, chunk.y])
	if rng.randf() >= MINER_CHANCE:
		return Rect2i()
	var floor_cell := origin + Vector2i(rng.randi_range(1, CHUNK_SIZE - 2), rng.randi_range(2, CHUNK_SIZE - 1))
	if floor_cell.y < MINER_MIN_ROW:
		return Rect2i()
	var artifact := _artifact_in(chunk)
	for dx in range(-1, 2):
		if is_fuel_column(floor_cell.x + dx):
			return Rect2i()
		for dy in range(0, 3):
			var cell := floor_cell + Vector2i(dx, -dy)
			var shop := _shop_rect_for(cell)
			if cell == artifact or (shop.has_area() and shop.grow(1).has_point(cell)):
				return Rect2i()
	return Rect2i(floor_cell.x - 1, floor_cell.y - 2, 3, 2)


func _generate_cell(cell: Vector2i, rng: RandomNumberGenerator) -> void:
	var fuel_column := is_fuel_column(cell.x)
	var block := _natural_block(cell, rng, fuel_column)
	var shop := _shop_rect_for(cell)
	if shop.has_point(cell):
		block = -1
	elif shop.has_area() and cell.y == shop.end.y and cell.x >= shop.position.x and cell.x < shop.end.x:
		# Shop floor: always diggable. A fuel cache that would fall inside the
		# cave moves down into the floor under its centre.
		if fuel_column and (is_fuel_cache(cell + Vector2i.UP) or is_fuel_cache(cell + Vector2i.UP * 2)):
			block = Block.FUEL
		elif block == -1 or BLOCK_DATA[block].health <= 0:
			block = Block.STONE
	if block != -1:
		set_cell(cell, 0, tile_of(cell, block))


## The block generation puts at cell before artifacts and shop caves (-1: cave).
func _natural_block(cell: Vector2i, rng: RandomNumberGenerator, fuel_column: bool) -> int:
	var y := cell.y
	if y > 0 and fuel_column and is_fuel_cache(cell):
		return Block.FUEL
	var biome := biome_at(y)
	if y > 4 and not fuel_column and _noise.get_noise_2d(cell.x, y) > biome.cave_threshold:
		return -1
	var i := WeightedRandom.pick_index(biome.block_weights.values(), rng)
	var block := int(biome.block_weights.keys()[i]) if i != -1 else Block.DIRT
	block = _enforce_min_depth(block, y)
	if fuel_column and block == Block.BEDROCK:
		block = Block.STONE
	return block


## The All-Seeing Eye stone of a chunk (its 3 x 2 pocket is right above it,
## inside the chunk), or NO_CELL.
func eye_cell(chunk: Vector2i) -> Vector2i:
	var origin := chunk * CHUNK_SIZE
	if origin.y + CHUNK_SIZE <= EYE_MIN_ROW:
		return NO_CELL
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, &"eye", chunk.x, chunk.y])
	if rng.randf() >= EYE_CHANCE:
		return NO_CELL
	var cell := origin + Vector2i(rng.randi_range(1, CHUNK_SIZE - 2), rng.randi_range(2, CHUNK_SIZE - 1))
	if cell.y < EYE_MIN_ROW or cell == _artifact_in(chunk):
		return NO_CELL
	for dx in range(-1, 2):
		if is_fuel_column(cell.x + dx):
			return NO_CELL
		for dy in range(0, 3):
			var shop := _shop_rect_for(cell + Vector2i(dx, -dy))
			if shop.has_area() and shop.grow(1).has_point(cell + Vector2i(dx, -dy)):
				return NO_CELL
	return cell


## The artifact block generated in a chunk, or NO_CELL (it may have been dug since).
func artifact_cell(chunk: Vector2i) -> Vector2i:
	return _artifact_in(chunk)


## The artifact cell of a chunk, or NO_CELL. The first artifact is right below
## the spawn; elsewhere a chunk has one with ARTIFACT_CHANCE, never in a fuel
## column or a shop cave (or its floor).
func _artifact_in(chunk: Vector2i) -> Vector2i:
	var first := Vector2i(spawn_cell().x, ARTIFACT_FIRST_ROW)
	if chunk_of(first) == chunk:
		return first
	var origin := chunk * CHUNK_SIZE
	if origin.y + CHUNK_SIZE <= ARTIFACT_MIN_ROW:
		return NO_CELL
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, &"artifact", chunk.x, chunk.y])
	if rng.randf() >= ARTIFACT_CHANCE:
		return NO_CELL
	var cell := origin + Vector2i(rng.randi_range(0, CHUNK_SIZE - 1), rng.randi_range(0, CHUNK_SIZE - 1))
	if cell.y < ARTIFACT_MIN_ROW:
		return NO_CELL
	if is_fuel_column(cell.x):
		cell.x += 1 if cell.x < origin.x + CHUNK_SIZE - 1 else -1
	var shop := _shop_rect_for(cell)
	if shop.has_area() and shop.grow_individual(0, 0, 0, 1).has_point(cell):
		return NO_CELL
	return cell


## The shop cave (interior rect) of the row band and column segment holding
## cell; cell may be outside it. Empty above SHOP_FIRST_ROW.
func _shop_rect_for(cell: Vector2i) -> Rect2i:
	if cell.y < SHOP_FIRST_ROW:
		return Rect2i()
	var band := floori((cell.y - SHOP_FIRST_ROW) / float(SHOP_SPACING))
	var segment := floori((cell.x - _segment_origin()) / float(SHOP_SEGMENT))
	var key := Vector2i(band, segment)
	if not _shop_cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, &"shop", band, segment])
		var fuel_columns := SHOP_SEGMENT / FUEL_COLUMN_SPACING
		var x := _segment_origin() + segment * SHOP_SEGMENT + FUEL_COLUMN_SPACING / 2 \
				+ rng.randi_range(0, fuel_columns - 1) * FUEL_COLUMN_SPACING
		var top := SHOP_FIRST_ROW + band * SHOP_SPACING
		_shop_cache[key] = Rect2i(x - SHOP_HALF_WIDTH, top, SHOP_HALF_WIDTH * 2 + 1, SHOP_HEIGHT)
	return _shop_cache[key]


## The open interior of the shop cave nearest to `cell` (generated yet or
## not, not eaten or pruned), or an empty Rect2i if none is near.
func nearest_shop(cell: Vector2i) -> Rect2i:
	var band := floori((cell.y - SHOP_FIRST_ROW) / float(SHOP_SPACING))
	var segment := floori((cell.x - _segment_origin()) / float(SHOP_SEGMENT))
	var best := Rect2i()
	var best_distance := INF
	for b in range(maxi(band - 2, 0), maxi(band + 3, 1)):
		for s in range(segment - 2, segment + 3):
			var probe := Vector2i(_segment_origin() + s * SHOP_SEGMENT, SHOP_FIRST_ROW + b * SHOP_SPACING)
			var rect := _shop_rect_for(probe)
			if not rect.has_area() or _eaten_shops.has(rect) or rect.position.y < _pruned_to:
				continue
			var distance := Vector2(rect.get_center() - cell).length()
			if distance < best_distance:
				best_distance = distance
				best = rect
	return best


## Left edge of shop segment 0: fuel columns sit FUEL_COLUMN_SPACING / 2 in
## from each segment's edges, so a shop never straddles two segments.
func _segment_origin() -> int:
	return spawn_cell().x - FUEL_COLUMN_SPACING / 2


## Lists the shop caves whose top centre cell lies in a newly generated chunk.
func _register_shops(chunk: Vector2i) -> void:
	var origin := chunk * CHUNK_SIZE
	for y in range(origin.y, origin.y + CHUNK_SIZE):
		if y < SHOP_FIRST_ROW or posmod(y - SHOP_FIRST_ROW, SHOP_SPACING) != 0:
			continue
		for x in range(origin.x, origin.x + CHUNK_SIZE):
			var rect := _shop_rect_for(Vector2i(x, y))
			if rect.position + Vector2i(SHOP_HALF_WIDTH, 0) == Vector2i(x, y) \
					and not _eaten_shops.has(rect) and not shops.has(rect):
				shops.append(rect)
				shop_placed.emit(rect)


## Columns that guarantee fuel (see FUEL_COLUMN_SPACING). The spawn column is one.
func is_fuel_column(x: int) -> bool:
	return posmod(x - spawn_cell().x, FUEL_COLUMN_SPACING) == 0


## Whether a fuel column has its cache at this cell. Each column is offset
## so caches don't line up into rows.
func is_fuel_cache(cell: Vector2i) -> bool:
	if cell.y < FUEL_FIRST_ROW or not is_fuel_column(cell.x):
		return false
	var phase := posmod(floori(cell.x / float(FUEL_COLUMN_SPACING)) * 3, FUEL_ROW_SPACING)
	return posmod(cell.y - FUEL_FIRST_ROW - phase, FUEL_ROW_SPACING) == 0


## Fuel given by the cache at `row`: enough to dig FUEL_MAX_GAP blocks of the
## hardest rock that can appear before the next cache, plus FUEL_MARGIN.
func fuel_amount(row: int) -> float:
	var hardest := _hardest_block(row, row + FUEL_MAX_GAP)
	return maxf(30.0, ceilf(FUEL_MAX_GAP * hardest * FUEL_MARGIN / 5.0) * 5.0)


## Highest health of any diggable block that can generate between two rows.
func _hardest_block(from_row: int, to_row: int) -> int:
	var hardest: int = BLOCK_DATA[Block.ARTIFACT].health
	for i in biomes.size():
		var top := biomes[i].start_depth
		var bottom := biomes[i + 1].start_depth if i + 1 < biomes.size() else 1 << 30
		if bottom <= from_row or top > to_row:
			continue
		for block: int in biomes[i].block_weights:
			if biomes[i].block_weights[block] > 0.0:
				hardest = maxi(hardest, BLOCK_DATA[block].health)
	return hardest


## Valuable crystals and ores only exist deep down: anything picked above
## its min_depth becomes the rock it would be embedded in.
func _enforce_min_depth(block: int, y: int) -> int:
	var item: StringName = BLOCK_DATA[block].get("item", &"")
	if item and Items.min_depth(item) > y:
		return Block.STONE if y > 40 else Block.DIRT
	return block


## Biome background colours behind the generated chunks (shown in tunnels).
func _draw_background() -> void:
	var left := _min_chunk_x * CHUNK_SIZE * BLOCK_SIZE
	var span := (_max_chunk_x - _min_chunk_x + 1) * CHUNK_SIZE * BLOCK_SIZE
	for i in biomes.size():
		var top := maxi(biomes[i].start_depth, _pruned_to) if i > 0 else _pruned_to
		var bottom := biomes[i + 1].start_depth if i + 1 < biomes.size() else _bottom_row
		bottom = mini(bottom, _bottom_row)
		if bottom > top and span > 0:
			_background.draw_rect(Rect2(left, top * BLOCK_SIZE, span, (bottom - top) * BLOCK_SIZE),
					biomes[i].background_color)


## Cracks on every damaged block, growing with damage / health.
func _draw_overlay() -> void:
	var half := BLOCK_SIZE / 2.0
	var crack := Color(0, 0, 0, 0.8)
	for cell: Vector2i in _damage:
		var block_health := health(cell)
		if block_health <= 0:
			continue
		var ratio := clampf(_damage[cell] / block_health, 0.0, 1.0)
		var center := map_to_local(cell)
		_overlay.draw_rect(Rect2(center - Vector2(half, half), Vector2.ONE * BLOCK_SIZE),
				Color(0, 0, 0, 0.5 * ratio))
		for dir: Vector2 in [Vector2(1, -0.6), Vector2(-0.8, -0.9), Vector2(-1, 0.5), Vector2(0.4, 1)]:
			_overlay.draw_line(center, center + dir * half * ratio, crack, 3.0)


func _build_placeholder_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(BLOCK_SIZE, BLOCK_SIZE)
	ts.add_physics_layer()

	var image := Image.create(BLOCK_SIZE * BLOCK_DATA.size(), BLOCK_SIZE * COMMON_TILE_VARIANTS, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for variant in COMMON_TILE_VARIANTS:
		for block: int in BLOCK_DATA:
			if variant < variants_of(block):
				_draw_tile(image, block, variant, rng)

	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(BLOCK_SIZE, BLOCK_SIZE)
	ts.add_source(source, 0)

	var h := BLOCK_SIZE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for variant in COMMON_TILE_VARIANTS:
		for block: int in BLOCK_DATA:
			if variant >= variants_of(block):
				continue
			var coords := Vector2i(block, variant)
			source.create_tile(coords)
			var data := source.get_tile_data(coords, 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, square)
	return ts


## Draws one look of a block into the atlas at (block, variant). Variant 0 is
## the plain look; the others shift the tint a touch, mirror the ore / gems
## and add one small detail: pebbles or a root in soil, a crack or a vein in
## rock.
func _draw_tile(image: Image, block: int, variant: int, rng: RandomNumberGenerator) -> void:
	var data: Dictionary = BLOCK_DATA[block]
	var ox := block * BLOCK_SIZE
	var oy := variant * BLOCK_SIZE
	var flip := variant % 2 == 1
	var fill := func(x: int, y: int, w: int, hgt: int, color: Color) -> void:
		var rx := BLOCK_SIZE - x - w if flip else x
		image.fill_rect(Rect2i(ox + rx, oy + y, w, hgt), color)
	var diamond := func(x: int, y: int, radius: int, color: Color) -> void:
		_fill_diamond(image, Vector2i(ox + (BLOCK_SIZE - x if flip else x), oy + y), radius, color)
	var base: Color = data.color
	if block == Block.GRASS:
		base = BLOCK_DATA[Block.DIRT].color
	base = [base, base.lightened(0.04), base.darkened(0.05), base.lightened(0.02),
			base.lightened(0.06), base.darkened(0.03), base.lightened(0.01), base.darkened(0.07)][variant]
	fill.call(0, 0, BLOCK_SIZE, BLOCK_SIZE, base.darkened(0.35))
	fill.call(3, 3, BLOCK_SIZE - 6, BLOCK_SIZE - 6, base)
	for i in 14:
		var p := Vector2i(rng.randi_range(8, BLOCK_SIZE - 14), rng.randi_range(8, BLOCK_SIZE - 14))
		fill.call(p.x, p.y, 6, 6, base.darkened(0.15) if i % 2 == 0 else base.lightened(0.12))
	var plain := not (data.has("artifact") or block in [Block.FUEL, Block.BEDROCK, Block.EYE])
	if plain and variant > 0:
		var rock: bool = data.material != &"soil"
		match variant:
			1 when not rock:  # pebbles
				for q: Vector2i in [Vector2i(14, 58), Vector2i(22, 62), Vector2i(17, 66)]:
					fill.call(q.x, q.y, 7, 5, Color(0.5, 0.48, 0.45))
					fill.call(q.x + 1, q.y, 3, 2, Color(0.65, 0.63, 0.6))
			2 when not rock:  # a thin root
				for k in 6:
					fill.call(48 + k * 4, 12 + k * 3 + (k % 2) * 2, 5, 3, base.darkened(0.4))
			1:  # a hairline crack
				for k in 7:
					fill.call(52 - k * 4, 14 + k * 4 + (k % 3), 3, 4, base.darkened(0.45))
			2:  # a pale mineral vein
				for k in 9:
					fill.call(10 + k * 6, 60 - k * 2 - (k % 2) * 2, 6, 3, base.lightened(0.22))
			# Extra looks of the common blocks (COMMON_TILES).
			4 when not rock:  # a small bone
				fill.call(46, 54, 16, 4, Color(0.86, 0.82, 0.7))
				for e: Vector2i in [Vector2i(44, 52), Vector2i(44, 56), Vector2i(60, 52), Vector2i(60, 56)]:
					fill.call(e.x, e.y, 4, 4, Color(0.86, 0.82, 0.7))
			5 when not rock:  # a darker clump
				fill.call(14, 16, 18, 12, base.darkened(0.12))
				fill.call(18, 12, 10, 20, base.darkened(0.12))
				fill.call(20, 16, 4, 4, base.lightened(0.1))
			6 when not rock:  # a worm hole
				fill.call(50, 46, 12, 12, base.darkened(0.3))
				fill.call(53, 49, 6, 6, base.darkened(0.55))
			7 when not rock:  # pebbles and a root
				fill.call(56, 14, 7, 5, Color(0.5, 0.48, 0.45))
				for k in 5:
					fill.call(10 + k * 4, 48 + k * 3, 5, 3, base.darkened(0.4))
			4:  # two cracks from a corner
				for k in 5:
					fill.call(8 + k * 4, 8 + k * 3, 3, 3, base.darkened(0.45))
					fill.call(8 + k * 2, 10 + k * 5, 3, 3, base.darkened(0.45))
			5:  # a pale chipped patch
				fill.call(44, 44, 20, 14, base.lightened(0.12))
				fill.call(48, 40, 10, 6, base.lightened(0.12))
				fill.call(50, 48, 4, 4, base.darkened(0.2))
			6:  # a dark stain
				fill.call(16, 40, 22, 18, base.darkened(0.1))
				fill.call(20, 36, 12, 26, base.darkened(0.1))
			7:  # a vein crossed by a crack
				for k in 8:
					fill.call(12 + k * 7, 26 + (k % 2) * 2, 7, 3, base.lightened(0.2))
				for k in 5:
					fill.call(40 + k * 2, 14 + k * 5, 3, 4, base.darkened(0.45))
	if data.has("gem"):
		var gem: Color = data.gem
		var spots: Array = [[28, 30, 14, 9], [52, 50, 11, 7], [30, 60, 7, 0]] if variant < 2 else [[50, 26, 12, 8], [24, 46, 13, 8], [54, 62, 6, 0]]
		for spot: Array in spots:
			if spot[3] > 0:
				diamond.call(spot[0], spot[1], spot[2], gem.darkened(0.3))
				diamond.call(spot[0], spot[1], spot[3], gem)
			else:
				diamond.call(spot[0], spot[1], spot[2], gem)
		fill.call(spots[0][0] - 4, spots[0][1] - 5, 3, 3, Color.WHITE)
	if data.has("ore"):
		var ore: Color = data.ore
		var nuggets: Array[Rect2i] = [Rect2i(14, 14, 16, 12), Rect2i(46, 18, 14, 14), Rect2i(22, 44, 18, 14),
				Rect2i(52, 50, 12, 12), Rect2i(34, 30, 10, 8)]
		if variant >= 2:
			nuggets = [Rect2i(40, 12, 14, 12), Rect2i(12, 30, 16, 14), Rect2i(44, 40, 18, 14),
					Rect2i(20, 56, 12, 10), Rect2i(54, 24, 10, 8)]
		for n in nuggets:
			fill.call(n.position.x - 2, n.position.y - 2, n.size.x + 4, n.size.y + 4, ore.darkened(0.45))
			fill.call(n.position.x, n.position.y, n.size.x, n.size.y, ore)
			fill.call(n.position.x + (n.size.x - 6 if flip else 2), n.position.y + 2, 4, 3, ore.lightened(0.4))
	match block:
		Block.GRASS:
			var green: Color = BLOCK_DATA[Block.GRASS].color
			fill.call(0, 0, BLOCK_SIZE, 22, green)
			fill.call(0, 22, BLOCK_SIZE, 4, green.darkened(0.3))
			# Tufts hanging down, different per variant.
			for k in 3:
				var tx := 10 + ((k * 23 + variant * 17) % 56)
				fill.call(tx, 22, 4, 4 + (k + variant) % 3 * 2, green.darkened(0.1))
		Block.FUEL:
			# Red jerry can.
			fill.call(22, 18, 36, 46, Color(0.55, 0.05, 0.05))
			fill.call(25, 21, 30, 40, Color(0.9, 0.15, 0.1))
			fill.call(44, 10, 10, 10, Color(0.25, 0.25, 0.25))
			fill.call(30, 34, 20, 4, Color(1, 0.85, 0.3))
			fill.call(38, 26, 4, 20, Color(1, 0.85, 0.3))
		Block.ARTIFACT:
			# Golden relic: ringed amulet with a red jewel, glowing rim.
			var glow := Color(1.0, 0.85, 0.35)
			fill.call(3, 3, BLOCK_SIZE - 6, 4, glow)
			fill.call(3, BLOCK_SIZE - 7, BLOCK_SIZE - 6, 4, glow)
			fill.call(3, 3, 4, BLOCK_SIZE - 6, glow)
			fill.call(BLOCK_SIZE - 7, 3, 4, BLOCK_SIZE - 6, glow)
			diamond.call(40, 42, 24, Color(0.55, 0.38, 0.08))
			diamond.call(40, 42, 20, Color(1.0, 0.78, 0.2))
			diamond.call(40, 42, 10, Color(0.55, 0.38, 0.08))
			diamond.call(40, 42, 7, Color(0.9, 0.1, 0.15))
			fill.call(37, 38, 3, 3, Color.WHITE)
			fill.call(36, 12, 8, 8, Color(1.0, 0.78, 0.2))
		Block.BASALT:
			# Hexagonal column joints.
			for k in 3:
				fill.call(6 + k * 26, 4, 3, BLOCK_SIZE - 8, base.darkened(0.4))
			fill.call(4, 30 + variant * 6, BLOCK_SIZE - 8, 3, base.darkened(0.4))
		Block.OBSIDIAN:
			# Glassy shards with a purple shine.
			var a := 26 + variant * 6
			diamond.call(a, 28, 12, base.lightened(0.25))
			diamond.call(80 - a, 52, 10, base.lightened(0.2))
			fill.call(a - 4, 22, 4, 4, Color(0.75, 0.6, 1.0))
			fill.call(77 - a, 47, 3, 3, Color(0.75, 0.6, 1.0))
		Block.EYE:
			# A carved eye: rays, an almond of pale stone, a glowing iris.
			for k in 8:
				var a := TAU * k / 8.0
				var from := Vector2(40, 40) + Vector2.from_angle(a) * 26.0
				for t in 3:
					var p := from + Vector2.from_angle(a) * t * 3.0
					fill.call(int(p.x) - 1, int(p.y) - 1, 3, 3, base.lightened(0.25))
			for dy in range(-13, 14):
				var half := int(26.0 * (1.0 - pow(dy / 13.0, 2.0)))
				fill.call(40 - half - 2, 40 + dy, half * 2 + 4, 1, base.darkened(0.45))
			for dy in range(-11, 12):
				var half := int(23.0 * (1.0 - pow(dy / 11.0, 2.0)))
				fill.call(40 - half, 40 + dy, half * 2, 1, Color(0.9, 0.85, 0.72))
			diamond.call(40, 40, 10, Color(0.95, 0.6, 0.1))
			diamond.call(40, 40, 7, Color(1.0, 0.85, 0.3))
			diamond.call(40, 40, 4, Color(0.05, 0.03, 0.02))
			fill.call(36, 35, 3, 3, Color.WHITE)
		Block.BEDROCK:
			for i in 6:
				var q := Vector2i(rng.randi_range(6, BLOCK_SIZE - 26), rng.randi_range(6, BLOCK_SIZE - 26))
				fill.call(q.x, q.y, 20, 4, base.lightened(0.15))


static func _fill_diamond(image: Image, center: Vector2i, radius: int, color: Color) -> void:
	for dy in range(-radius, radius + 1):
		var half := radius - absi(dy)
		image.fill_rect(Rect2i(center.x - half, center.y + dy, half * 2 + 1, 1), color)
