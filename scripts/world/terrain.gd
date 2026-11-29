class_name Terrain
extends TileMapLayer
## Grid of diggable blocks. Row 0 is the surface; rows grow downward.
## If no TileSet is assigned, a placeholder one is generated (one tile per Block,
## atlas x = Block value), so real art can replace it later.

enum Block { GRASS, DIRT, CLAY, STONE, BEDROCK }

const BLOCK_SIZE := 80

## Per-block data, keyed by Block. dig_time <= 0 means unbreakable.
const BLOCK_DATA := {
	Block.GRASS: {"color": Color(0.36, 0.62, 0.23), "dig_time": 0.25},
	Block.DIRT: {"color": Color(0.55, 0.36, 0.2), "dig_time": 0.3},
	Block.CLAY: {"color": Color(0.66, 0.42, 0.3), "dig_time": 0.5},
	Block.STONE: {"color": Color(0.45, 0.45, 0.48), "dig_time": 0.9},
	Block.BEDROCK: {"color": Color(0.17, 0.16, 0.2), "dig_time": 0.0},
}

const BACKGROUND_COLOR := Color(0.16, 0.11, 0.08)

## World size in blocks.
@export var width := 48
@export var depth := 300
## Height of the side walls above the surface, in blocks.
@export var wall_height := 12
## 0 = random world each run.
@export var world_seed := 0

var _dig_cell := Vector2i.ZERO
var _dig_progress := 0.0
var _background := Node2D.new()
var _overlay := Node2D.new()


func _ready() -> void:
	if tile_set == null:
		tile_set = _build_placeholder_tileset()
	_background.z_index = -1
	_background.draw.connect(_draw_background)
	add_child(_background)
	_overlay.z_index = 1
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	generate()


func generate() -> void:
	clear()
	var rng := RandomNumberGenerator.new()
	if world_seed != 0:
		rng.seed = world_seed
	else:
		rng.randomize()
	for x in width:
		for y in range(-wall_height, depth):
			var block := _pick_block(x, y, rng)
			if block != -1:
				set_cell(Vector2i(x, y), 0, Vector2i(block, 0))
	_background.queue_redraw()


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


## World area covered by the terrain, including the walls above the surface.
func world_bounds() -> Rect2:
	var top_left := to_global(Vector2(0, -wall_height * BLOCK_SIZE))
	return Rect2(top_left, Vector2(width, depth + wall_height) * BLOCK_SIZE)


# --- Digging -----------------------------------------------------------------

func set_dig_progress(cell: Vector2i, ratio: float) -> void:
	_dig_cell = cell
	_dig_progress = clampf(ratio, 0.0, 1.0)
	_overlay.queue_redraw()


func clear_dig_progress() -> void:
	_dig_progress = 0.0
	_overlay.queue_redraw()


func remove_block(cell: Vector2i) -> void:
	var block := get_block(cell)
	if block == -1:
		return
	erase_cell(cell)
	clear_dig_progress()
	Events.publish(&"block_dug", {"cell": cell, "block": block})


# --- Generation & drawing ----------------------------------------------------

func _pick_block(x: int, y: int, rng: RandomNumberGenerator) -> int:
	if x == 0 or x == width - 1 or y == depth - 1:
		return Block.BEDROCK
	if y < 0:
		return -1
	if y == 0:
		return Block.GRASS
	var stone_chance := clampf((y - 4) / 80.0, 0.0, 0.55)
	var roll := rng.randf()
	if roll < stone_chance:
		return Block.STONE
	if y > 2 and roll < stone_chance + 0.2:
		return Block.CLAY
	return Block.DIRT


func _draw_background() -> void:
	_background.draw_rect(Rect2(Vector2.ZERO, Vector2(width, depth) * BLOCK_SIZE), BACKGROUND_COLOR)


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
		for i in 14:
			var p := Vector2i(rng.randi_range(8, BLOCK_SIZE - 14), rng.randi_range(8, BLOCK_SIZE - 14))
			var speck := base.darkened(0.15) if i % 2 == 0 else base.lightened(0.12)
			image.fill_rect(Rect2i(ox + p.x, p.y, 6, 6), speck)
		if block == Block.GRASS:
			var green: Color = BLOCK_DATA[Block.GRASS].color
			image.fill_rect(Rect2i(ox, 0, BLOCK_SIZE, 22), green)
			image.fill_rect(Rect2i(ox, 22, BLOCK_SIZE, 4), green.darkened(0.3))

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
