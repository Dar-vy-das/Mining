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
## Looks per block type, all close to the plain look: a hair lighter or
## darker, the speckles in other places, now and then a small faint detail
## (a pebble, a root, a hairline crack, a pale vein); ores and gems sit in
## the same layout nudged a few pixels. So the ground doesn't tile visibly
## without looking busy.
const TILE_VARIANTS := 8
## The blocks that fill most of the ground get more looks.
const COMMON_TILE_VARIANTS := 24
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
## Two relic blocks never sit closer than this many cells: of two that
## would, the one whose chunk loses the tie-break (_feature_rank) isn't placed.
const ARTIFACT_MIN_GAP := 10.0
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
## Kinds spaced as one (lucky wheels, gamblers, grab rats and safecrackers never stand close
## together either); any other kind is its own group.
const FEATURE_GROUPS := {&"wheel": &"games", &"gambler": &"games", &"grab": &"games", &"vault": &"games"}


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
## Grab rats (Smash & Grab: open safe doors until three match, win that
## ore), one-offs, spaced with the other games.
const GRAB_CHANCE := 0.1
const GRAB_MIN_ROW := 20
## Safecrackers (Vault Crack: guess the vault's code), one-offs, spaced
## with the other games.
const VAULT_CHANCE := 0.1
const VAULT_MIN_ROW := 25
## Every NPC kind with a camp: npc_cell / npc_cave / npc_at take one.
const NPC_KINDS: Array[StringName] = [&"miner", &"wheel", &"gambler", &"station", &"repair", &"smith", &"grab", &"vault"]
const NPC_RULES := {
	&"miner": [MINER_CHANCE, MINER_MIN_ROW],
	&"wheel": [WHEEL_CHANCE, WHEEL_MIN_ROW],
	&"gambler": [GAMBLER_CHANCE, GAMBLER_MIN_ROW],
	&"station": [STATION_CHANCE, STATION_MIN_ROW],
	&"repair": [REPAIR_CHANCE, REPAIR_MIN_ROW],
	&"smith": [SMITH_CHANCE, SMITH_MIN_ROW],
	&"grab": [GRAB_CHANCE, GRAB_MIN_ROW],
	&"vault": [VAULT_CHANCE, VAULT_MIN_ROW],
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
var _artifact_cache: Dictionary = {}  # chunk -> its relic block after spacing (_artifact_in)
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
	_artifact_cache.clear()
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
	if _artifact_cache.has(chunk):
		return _artifact_cache[chunk]
	var cell := _raw_artifact(chunk)
	if cell != NO_CELL and cell != Vector2i(spawn_cell().x, ARTIFACT_FIRST_ROW):
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var other := chunk + Vector2i(dx, dy)
				if other == chunk:
					continue
				var theirs := _raw_artifact(other)
				if theirs == NO_CELL or Vector2(theirs - cell).length() >= ARTIFACT_MIN_GAP:
					continue
				if theirs == Vector2i(spawn_cell().x, ARTIFACT_FIRST_ROW) or _feature_rank(other) < _feature_rank(chunk):
					cell = NO_CELL
	_artifact_cache[chunk] = cell
	return cell


## A chunk's relic block before spacing (see _artifact_in).
func _raw_artifact(chunk: Vector2i) -> Vector2i:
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
	# A hair lighter or darker per variant (0: the plain look).
	var shift := 0.0 if variant == 0 else (posmod(variant * 5, 7) - 3) * 0.012
	base = base.lightened(shift) if shift > 0.0 else base.darkened(-shift)
	fill.call(0, 0, BLOCK_SIZE, BLOCK_SIZE, base.darkened(0.35))
	fill.call(3, 3, BLOCK_SIZE - 6, BLOCK_SIZE - 6, base)
	for i in 14:
		var p := Vector2i(rng.randi_range(8, BLOCK_SIZE - 14), rng.randi_range(8, BLOCK_SIZE - 14))
		fill.call(p.x, p.y, 6, 6, base.darkened(0.15) if i % 2 == 0 else base.lightened(0.12))
	var plain := not (data.has("artifact") or block in [Block.FUEL, Block.BEDROCK, Block.EYE])
	# Every third look gets one small, faint detail.
	if plain and variant > 0 and variant % 3 == 0:
		var rock: bool = data.material != &"soil"
		var at := Vector2i(12 + posmod(variant * 23, 44), 12 + posmod(variant * 37, 44))
		match posmod(floori(variant / 3.0), 4):
			0 when not rock:  # a pebble
				fill.call(at.x, at.y, 7, 5, base.lerp(Color(0.5, 0.48, 0.45), 0.5))
				fill.call(at.x + 1, at.y, 3, 2, base.lerp(Color(0.65, 0.63, 0.6), 0.5))
			1 when not rock:  # a thin root
				for k in 4:
					fill.call(at.x + k * 4, at.y + k * 3, 4, 2, base.darkened(0.2))
			2 when not rock:  # a darker clump
				fill.call(at.x, at.y, 12, 8, base.darkened(0.07))
			0:  # a hairline crack
				for k in 5:
					fill.call(at.x + 16 - k * 4, at.y + k * 4, 2, 4, base.darkened(0.25))
			1:  # a pale vein
				for k in 6:
					fill.call(at.x + k * 5, at.y + 8 - k * 2, 5, 2, base.lightened(0.1))
			2:  # a chipped patch
				fill.call(at.x, at.y, 12, 8, base.lightened(0.06))
			_:  # a tiny dark stain
				fill.call(at.x, at.y, 10, 10, base.darkened(0.06))
	# Ores and gems: the same layout in every look, nudged a few pixels.
	var nudge := func(x: int, y: int) -> Vector2i:
		if variant == 0:
			return Vector2i(x, y)
		return Vector2i(x + posmod(variant * 7 + x, 7) - 3, y + posmod(variant * 5 + y, 7) - 3)
	if data.has("gem"):
		var gem: Color = data.gem
		gem = gem.lightened(shift) if shift > 0.0 else gem.darkened(-shift)
		var spots: Array = [[28, 30, 14, 9], [52, 50, 11, 7], [30, 60, 7, 0]]
		for spot: Array in spots:
			var c: Vector2i = nudge.call(spot[0], spot[1])
			if spot[3] > 0:
				diamond.call(c.x, c.y, spot[2], gem.darkened(0.3))
				diamond.call(c.x, c.y, spot[3], gem)
			else:
				diamond.call(c.x, c.y, spot[2], gem)
		var shine: Vector2i = nudge.call(spots[0][0], spots[0][1])
		fill.call(shine.x - 4, shine.y - 5, 3, 3, Color.WHITE)
	if data.has("ore"):
		var ore: Color = data.ore
		ore = ore.lightened(shift) if shift > 0.0 else ore.darkened(-shift)
		var nuggets: Array[Rect2i] = [Rect2i(14, 14, 16, 12), Rect2i(46, 18, 14, 14), Rect2i(22, 44, 18, 14),
				Rect2i(52, 50, 12, 12), Rect2i(34, 30, 10, 8)]
		for n in nuggets:
			var at: Vector2i = nudge.call(n.position.x, n.position.y)
			fill.call(at.x - 2, at.y - 2, n.size.x + 4, n.size.y + 4, ore.darkened(0.45))
			fill.call(at.x, at.y, n.size.x, n.size.y, ore)
			fill.call(at.x + (n.size.x - 6 if flip else 2), at.y + 2, 4, 3, ore.lightened(0.4))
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
