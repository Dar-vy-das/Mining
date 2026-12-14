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
## A seller ran off: his floor was dug out from under him (close_shop).
signal shop_closed(rect: Rect2i)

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
## Looks per block type (tint, speckles, a pebble / root / crack / vein /
## junk / fossil detail; ores and gems in their own layouts: scattered,
## a vein, one big chunk, a seam, spires, a geode...), so the ground doesn't
## tile visibly.
const TILE_VARIANTS := 8
## The blocks that fill most of the ground get more looks.
const COMMON_TILE_VARIANTS := 12
const COMMON_TILES: Array[int] = [Block.DIRT, Block.CLAY, Block.STONE, Block.GRANITE, Block.BASALT]
## "No cell" marker (e.g. a chunk without an artifact).
const NO_CELL := Vector2i(1 << 30, 1 << 30)
const BIOME_DIR := "res://data/biomes/"
## Artifacts: the first one is this many rows right below the spawn; after
## that each chunk holds one at a random cell with ARTIFACT_CHANCE (about one
## every 10 m in a 48-column stretch), never in a clear column or shop cave.
const ARTIFACT_FIRST_ROW := 4
const ARTIFACT_CHANCE := 0.5
## No random artifacts above this row (the first one sits alone up there).
const ARTIFACT_MIN_ROW := 8
## Clear columns: every CLEAR_COLUMN_SPACING columns (one is the spawn
## column) a column has no caves or bedrock, so you can always dig straight
## down there. Sellers stand on them. (Fuel only comes from gas stations:
## there are no fuel caches in the ground.)
const CLEAR_COLUMN_SPACING := 8
## Sellers, miners and eye totems each stand in one tile (their anchor) of a
## small random cave (_cave_shape): 1..CAVE_MAX_SIDE columns to each side of
## the anchor (4-7 wide), 3 tall over the anchor, lower towards the ends, on a
## flat solid floor (row anchor.y + 1).
const CAVE_MAX_SIDE := 3
## Places tried for an eye or miner cave in a chunk before giving up.
const FEATURE_TRIES := 8
## All-Seeing Eyes: a chunk holds one with EYE_CHANCE (none above
## EYE_MIN_ROW): a totem in a small cave inside the chunk, standing on an
## unbreakable EYE base stone (eye_cell), never in a clear column or near a shop.
const EYE_CHANCE := 0.1
## Two eyes, or two NPCs of the same kind, never stand closer than this many
## cells (the one in the losing chunk isn't placed, see _features_of).
const FEATURE_MIN_GAP := 16.0
## Kinds spaced as one (a lucky wheel, a gambler and a dice shaman never stand close
## together either); any other kind is its own group.
const FEATURE_GROUPS := {&"wheel": &"games", &"gambler": &"games", &"shaman": &"games"}


## The spacing group of a feature kind (FEATURE_GROUPS, else the kind).
static func feature_group(kind: StringName) -> StringName:
	return FEATURE_GROUPS.get(kind, kind)
const EYE_MIN_ROW := 12
## Miner camps: a chunk without an eye holds one with MINER_CHANCE (none
## above MINER_MIN_ROW): a small cave inside the chunk where an old miner
## sits in one tile (miner_cell; drawn by Miners), never in a clear column or near a shop.
const MINER_CHANCE := 0.12
const MINER_MIN_ROW := 20
## Other NPC camps work the same way, rolled after the miner (one NPC per
## chunk at most): the lucky wheel (a free spin for ores) and the gambler (one
## shell game for cash; deeper, once you have money from shops).
const WHEEL_CHANCE := 0.14
const WHEEL_MIN_ROW := 15
const GAMBLER_CHANCE := 0.12
const GAMBLER_MIN_ROW := 25
## Gas stations (the only fuel): common, but none above the first shop.
const STATION_CHANCE := 0.2
const STATION_MIN_ROW := 33  # SHOP_FIRST_ROW + SHOP_ROW + 1
## Repair shops (a mechanic patches the hull for cash), once you can get hurt.
const REPAIR_CHANCE := 0.08
const REPAIR_MIN_ROW := 15
## Blacksmiths (smelt ores into bars), once ores turn up; they stay.
const SMITH_CHANCE := 0.08
const SMITH_MIN_ROW := 15
## Dice Shamans (one roll of two dice: a good or bad omen), one-offs.
const SHAMAN_CHANCE := 0.08
const SHAMAN_MIN_ROW := 20
## Every NPC kind with a camp: npc_cell / npc_cave / npc_at take one.
const NPC_KINDS: Array[StringName] = [&"miner", &"wheel", &"gambler", &"station", &"repair", &"smith", &"shaman"]
const NPC_RULES := {
	&"miner": [MINER_CHANCE, MINER_MIN_ROW],
	&"wheel": [WHEEL_CHANCE, WHEEL_MIN_ROW],
	&"gambler": [GAMBLER_CHANCE, GAMBLER_MIN_ROW],
	&"station": [STATION_CHANCE, STATION_MIN_ROW],
	&"repair": [REPAIR_CHANCE, REPAIR_MIN_ROW],
	&"smith": [SMITH_CHANCE, SMITH_MIN_ROW],
	&"shaman": [SHAMAN_CHANCE, SHAMAN_MIN_ROW],
}
## Shops: a crazy seller in one tile (the shop "rect", 1 x 1) of a small cave
## on a clear column (so digging down a clear column passes through them),
## SHOP_ROW rows into its band. None above SHOP_FIRST_ROW; below it, every band
## of SHOP_SPACING rows holds one shop in every stretch of SHOP_SEGMENT columns
## (3 clear columns), on one of its clear columns picked at random. Shops stay
## after a visit (only the worm, or digging out the floor, ends one).
## Two neighbouring segments never both use the clear columns next to their
## shared edge (a coin per edge says which side gives its up), so shops in a
## band are at least 2 clear columns (16) apart.
const SHOP_FIRST_ROW := 30
const SHOP_SPACING := 20
const SHOP_SEGMENT := 24
const SHOP_ROW := 2

## Per-block data, keyed by Block.
##   health: drill hits (of 1 damage) to break it; each hit costs fuel. <= 0: unbreakable.  material: soil / rock / crystal / ore (per-material stats).
##   item: valuable resource paid out when mined (see Items).  gem / ore: placeholder art colour.
##   host: what an ore / gem sits in (soil / rock), so per-material bonuses for
##   the surrounding ground (e.g. money_per_rock) also count for it.
const BLOCK_DATA := {
	Block.GRASS: {"color": Color(0.55, 0.42, 0.2), "health": 3, "material": &"soil"},
	Block.DIRT: {"color": Color(0.55, 0.36, 0.2), "health": 3, "material": &"soil"},
	Block.CLAY: {"color": Color(0.66, 0.42, 0.3), "health": 5, "material": &"soil"},
	Block.STONE: {"color": Color(0.45, 0.45, 0.48), "health": 9, "material": &"rock"},
	Block.GRANITE: {"color": Color(0.5, 0.33, 0.38), "health": 16, "material": &"rock"},
	Block.BEDROCK: {"color": Color(0.17, 0.16, 0.2), "health": 0, "material": &"rock"},
	Block.FUEL: {"color": Color(0.55, 0.36, 0.2), "health": 2, "material": &"soil"},  # unused: there are no fuel caches any more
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
	# All-Seeing Eye: the carved plinth the eye totem (Totems) stands on, in
	# a small cave; unbreakable. Standing on it zooms the view out (see Game).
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
var _features: Dictionary = {}  # Vector2i chunk -> {eye, eye_cave, <npc kind>, <npc kind>_cave} (_features_of)
var _raw_feature_cache: Dictionary = {}  # the same before spacing (_raw_features)
var _shop_caves: Dictionary = {}  # shop Rect2i -> Array[Vector2i] cave cells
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
	_features.clear()
	_raw_feature_cache.clear()
	_shop_caves.clear()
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


## Bedrock's health while the car has the Bedrock Breaker part (set by the
## Player); 0: bedrock can't be dug.
const BEDROCK_DRILL_HEALTH := 30
var bedrock_health := 0


func is_diggable(cell: Vector2i) -> bool:
	return health(cell) > 0


## Health of the block at cell: damage needed to break it (0 if not diggable).
func health(cell: Vector2i) -> int:
	var block := get_block(cell)
	if block == Block.BEDROCK:
		return 0 if is_npc_floor(cell) else bedrock_health
	return 0 if block == -1 else BLOCK_DATA[block].health


## Depth in metres (blocks below the surface) at a world position.
func depth_at(global_pos: Vector2) -> int:
	return maxi(0, cell_at(global_pos).y + 1)


## Whether cell is the bedrock under a seller's or miner's tile: never
## breakable (not even with the Bedrock Breaker), so landing hard on them
## (Pogo Stomp) or sawing along (Spiked Wheels) can't break it.
func is_npc_floor(cell: Vector2i) -> bool:
	var above := cell + Vector2i.UP
	if _shop_rect_for(above).has_point(above):
		return true
	for kind: StringName in NPC_KINDS:
		if npc_cell(chunk_of(above), kind) == above:
			return true
	return false


## Index in `shops` of the shop whose seller stands in cell, or -1.
func shop_at(cell: Vector2i) -> int:
	var rect := _shop_rect_for(cell)
	return shops.find(rect) if rect.has_point(cell) else -1


## Whether cell is open ground of a shop cave (seller there or gone).
func is_shop_cell(cell: Vector2i) -> bool:
	var rect := _shop_rect_for(cell)
	return rect.has_area() and shop_cave(rect).has(cell)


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
	var features := _features_of(chunk)
	if features.eye != NO_CELL:
		_carve_cave(features.eye_cave, features.eye + Vector2i.UP)
		set_cell(features.eye, 0, tile_of(features.eye, Block.EYE))
	for kind: StringName in NPC_KINDS:
		var npc: Vector2i = features[kind]
		if npc != NO_CELL:
			_carve_cave(features[String(kind) + "_cave"], npc)
			set_cell(npc + Vector2i.DOWN, 0, tile_of(npc + Vector2i.DOWN, Block.BEDROCK))  # is_npc_floor
	_bottom_row = maxi(_bottom_row, origin.y + CHUNK_SIZE)
	_min_chunk_x = mini(_min_chunk_x, chunk.x)
	_max_chunk_x = maxi(_max_chunk_x, chunk.x)
	_register_shops(chunk)
	_background.queue_redraw()
	chunk_generated.emit(chunk)


## The tile an NPC of `kind` (NPC_KINDS) stands in, in a chunk, or NO_CELL.
func npc_cell(chunk: Vector2i, kind: StringName) -> Vector2i:
	return _features_of(chunk)[kind]


## The open cells of a chunk's NPC cave of `kind` (empty: none).
func npc_cave(chunk: Vector2i, kind: StringName) -> Array[Vector2i]:
	return _features_of(chunk)[String(kind) + "_cave"]


## The NPC tile of `kind` if `cell` is one, else NO_CELL.
func npc_at(cell: Vector2i, kind: StringName) -> Vector2i:
	var npc := npc_cell(chunk_of(cell), kind)
	return npc if npc == cell else NO_CELL


## The tile the old miner sits in, in a chunk, or NO_CELL.
func miner_cell(chunk: Vector2i) -> Vector2i:
	return npc_cell(chunk, &"miner")


## The open cells of a chunk's miner cave (empty: none).
func miner_cave(chunk: Vector2i) -> Array[Vector2i]:
	return npc_cave(chunk, &"miner")


## The miner tile if `cell` is one, else NO_CELL.
func miner_at(cell: Vector2i) -> Vector2i:
	return npc_at(cell, &"miner")


## The open cells of a chunk's eye totem cave (empty: none).
func eye_cave(chunk: Vector2i) -> Array[Vector2i]:
	return _features_of(chunk).eye_cave


## The open cells of a shop's cave (the seller's tile is one of them).
func shop_cave(rect: Rect2i) -> Array[Vector2i]:
	if not _shop_caves.has(rect):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, &"shop_cave", rect.position.x, rect.position.y])
		_shop_caves[rect] = _cave_shape(rect.position, rng)
	return _shop_caves[rect]


## The seller runs off (his floor was dug out): the shop is gone for good.
func close_shop(rect: Rect2i) -> void:
	if shops.has(rect):
		shops.erase(rect)
		_eaten_shops[rect] = true
		shop_closed.emit(rect)


## A small random cave around `anchor` (see CAVE_MAX_SIDE): its open cells.
static func _cave_shape(anchor: Vector2i, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var left := rng.randi_range(1, CAVE_MAX_SIDE)
	var right := rng.randi_range(1, CAVE_MAX_SIDE)
	if left + right < 3:
		right += 1
	var cells: Array[Vector2i] = []
	for dx in range(-left, right + 1):
		var height := 3
		if dx == -left or dx == right:
			height = rng.randi_range(1, 2)
		elif dx != 0:
			height = rng.randi_range(2, 3)
		for k in height:
			cells.append(anchor + Vector2i(dx, -k))
	return cells


## Columns (x) of a cave.
static func cave_columns(cave: Array[Vector2i]) -> Array[int]:
	var columns: Array[int] = []
	for cell in cave:
		if not columns.has(cell.x):
			columns.append(cell.x)
	columns.sort()
	return columns


## Empties a cave and gives every column a solid floor (row anchor.y + 1).
func _carve_cave(cave: Array[Vector2i], anchor: Vector2i) -> void:
	for cell in cave:
		erase_cell(cell)
	for x in cave_columns(cave):
		var floor_cell := Vector2i(x, anchor.y + 1)
		if get_block(floor_cell) == -1:
			set_cell(floor_cell, 0, tile_of(floor_cell, Block.STONE if floor_cell.y > 40 else Block.DIRT))


## A chunk's eye totem and miner camp (each fully inside it, caves included):
## {eye: base stone or NO_CELL, eye_cave, and for each NPC kind <kind>: tile
## or NO_CELL, <kind>_cave}. A chunk without an eye rolls once for an NPC:
## miner, else wheel, else gambler, else gas station, else repair shop
## (NPC_RULES chances, stacked).
func _features_of(chunk: Vector2i) -> Dictionary:
	if _features.has(chunk):
		return _features[chunk]
	var result := _raw_features(chunk).duplicate()
	# Spacing: a feature gives way to one of its group (FEATURE_GROUPS) in a
	# neighbouring chunk closer than FEATURE_MIN_GAP that wins the tie-break
	# (_feature_rank).
	var kinds: Array[StringName] = [&"eye"]
	kinds.append_array(NPC_KINDS)
	for kind: StringName in kinds:
		var at: Vector2i = result[kind]
		if at == NO_CELL:
			continue
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var other := chunk + Vector2i(dx, dy)
				if other == chunk or _feature_rank(other) > _feature_rank(chunk):
					continue
				var raw := _raw_features(other)
				for their_kind: StringName in kinds:
					var theirs: Vector2i = raw[their_kind]
					if theirs != NO_CELL and feature_group(their_kind) == feature_group(kind) \
							and Vector2(theirs - at).length() < FEATURE_MIN_GAP:
						at = NO_CELL
		if at == NO_CELL:
			var none: Array[Vector2i] = []
			result[kind] = NO_CELL
			result[String(kind) + "_cave"] = none
	_features[chunk] = result
	return result


## Tie-break between neighbouring chunks' features (lower wins).
func _feature_rank(chunk: Vector2i) -> int:
	return hash([_seed, &"feature_rank", chunk.x, chunk.y])


## A chunk's eye or NPC before spacing (see _features_of).
func _raw_features(chunk: Vector2i) -> Dictionary:
	if _raw_feature_cache.has(chunk):
		return _raw_feature_cache[chunk]
	var none: Array[Vector2i] = []
	var result := {"eye": NO_CELL, "eye_cave": none}
	for kind: StringName in NPC_KINDS:
		result[kind] = NO_CELL
		result[String(kind) + "_cave"] = none
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, &"eye", chunk.x, chunk.y])
	if rng.randf() < EYE_CHANCE:
		for attempt in FEATURE_TRIES:
			var anchor := _feature_anchor(chunk, rng)
			var cave := _cave_shape(anchor, rng)
			if anchor.y + 1 >= EYE_MIN_ROW and _cave_fits(cave, anchor, chunk):
				result.eye = anchor + Vector2i.DOWN
				result.eye_cave = cave
				break
	if result.eye == NO_CELL:
		rng.seed = hash([_seed, &"miner", chunk.x, chunk.y])
		var roll := rng.randf()
		var kind := &""
		var below := 0.0
		for npc: StringName in NPC_KINDS:
			below += NPC_RULES[npc][0]
			if roll < below:
				kind = npc
				break
		if kind != &"":
			for attempt in FEATURE_TRIES:
				var anchor := _feature_anchor(chunk, rng)
				var cave := _cave_shape(anchor, rng)
				if anchor.y >= NPC_RULES[kind][1] and _cave_fits(cave, anchor, chunk):
					result[kind] = anchor
					result[String(kind) + "_cave"] = cave
					break
	_raw_feature_cache[chunk] = result
	return result


## A random anchor whose cave and floor fit inside the chunk.
func _feature_anchor(chunk: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	return chunk * CHUNK_SIZE + Vector2i(rng.randi_range(CAVE_MAX_SIDE, CHUNK_SIZE - 1 - CAVE_MAX_SIDE),
			rng.randi_range(3, CHUNK_SIZE - 2))


## Whether a cave (and its floor) stays out of clear columns, the chunk's
## artifact and the area around any shop cave.
func _cave_fits(cave: Array[Vector2i], anchor: Vector2i, chunk: Vector2i) -> bool:
	var artifact := _artifact_in(chunk)
	var cells := cave.duplicate()
	for x in cave_columns(cave):
		cells.append(Vector2i(x, anchor.y + 1))
	for cell: Vector2i in cells:
		if is_clear_column(cell.x) or cell == artifact:
			return false
		var shop := _shop_rect_for(cell)
		if shop.has_area() and Rect2i(shop.position - Vector2i(CAVE_MAX_SIDE + 1, 3), Vector2i(CAVE_MAX_SIDE * 2 + 3, 6)).has_point(cell):
			return false
	return true


func _generate_cell(cell: Vector2i, rng: RandomNumberGenerator) -> void:
	var clear_column := is_clear_column(cell.x)
	var block := _natural_block(cell, rng, clear_column)
	var shop := _shop_rect_for(cell)
	var cave := shop_cave(shop) if shop.has_area() else ([] as Array[Vector2i])
	if cave.has(cell):
		block = -1
	elif cell.y == shop.position.y + 1 and cave.has(cell + Vector2i.UP):
		# Shop floor: unbreakable bedrock under the seller (is_npc_floor),
		# diggable elsewhere.
		var seller := shop.position
		if cell.x == seller.x:
			block = Block.BEDROCK
		elif block == -1 or BLOCK_DATA[block].health <= 0:
			block = Block.STONE
	if block != -1:
		set_cell(cell, 0, tile_of(cell, block))


## The block generation puts at cell before artifacts and shop caves (-1: cave).
func _natural_block(cell: Vector2i, rng: RandomNumberGenerator, clear_column: bool) -> int:
	var y := cell.y
	var biome := biome_at(y)
	if y > 4 and not clear_column and _noise.get_noise_2d(cell.x, y) > biome.cave_threshold:
		return -1
	var i := WeightedRandom.pick_index(biome.block_weights.values(), rng)
	var block := int(biome.block_weights.keys()[i]) if i != -1 else Block.DIRT
	block = _enforce_min_depth(block, y)
	if clear_column and block == Block.BEDROCK:
		block = Block.STONE
	return block


## The All-Seeing Eye totem's base stone in a chunk (the totem stands in the
## open tile above it), or NO_CELL.
func eye_cell(chunk: Vector2i) -> Vector2i:
	return _features_of(chunk).eye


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
	if is_clear_column(cell.x):
		cell.x += 1 if cell.x < origin.x + CHUNK_SIZE - 1 else -1
	var shop := _shop_rect_for(cell)
	if shop.has_area() and (shop_cave(shop).has(cell) or shop_cave(shop).has(cell + Vector2i.UP)):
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
		var clear_columns := SHOP_SEGMENT / CLEAR_COLUMN_SPACING
		var choices := range(clear_columns)
		if _edge_coin(band, segment):  # the left edge's column goes to the left neighbour
			choices.erase(0)
		if not _edge_coin(band, segment + 1):  # the right edge's column goes to the right neighbour
			choices.erase(clear_columns - 1)
		var x := _segment_origin() + segment * SHOP_SEGMENT + CLEAR_COLUMN_SPACING / 2 \
				+ int(choices[rng.randi_range(0, choices.size() - 1)]) * CLEAR_COLUMN_SPACING
		var top := SHOP_FIRST_ROW + band * SHOP_SPACING
		_shop_cache[key] = Rect2i(x, top + SHOP_ROW, 1, 1)
	return _shop_cache[key]


## The coin of the edge between shop segments `segment` - 1 and `segment` in
## a band: true, the right segment gives up its leftmost clear column; false,
## the left one its rightmost.
func _edge_coin(band: int, segment: int) -> bool:
	return hash([_seed, &"shop_edge", band, segment]) % 2 == 0


## The seller tile of the shop nearest to `cell` at or below its row
## (generated yet or not, not eaten, run off or pruned), or an empty Rect2i.
func nearest_shop(cell: Vector2i) -> Rect2i:
	var band := floori((cell.y - SHOP_FIRST_ROW) / float(SHOP_SPACING))
	var segment := floori((cell.x - _segment_origin()) / float(SHOP_SEGMENT))
	var best := Rect2i()
	var best_distance := INF
	for b in range(maxi(band, 0), maxi(band + 4, 4)):
		for s in range(segment - 3, segment + 4):
			var probe := Vector2i(_segment_origin() + s * SHOP_SEGMENT, SHOP_FIRST_ROW + b * SHOP_SPACING)
			var rect := _shop_rect_for(probe)
			if not rect.has_area() or _eaten_shops.has(rect) or rect.position.y < maxi(_pruned_to, cell.y):
				continue
			var distance := Vector2(rect.get_center() - cell).length()
			if distance < best_distance:
				best_distance = distance
				best = rect
	return best


## The nearest cell holding `block` at or below `from`'s row, among the
## chunks generated so far, or NO_CELL.
func nearest_block_below(from: Vector2i, block: int) -> Vector2i:
	var chunks: Array = []
	for chunk: Vector2i in _chunks:
		if (chunk.y + 1) * CHUNK_SIZE > from.y:
			chunks.append([_rect_distance(Rect2i(chunk * CHUNK_SIZE, Vector2i.ONE * CHUNK_SIZE), from), chunk])
	chunks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := NO_CELL
	var best_distance := INF
	for entry: Array in chunks:
		if entry[0] >= best_distance:
			break
		var origin: Vector2i = entry[1] * CHUNK_SIZE
		for y in range(maxi(origin.y, from.y), origin.y + CHUNK_SIZE):
			for x in range(origin.x, origin.x + CHUNK_SIZE):
				var cell := Vector2i(x, y)
				if get_block(cell) == block:
					var distance := Vector2(cell - from).length()
					if distance < best_distance:
						best_distance = distance
						best = cell
	return best


static func _rect_distance(rect: Rect2i, cell: Vector2i) -> float:
	var dx := maxi(0, maxi(rect.position.x - cell.x, cell.x - (rect.end.x - 1)))
	var dy := maxi(0, maxi(rect.position.y - cell.y, cell.y - (rect.end.y - 1)))
	return Vector2(dx, dy).length()


## Left edge of shop segment 0: clear columns sit CLEAR_COLUMN_SPACING / 2 in
## from each segment's edges, so a shop never straddles two segments.
func _segment_origin() -> int:
	return spawn_cell().x - CLEAR_COLUMN_SPACING / 2


## Lists the shops whose seller tile lies in a newly generated chunk.
func _register_shops(chunk: Vector2i) -> void:
	var origin := chunk * CHUNK_SIZE
	for y in range(origin.y, origin.y + CHUNK_SIZE):
		if y < SHOP_FIRST_ROW + SHOP_ROW or posmod(y - SHOP_FIRST_ROW - SHOP_ROW, SHOP_SPACING) != 0:
			continue
		for x in range(origin.x, origin.x + CHUNK_SIZE):
			var rect := _shop_rect_for(Vector2i(x, y))
			if rect.position == Vector2i(x, y) \
					and not _eaten_shops.has(rect) and not shops.has(rect):
				shops.append(rect)
				shop_placed.emit(rect)


## Clear columns: no caves or bedrock (see CLEAR_COLUMN_SPACING). The spawn column is one.
func is_clear_column(x: int) -> bool:
	return posmod(x - spawn_cell().x, CLEAR_COLUMN_SPACING) == 0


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
			base.lightened(0.06), base.darkened(0.03), base.lightened(0.01), base.darkened(0.07),
			base.darkened(0.02), base.lightened(0.05), base.darkened(0.06), base.lightened(0.03)][variant]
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
			3 when not rock:  # a buried rusty can and a bolt
				fill.call(46, 40, 16, 22, Color(0.42, 0.2, 0.08))
				fill.call(48, 42, 12, 18, Color(0.6, 0.3, 0.1))
				fill.call(48, 48, 12, 3, Color(0.3, 0.14, 0.06))
				fill.call(16, 18, 8, 8, Color(0.35, 0.33, 0.32))
				fill.call(18, 20, 4, 4, Color(0.55, 0.53, 0.5))
			3:  # rusted rebar through the rock
				for k in 9:
					fill.call(6 + k * 8, 50 - k * 4, 8, 5, Color(0.45, 0.2, 0.08))
					fill.call(8 + k * 8, 50 - k * 4, 3, 2, Color(0.7, 0.36, 0.14))
			6:  # a dark stain
				fill.call(16, 40, 22, 18, base.darkened(0.1))
				fill.call(20, 36, 12, 26, base.darkened(0.1))
			7:  # a vein crossed by a crack
				for k in 8:
					fill.call(12 + k * 7, 26 + (k % 2) * 2, 7, 3, base.lightened(0.2))
				for k in 5:
					fill.call(40 + k * 2, 14 + k * 5, 3, 4, base.darkened(0.45))
			8 when not rock:  # a green glass bottle, neck up
				fill.call(18, 30, 14, 26, Color(0.12, 0.3, 0.14))
				fill.call(20, 32, 10, 22, Color(0.25, 0.55, 0.3))
				fill.call(22, 22, 6, 9, Color(0.25, 0.55, 0.3))
				fill.call(21, 20, 8, 3, Color(0.45, 0.3, 0.15))
				fill.call(22, 34, 3, 14, Color(0.6, 0.85, 0.6))
			9 when not rock:  # spent brass shell casings
				for q: Vector2i in [Vector2i(44, 20), Vector2i(54, 26), Vector2i(48, 34)]:
					fill.call(q.x, q.y, 6, 14, Color(0.5, 0.38, 0.1))
					fill.call(q.x + 1, q.y + 1, 4, 12, Color(0.85, 0.65, 0.2))
					fill.call(q.x + 1, q.y + 12, 4, 2, Color(0.55, 0.4, 0.12))
			10 when not rock:  # a rusty cog
				for k in 8:
					var a := TAU * k / 8.0
					fill.call(52 + roundi(cos(a) * 11.0) - 2, 52 + roundi(sin(a) * 11.0) - 2, 5, 5, Color(0.45, 0.2, 0.08))
				fill.call(44, 44, 16, 16, Color(0.55, 0.26, 0.1))
				fill.call(48, 48, 8, 8, base.darkened(0.35))
			11 when not rock:  # a snail-shell fossil
				fill.call(16, 16, 18, 18, base.lightened(0.18))
				fill.call(19, 19, 12, 12, base.darkened(0.15))
				fill.call(22, 22, 8, 8, base.lightened(0.18))
				fill.call(24, 24, 3, 3, base.darkened(0.25))
			8:  # an ammonite fossil: a ridged spiral
				for k in 10:
					var a := k * 0.9
					var r := 3.0 + k * 1.4
					fill.call(48 + roundi(cos(a) * r) - 2, 46 + roundi(sin(a) * r) - 2, 5, 5, base.lightened(0.25 - k * 0.01))
				fill.call(47, 45, 3, 3, base.darkened(0.3))
			9:  # glittering quartz flecks
				for q: Vector2i in [Vector2i(14, 20), Vector2i(30, 52), Vector2i(58, 18), Vector2i(62, 60), Vector2i(40, 34), Vector2i(20, 64)]:
					fill.call(q.x, q.y, 3, 3, Color(0.92, 0.92, 0.95))
					fill.call(q.x + 1, q.y - 2, 1, 7, Color(1, 1, 1, 0.8))
			10:  # a wide split, the dark gap with a lit edge
				for k in 10:
					fill.call(4 + k * 7, 66 - k * 6, 8, 5, base.darkened(0.55))
					fill.call(4 + k * 7, 64 - k * 6, 8, 2, base.lightened(0.18))
			11:  # a bolted scrap plate rusting in the rock
				fill.call(36, 14, 32, 22, Color(0.35, 0.16, 0.07))
				fill.call(38, 16, 28, 18, Color(0.52, 0.25, 0.1))
				for q: Vector2i in [Vector2i(40, 18), Vector2i(61, 18), Vector2i(40, 29), Vector2i(61, 29)]:
					fill.call(q.x, q.y, 3, 3, Color(0.7, 0.7, 0.72))
	if data.has("gem"):
		var gem: Color = data.gem
		gem = [gem, gem, gem.lightened(0.08), gem.darkened(0.06), gem, gem.lightened(0.05), gem.darkened(0.04), gem][variant % 8]
		# A crystal spire: a tall shard from `x, y` (its foot), `h` tall,
		# `w` half-wide, tapering to a point, with a light face.
		var shard := func(x: int, y: int, h: int, w: int) -> void:
			for dy in h:
				var half := w if dy < h * 0.6 else roundi(w * (h - dy) / (h * 0.4))
				fill.call(x - half - 1, y - dy, half * 2 + 3, 1, gem.darkened(0.45))
				fill.call(x - half, y - dy, half * 2 + 1, 1, gem if dy % 9 != 4 else gem.lightened(0.15))
				fill.call(x - half, y - dy, maxi(1, half), 1, gem.lightened(0.25))
		match variant:
			4:  # spires growing from the bottom left
				shard.call(18, 70, 40, 6)
				shard.call(32, 72, 30, 5)
				shard.call(8, 66, 22, 4)
				fill.call(16, 34, 2, 4, Color.WHITE)
			5:  # one big gem
				diamond.call(40, 40, 22, gem.darkened(0.4))
				diamond.call(40, 40, 18, gem)
				diamond.call(36, 34, 8, gem.lightened(0.3))
				fill.call(32, 30, 4, 4, Color.WHITE)
			6:  # a geode: a dark hollow lined with gems
				diamond.call(40, 42, 24, base.darkened(0.5))
				diamond.call(40, 42, 17, Color(0.08, 0.06, 0.06))
				for k in 8:
					var a := TAU * k / 8.0
					diamond.call(40 + roundi(cos(a) * 13.0), 42 + roundi(sin(a) * 13.0), 5, gem)
				fill.call(37, 39, 6, 6, gem.lightened(0.3))
			7:  # a spray of tiny sparkles round a small spire
				shard.call(54, 64, 26, 4)
				for q: Vector2i in [Vector2i(16, 18), Vector2i(26, 44), Vector2i(14, 62), Vector2i(40, 22), Vector2i(64, 20), Vector2i(36, 58)]:
					diamond.call(q.x, q.y, 4, gem)
					fill.call(q.x, q.y - 1, 1, 1, Color.WHITE)
			_:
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
		ore = [ore, ore, ore.lightened(0.06), ore.darkened(0.06), ore, ore.lightened(0.04), ore.darkened(0.04), ore][variant % 8]
		var nuggets: Array[Rect2i] = [Rect2i(14, 14, 16, 12), Rect2i(46, 18, 14, 14), Rect2i(22, 44, 18, 14),
				Rect2i(52, 50, 12, 12), Rect2i(34, 30, 10, 8)]
		match variant:
			2, 3:  # scattered the other way
				nuggets = [Rect2i(40, 12, 14, 12), Rect2i(12, 30, 16, 14), Rect2i(44, 40, 18, 14),
						Rect2i(20, 56, 12, 10), Rect2i(54, 24, 10, 8)]
			4:  # a diagonal vein of nuggets
				nuggets = [Rect2i(8, 56, 12, 10), Rect2i(20, 46, 14, 10), Rect2i(32, 36, 14, 12),
						Rect2i(46, 26, 12, 10), Rect2i(58, 14, 12, 10), Rect2i(26, 60, 6, 5), Rect2i(54, 40, 6, 5)]
			5:  # one big chunk and a few specks
				nuggets = [Rect2i(24, 24, 30, 26), Rect2i(12, 60, 7, 6), Rect2i(58, 14, 7, 6), Rect2i(60, 58, 8, 7)]
			6:  # a flat seam across the block
				nuggets = [Rect2i(6, 34, 18, 8), Rect2i(26, 36, 14, 9), Rect2i(42, 32, 16, 9), Rect2i(60, 35, 14, 8),
						Rect2i(30, 14, 8, 6), Rect2i(48, 60, 8, 6)]
			7:  # a ring of nuggets round a bare middle
				nuggets = [Rect2i(30, 10, 14, 10), Rect2i(54, 24, 12, 12), Rect2i(52, 52, 14, 12),
						Rect2i(24, 58, 14, 10), Rect2i(10, 30, 12, 14)]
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
			# The eye totem's plinth: a stepped, carved slab with a lip on top
			# and a row of glowing amber runes.
			fill.call(0, 0, BLOCK_SIZE, 10, base.lightened(0.3))
			fill.call(0, 10, BLOCK_SIZE, 3, base.darkened(0.4))
			fill.call(6, 13, BLOCK_SIZE - 12, BLOCK_SIZE - 13, base.lightened(0.08))
			fill.call(6, BLOCK_SIZE - 8, BLOCK_SIZE - 12, 2, base.darkened(0.35))
			var rune := Color(1.0, 0.7, 0.2)
			for i in 4:
				var x := 14 + i * 15
				fill.call(x, 30, 3, 20, rune.darkened(0.5))
				fill.call(x, 30, 3, 18, rune)
				match i % 3:
					0: fill.call(x + 3, 30, 6, 3, rune)
					1: fill.call(x - 5, 39, 8, 3, rune)
					2: fill.call(x + 3, 45, 6, 3, rune)
			diamond.call(40, 60, 5, Color(0.95, 0.85, 0.65))
			diamond.call(40, 60, 2, Color(0.05, 0.03, 0.02))
		Block.BEDROCK:
			for i in 6:
				var q := Vector2i(rng.randi_range(6, BLOCK_SIZE - 26), rng.randi_range(6, BLOCK_SIZE - 26))
				fill.call(q.x, q.y, 20, 4, base.lightened(0.15))


static func _fill_diamond(image: Image, center: Vector2i, radius: int, color: Color) -> void:
	for dy in range(-radius, radius + 1):
		var half := radius - absi(dy)
		image.fill_rect(Rect2i(center.x - half, center.y + dy, half * 2 + 1, 1), color)
