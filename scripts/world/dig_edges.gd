class_name DigEdges
extends Node2D
## Transparent layer between the terrain and the car: chunky dirt lips along
## every exposed block face (dug tunnels, caves, the worm's tunnel), so digging
## reads as carving through earth rather than removing grid squares.
## Terrain tiles are untouched. One draw node per terrain chunk; a changed
## cell only redraws the chunk(s) it and its neighbours belong to.
## Lip shapes come from a hash of world coordinates, so lips of neighbouring
## cells join without seams and never repeat on a grid.

## Lip width along a face is sampled in steps of this many pixels (chunkiness).
const STEP := 10.0
## Lip depth into the open cell (px): MIN_DEPTH + up to DEPTH_VARIATION.
const MIN_DEPTH := 12.0
const DEPTH_VARIATION := 18.0
## Depth is snapped to this many pixels for a pixel-art look.
const SNAP := 4.0
## How far the lip reaches back over the solid block, hiding the grid line.
const INSET := 6.0

## Mostly transparent: the layer should only hint at carved earth.
## Close to the tunnel background (biome background_color) and faint,
## so the shape reads but the layer never draws attention.
const SHADOW := Color(0.1, 0.05, 0.03, 0.18)
const DIRT := Color(0.32, 0.19, 0.1, 0.22)
const DIRT_LIGHT := Color(0.4, 0.24, 0.13, 0.15)
const HIGHLIGHT := Color(0.7, 0.42, 0.2, 0.18)

enum Face { FLOOR, CEILING, LEFT_WALL, RIGHT_WALL }

var _terrain: Terrain
var _chunks: Dictionary = {}  # Vector2i chunk coord -> Node2D


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	for node: Node2D in _chunks.values():
		node.queue_free()
	_chunks.clear()
	if not terrain.cell_changed.is_connected(_on_cell_changed):
		terrain.cell_changed.connect(_on_cell_changed)
		terrain.rows_generated.connect(_on_rows_generated)
		terrain.rows_pruned.connect(_on_rows_pruned)
	_on_rows_generated(terrain.generated_to())


func _on_rows_generated(_up_to_row: int) -> void:
	var chunks_x := _terrain.width / Terrain.CHUNK_SIZE
	var from := floori(_terrain.pruned_to() / float(Terrain.CHUNK_SIZE))
	var to := floori(_terrain.generated_to() / float(Terrain.CHUNK_SIZE))
	for cy in range(from, to):
		for cx in chunks_x:
			var coord := Vector2i(cx, cy)
			if not _chunks.has(coord):
				_add_chunk(coord)
				# The band above gains neighbours along its bottom edge.
				_redraw(coord + Vector2i.UP)


func _on_rows_pruned(to_row: int) -> void:
	for coord: Vector2i in _chunks.keys():
		if (coord.y + 1) * Terrain.CHUNK_SIZE <= to_row:
			_chunks[coord].queue_free()
			_chunks.erase(coord)


func _on_cell_changed(cell: Vector2i) -> void:
	var dirty := {}
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		dirty[_chunk_of(cell + offset)] = true
	for coord: Vector2i in dirty:
		_redraw(coord)


func _chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(Terrain.CHUNK_SIZE)), floori(cell.y / float(Terrain.CHUNK_SIZE)))


func _redraw(coord: Vector2i) -> void:
	if _chunks.has(coord):
		_chunks[coord].queue_redraw()


func _add_chunk(coord: Vector2i) -> void:
	var node := Node2D.new()
	node.name = "Chunk_%d_%d" % [coord.x, coord.y]
	node.draw.connect(_draw_chunk.bind(node, coord))
	add_child(node)
	_chunks[coord] = node


func _draw_chunk(node: Node2D, coord: Vector2i) -> void:
	var origin := coord * Terrain.CHUNK_SIZE
	var top := maxi(origin.y, _terrain.pruned_to())
	var bottom := mini(origin.y + Terrain.CHUNK_SIZE, _terrain.generated_to())
	for y in range(top, bottom):
		for x in range(origin.x, origin.x + Terrain.CHUNK_SIZE):
			var cell := Vector2i(x, y)
			if _terrain.has_block(cell):
				continue
			if _solid(cell + Vector2i.DOWN):
				_draw_lip(node, cell, Face.FLOOR)
			if _solid(cell + Vector2i.UP):
				_draw_lip(node, cell, Face.CEILING)
			if _solid(cell + Vector2i.LEFT):
				_draw_lip(node, cell, Face.LEFT_WALL)
			if _solid(cell + Vector2i.RIGHT):
				_draw_lip(node, cell, Face.RIGHT_WALL)


func _solid(cell: Vector2i) -> bool:
	return cell.y >= _terrain.pruned_to() and cell.y < _terrain.generated_to() and _terrain.has_block(cell)


## One stepped lip along the face of the open `cell` that touches a solid block.
func _draw_lip(node: Node2D, cell: Vector2i, face: Face) -> void:
	var size := float(Terrain.BLOCK_SIZE)
	var corner := to_local(_terrain.cell_center(cell)) - Vector2.ONE * size / 2.0
	var origin: Vector2  # where the face starts
	var along: Vector2   # direction along the face
	var into: Vector2    # direction into the open cell
	match face:
		Face.FLOOR:
			origin = corner + Vector2(0, size)
			along = Vector2.RIGHT
			into = Vector2.UP
		Face.CEILING:
			origin = corner
			along = Vector2.RIGHT
			into = Vector2.DOWN
		Face.LEFT_WALL:
			origin = corner
			along = Vector2.DOWN
			into = Vector2.RIGHT
		_:
			origin = corner + Vector2(size, 0)
			along = Vector2.DOWN
			into = Vector2.LEFT
	# World-space key of this face line and of the first sample along it, so
	# the same line continues seamlessly into the next cell.
	var line := cell.y + 1 if face == Face.FLOOR else cell.y if face == Face.CEILING \
			else cell.x if face == Face.LEFT_WALL else cell.x + 1
	var start := (cell.x if along == Vector2.RIGHT else cell.y) * int(size / STEP)
	var steps := int(size / STEP)

	var depths := PackedFloat32Array()
	for i in steps:
		var n := _noise(face, line, start + i)
		depths.append(snappedf(MIN_DEPTH + DEPTH_VARIATION * n, SNAP))

	# The lip is one rect per step: from INSET over the solid block to its
	# depth into the open cell (a rim of shadow, then the dirt surface).
	for i in steps:
		var a := origin + along * STEP * i - into * INSET
		var b := origin + along * STEP * (i + 1)
		node.draw_rect(_rect(a, b + into * depths[i]), SHADOW)
		node.draw_rect(_rect(a, b + into * maxf(0.0, depths[i] - 5.0)), DIRT)

	# Sparse lighter clods and, on floors and ceilings, a warm rim highlight.
	for i in steps:
		var n := _noise(face, line + 7919, start + i)
		if n > 0.8:
			var at := origin + along * (STEP * i + 2.0) + into * maxf(0.0, depths[i] - 12.0)
			node.draw_rect(Rect2(at - Vector2.ONE * 2.0, Vector2.ONE * 6.0), DIRT_LIGHT)
	if face == Face.FLOOR or face == Face.CEILING:
		var glow := HIGHLIGHT if face == Face.FLOOR else Color(HIGHLIGHT, 0.08)
		for i in steps:
			if _noise(face, line + 104729, start + i) < 0.25:
				continue  # broken highlight, not a ruler line
			var d := depths[i] - 6.0
			node.draw_line(origin + along * STEP * i + into * d, origin + along * STEP * (i + 1) + into * d, glow, 2.0)


## Axis-aligned rect between two opposite corners, in any order.
static func _rect(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(a.min(b), (b - a).abs())


## Stable 0..1 value for a face line and a sample index along it.
static func _noise(face: int, line: int, index: int) -> float:
	return float(absi(hash([face, line, index])) % 10007) / 10006.0
