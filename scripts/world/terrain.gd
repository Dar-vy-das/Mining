class_name Terrain
extends TileMapLayer
## Endless grid of diggable blocks, generated in rows as the player descends
## and pruned above the Collapse. Row 0 is the surface; rows grow downward.
## Depth layers come from BiomeData resources in res://data/biomes/.
## If no TileSet is assigned, a placeholder one is generated (atlas x = Block).

signal rows_generated(up_to_row: int)

enum Block {
	GRASS, DIRT, CLAY, STONE, GRANITE, BEDROCK, FUEL,
	QUARTZ, AMETHYST, RUBY, DIAMOND, BRICK, KEY,
	TOPAZ, EMERALD, SAPPHIRE, BLACK_OPAL,
	COAL, COPPER, IRON, SILVER, GOLD, PLATINUM,
}

const BLOCK_SIZE := 80
const BIOME_DIR := "res://data/biomes/"

## Per-block data, keyed by Block.
##   dig_time <= 0: unbreakable.  material: soil / rock / crystal / ore (per-material stats).
##   item: resource added to the cargo hold (see Items).  gem / ore: placeholder art colour.
const BLOCK_DATA := {
	Block.GRASS: {"color": Color(0.36, 0.62, 0.23), "dig_time": 0.25, "xp": 1, "material": &"soil"},
	Block.DIRT: {"color": Color(0.55, 0.36, 0.2), "dig_time": 0.3, "xp": 1, "material": &"soil"},
	Block.CLAY: {"color": Color(0.66, 0.42, 0.3), "dig_time": 0.5, "xp": 2, "material": &"soil", "item": &"clay"},
	Block.STONE: {"color": Color(0.45, 0.45, 0.48), "dig_time": 0.9, "xp": 3, "material": &"rock", "item": &"stone"},
	Block.GRANITE: {"color": Color(0.5, 0.33, 0.38), "dig_time": 1.6, "xp": 5, "material": &"rock", "item": &"granite"},
	Block.BEDROCK: {"color": Color(0.17, 0.16, 0.2), "dig_time": 0.0, "xp": 0, "material": &"rock"},
	Block.FUEL: {"color": Color(0.55, 0.36, 0.2), "dig_time": 0.2, "xp": 0, "material": &"soil", "fuel": 30.0},
	Block.QUARTZ: {"color": Color(0.55, 0.36, 0.2), "dig_time": 0.35, "xp": 2, "material": &"crystal",
			"item": &"quartz", "gem": Color(0.95, 0.9, 1.0)},
	Block.AMETHYST: {"color": Color(0.55, 0.36, 0.2), "dig_time": 0.5, "xp": 4, "material": &"crystal",
			"item": &"amethyst", "gem": Color(0.7, 0.4, 0.95)},
	Block.RUBY: {"color": Color(0.45, 0.45, 0.48), "dig_time": 0.8, "xp": 7, "material": &"crystal",
			"item": &"ruby", "gem": Color(0.95, 0.15, 0.3)},
	Block.DIAMOND: {"color": Color(0.45, 0.45, 0.48), "dig_time": 1.2, "xp": 12, "material": &"crystal",
			"item": &"diamond", "gem": Color(0.55, 0.95, 1.0)},
	Block.BRICK: {"color": Color(0.5, 0.42, 0.32), "dig_time": 0.7, "xp": 1, "material": &"rock"},
	Block.KEY: {"color": Color(0.55, 0.36, 0.2), "dig_time": 0.3, "xp": 5, "material": &"soil", "key": true},
	Block.TOPAZ: {"color": Color(0.55, 0.36, 0.2), "dig_time": 0.4, "xp": 3, "material": &"crystal",
			"item": &"topaz", "gem": Color(1.0, 0.75, 0.2)},
	Block.EMERALD: {"color": Color(0.45, 0.45, 0.48), "dig_time": 0.7, "xp": 6, "material": &"crystal",
			"item": &"emerald", "gem": Color(0.2, 0.85, 0.4)},
	Block.SAPPHIRE: {"color": Color(0.45, 0.45, 0.48), "dig_time": 1.0, "xp": 9, "material": &"crystal",
			"item": &"sapphire", "gem": Color(0.2, 0.4, 1.0)},
	Block.BLACK_OPAL: {"color": Color(0.5, 0.33, 0.38), "dig_time": 1.3, "xp": 15, "material": &"crystal",
			"item": &"black_opal", "gem": Color(0.45, 0.25, 0.7)},
	Block.COAL: {"color": Color(0.45, 0.45, 0.48), "dig_time": 0.6, "xp": 2, "material": &"ore",
			"item": &"coal", "ore": Color(0.12, 0.12, 0.14), "fuel": 4.0},
	Block.COPPER: {"color": Color(0.45, 0.45, 0.48), "dig_time": 0.7, "xp": 3, "material": &"ore",
			"item": &"copper", "ore": Color(0.85, 0.48, 0.25)},
	Block.IRON: {"color": Color(0.45, 0.45, 0.48), "dig_time": 0.9, "xp": 4, "material": &"ore",
			"item": &"iron", "ore": Color(0.52, 0.26, 0.2)},
	Block.SILVER: {"color": Color(0.45, 0.45, 0.48), "dig_time": 1.1, "xp": 7, "material": &"ore",
			"item": &"silver", "ore": Color(0.88, 0.9, 0.93)},
	Block.GOLD: {"color": Color(0.5, 0.33, 0.38), "dig_time": 1.2, "xp": 10, "material": &"ore",
			"item": &"gold", "ore": Color(1.0, 0.82, 0.2)},
	Block.PLATINUM: {"color": Color(0.5, 0.33, 0.38), "dig_time": 1.6, "xp": 15, "material": &"ore",
			"item": &"platinum", "ore": Color(0.78, 0.92, 0.97)},
}

## World width in blocks (including the two bedrock walls).
@export var width := 48
## Height of the side walls above the surface, in blocks.
@export var wall_height := 12

var biomes: Array[BiomeData] = []

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _generated_to := 0  # first row not generated yet
var _pruned_to := 0     # first row not pruned yet
var _dig_cell := Vector2i.ZERO
var _dig_progress := 0.0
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
	_rng.seed = world_seed
	_noise.seed = world_seed
	_noise.frequency = 0.07
	_generated_to = -wall_height
	_pruned_to = -wall_height
	ensure_generated(40)


## Generates rows until `row` (exclusive) exists.
func ensure_generated(row: int) -> void:
	if row <= _generated_to:
		return
	while _generated_to < row:
		_generate_row(_generated_to)
		_generated_to += 1
	_background.queue_redraw()
	rows_generated.emit(_generated_to)


func generated_to() -> int:
	return _generated_to


func pruned_to() -> int:
	return _pruned_to


func set_block(cell: Vector2i, block: int) -> void:
	if block == -1:
		erase_cell(cell)
	else:
		set_cell(cell, 0, Vector2i(block, 0))


## Carves an empty room (interior rect, in cells) framed by brick.
func stamp_room(interior: Rect2i) -> void:
	var frame := interior.grow(1)
	for x in range(frame.position.x, frame.end.x):
		for y in range(frame.position.y, frame.end.y):
			var inside := interior.has_point(Vector2i(x, y))
			set_block(Vector2i(x, y), -1 if inside else Block.BRICK)


## Material of the block at cell (&"soil", &"rock", &"crystal"), or &"" if empty.
func material_of(cell: Vector2i) -> StringName:
	var block := get_block(cell)
	return &"" if block == -1 else BLOCK_DATA[block].material


## Removes every row above `row` (buried by the Collapse).
func prune_above(row: int) -> void:
	while _pruned_to < mini(row, _generated_to):
		for x in width:
			erase_cell(Vector2i(x, _pruned_to))
		_pruned_to += 1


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
	return dig_time(cell) > 0.0


## Seconds to dig the block at cell with a drill power of 1 (0 if not diggable).
func dig_time(cell: Vector2i) -> float:
	var block := get_block(cell)
	return 0.0 if block == -1 else BLOCK_DATA[block].dig_time


## Depth in metres (blocks below the surface) at a world position.
func depth_at(global_pos: Vector2) -> int:
	return maxi(0, cell_at(global_pos).y + 1)


func spawn_position() -> Vector2:
	return cell_center(Vector2i(int(width / 2.0), -1))


func world_width() -> float:
	return width * BLOCK_SIZE


# --- Digging -----------------------------------------------------------------

func set_dig_progress(cell: Vector2i, ratio: float) -> void:
	_dig_cell = cell
	_dig_progress = clampf(ratio, 0.0, 1.0)
	_overlay.queue_redraw()


func clear_dig_progress() -> void:
	_dig_progress = 0.0
	_overlay.queue_redraw()


## Removes a block and publishes "block_dug".
## source: &"drill" (player's drill) or &"skill" (skill effects; won't re-trigger drill skills).
func remove_block(cell: Vector2i, source: StringName = &"drill", direction := Vector2i.ZERO) -> bool:
	var block := get_block(cell)
	if block == -1:
		return false
	erase_cell(cell)
	if cell == _dig_cell:
		clear_dig_progress()
	Events.publish(&"block_dug", {"cell": cell, "block": block, "source": source, "direction": direction})
	return true


# --- Generation & drawing ----------------------------------------------------

func _load_biomes() -> void:
	biomes.clear()
	for file in ResourceLoader.list_directory(BIOME_DIR):
		if file.ends_with(".tres") or file.ends_with(".res"):
			biomes.append(load(BIOME_DIR + file))
	biomes.sort_custom(func(a: BiomeData, b: BiomeData) -> bool: return a.start_depth < b.start_depth)
	assert(not biomes.is_empty(), "No biomes found in " + BIOME_DIR)


func _generate_row(y: int) -> void:
	var biome := biome_at(y)
	var keys := biome.block_weights.keys()
	var weights := biome.block_weights.values()
	for x in width:
		var block := -1
		if x == 0 or x == width - 1:
			block = Block.BEDROCK
		elif y == 0:
			block = Block.GRASS
		elif y > 0:
			var is_cave := y > 4 and _noise.get_noise_2d(x, y) > biome.cave_threshold
			if not is_cave:
				var i := WeightedRandom.pick_index(weights, _rng)
				block = int(keys[i]) if i != -1 else Block.DIRT
				block = _enforce_min_depth(block, y)
		if block != -1:
			set_cell(Vector2i(x, y), 0, Vector2i(block, 0))


## Valuable crystals and ores only exist deep down: anything picked above
## its min_depth becomes the rock it would be embedded in.
func _enforce_min_depth(block: int, y: int) -> int:
	var item: StringName = BLOCK_DATA[block].get("item", &"")
	if item and Items.min_depth(item) > y:
		return Block.STONE if y > 40 else Block.DIRT
	return block


func _draw_background() -> void:
	for i in biomes.size():
		var top := maxi(biomes[i].start_depth, 0)
		var bottom := biomes[i + 1].start_depth if i + 1 < biomes.size() else _generated_to
		bottom = mini(bottom, _generated_to)
		if bottom > top:
			_background.draw_rect(Rect2(0, top * BLOCK_SIZE, width * BLOCK_SIZE, (bottom - top) * BLOCK_SIZE),
					biomes[i].background_color)


func _draw_overlay() -> void:
	if _dig_progress <= 0.0:
		return
	var center := map_to_local(_dig_cell)
	var half := BLOCK_SIZE / 2.0
	_overlay.draw_rect(Rect2(center - Vector2(half, half), Vector2.ONE * BLOCK_SIZE),
			Color(0, 0, 0, 0.5 * _dig_progress))
	var crack := Color(0, 0, 0, 0.8)
	for dir: Vector2 in [Vector2(1, -0.6), Vector2(-0.8, -0.9), Vector2(-1, 0.5), Vector2(0.4, 1)]:
		_overlay.draw_line(center, center + dir * half * _dig_progress, crack, 3.0)


func _build_placeholder_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(BLOCK_SIZE, BLOCK_SIZE)
	ts.add_physics_layer()

	var image := Image.create(BLOCK_SIZE * BLOCK_DATA.size(), BLOCK_SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for block: int in BLOCK_DATA:
		var base: Color = BLOCK_DATA[block].color
		var ox := block * BLOCK_SIZE
		if block == Block.GRASS:
			base = BLOCK_DATA[Block.DIRT].color
		image.fill_rect(Rect2i(ox, 0, BLOCK_SIZE, BLOCK_SIZE), base.darkened(0.35))
		image.fill_rect(Rect2i(ox + 3, 3, BLOCK_SIZE - 6, BLOCK_SIZE - 6), base)
		if block != Block.BRICK:
			for i in 14:
				var p := Vector2i(rng.randi_range(8, BLOCK_SIZE - 14), rng.randi_range(8, BLOCK_SIZE - 14))
				var speck := base.darkened(0.15) if i % 2 == 0 else base.lightened(0.12)
				image.fill_rect(Rect2i(ox + p.x, p.y, 6, 6), speck)
		if BLOCK_DATA[block].has("gem"):
			var gem: Color = BLOCK_DATA[block].gem
			_fill_diamond(image, Vector2i(ox + 28, 30), 14, gem.darkened(0.3))
			_fill_diamond(image, Vector2i(ox + 28, 30), 9, gem)
			_fill_diamond(image, Vector2i(ox + 52, 50), 11, gem.darkened(0.3))
			_fill_diamond(image, Vector2i(ox + 52, 50), 7, gem)
			_fill_diamond(image, Vector2i(ox + 30, 60), 7, gem)
			image.fill_rect(Rect2i(ox + 24, 25, 3, 3), Color.WHITE)
		if BLOCK_DATA[block].has("ore"):
			var ore: Color = BLOCK_DATA[block].ore
			for nugget: Rect2i in [Rect2i(14, 14, 16, 12), Rect2i(46, 18, 14, 14), Rect2i(22, 44, 18, 14),
					Rect2i(52, 50, 12, 12), Rect2i(34, 30, 10, 8)]:
				image.fill_rect(Rect2i(ox + nugget.position.x - 2, nugget.position.y - 2, nugget.size.x + 4, nugget.size.y + 4), ore.darkened(0.45))
				image.fill_rect(Rect2i(ox + nugget.position.x, nugget.position.y, nugget.size.x, nugget.size.y), ore)
				image.fill_rect(Rect2i(ox + nugget.position.x + 2, nugget.position.y + 2, 4, 3), ore.lightened(0.4))
		match block:
			Block.BRICK:
				var mortar := base.darkened(0.4)
				for row in 4:
					image.fill_rect(Rect2i(ox, row * 20, BLOCK_SIZE, 3), mortar)
					var shift := 0 if row % 2 == 0 else 20
					for col in 3:
						image.fill_rect(Rect2i(ox + shift + col * 40, row * 20, 3, 20), mortar)
			Block.KEY:
				var gold := Color(1.0, 0.8, 0.2)
				image.fill_rect(Rect2i(ox + 16, 28, 22, 22), gold.darkened(0.3))
				image.fill_rect(Rect2i(ox + 21, 33, 12, 12), base)
				image.fill_rect(Rect2i(ox + 38, 36, 28, 7), gold)
				image.fill_rect(Rect2i(ox + 52, 43, 5, 9), gold)
				image.fill_rect(Rect2i(ox + 60, 43, 5, 12), gold)
			Block.GRASS:
				var green: Color = BLOCK_DATA[Block.GRASS].color
				image.fill_rect(Rect2i(ox, 0, BLOCK_SIZE, 22), green)
				image.fill_rect(Rect2i(ox, 22, BLOCK_SIZE, 4), green.darkened(0.3))
			Block.FUEL:
				# Red jerry can.
				image.fill_rect(Rect2i(ox + 22, 18, 36, 46), Color(0.55, 0.05, 0.05))
				image.fill_rect(Rect2i(ox + 25, 21, 30, 40), Color(0.9, 0.15, 0.1))
				image.fill_rect(Rect2i(ox + 44, 10, 10, 10), Color(0.25, 0.25, 0.25))
				image.fill_rect(Rect2i(ox + 30, 34, 20, 4), Color(1, 0.85, 0.3))
				image.fill_rect(Rect2i(ox + 38, 26, 4, 20), Color(1, 0.85, 0.3))
			Block.BEDROCK:
				for i in 6:
					var q := Vector2i(rng.randi_range(6, BLOCK_SIZE - 26), rng.randi_range(6, BLOCK_SIZE - 26))
					image.fill_rect(Rect2i(ox + q.x, q.y, 20, 4), base.lightened(0.15))

	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(BLOCK_SIZE, BLOCK_SIZE)
	ts.add_source(source, 0)

	var h := BLOCK_SIZE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for block: int in BLOCK_DATA:
		var coords := Vector2i(block, 0)
		source.create_tile(coords)
		var data := source.get_tile_data(coords, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, square)
	return ts


static func _fill_diamond(image: Image, center: Vector2i, radius: int, color: Color) -> void:
	for dy in range(-radius, radius + 1):
		var half := radius - absi(dy)
		image.fill_rect(Rect2i(center.x - half, center.y + dy, half * 2 + 1, 1), color)
