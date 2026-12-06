class_name Fog
extends Node2D
## Fog of war over the world. The car sees `vision` blocks around it (player
## stat; Headlights in the shop add more). Ground it has never seen is dark;
## ground it has seen stays dimmed, so old tunnels and caves remain visible.
##
## Drawn by fog.gdshader as one rect over the camera's view: the vision circle
## is computed per pixel (smooth edge). What has been seen is kept at SUB
## texels per block, marked from the car's exact position, and sampled with
## linear filtering, so the edge of explored ground is a soft, round outline
## rather than a staircase of blocks.

const SHADER := preload("res://scripts/world/fog.gdshader")
## Darkness of ground never seen.
const UNSEEN := 0.95
## Darkness of ground seen before but out of sight now.
const SEEN := 0.55
## Blocks over which vision fades out at its edge.
const EDGE := 1.5
const COLOR := Color(0.03, 0.02, 0.015)
## Seen-map texels per block (each way).
const SUB := 4
## The car marks ground as seen this far in from the vision edge (blocks),
## i.e. what was clearly visible.
const SEEN_INSET := 0.5
## Width of the anti-aliased edge of each seen circle, in texels.
const SEEN_SOFT := 2.0
## The car re-marks what it sees after moving this far (world px).
const REVEAL_STEP := 8.0
## Extra blocks of seen map kept around the view.
const MAP_MARGIN := 2

## False hides the fog (cheat).
var enabled := true:
	set(value):
		enabled = value
		visible = value

var _terrain: Terrain
var _player: Player
## Seen texels: texel row -> PackedByteArray (one byte per texel column,
## 0 = never seen, 255 = seen; in between on the soft edge).
var _rows: Dictionary = {}
var _last_reveal := Vector2.INF
var _last_vision := -1.0
var _material := ShaderMaterial.new()
var _map_texture: ImageTexture
var _map_size := Vector2i.ZERO
var _map_rect := Rect2i()  # in texels
var _map_dirty := true


func _ready() -> void:
	_material.shader = SHADER
	material = _material
	# The project filters textures as nearest (pixel art); the seen map must blend.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_material.set_shader_parameter(&"unseen_dark", UNSEEN)
	_material.set_shader_parameter(&"seen_dark", SEEN)
	_material.set_shader_parameter(&"fog_color", COLOR)
	_material.set_shader_parameter(&"texel_size", float(Terrain.BLOCK_SIZE) / SUB)


func setup(terrain: Terrain, player: Player) -> void:
	_terrain = terrain
	_player = player
	_rows.clear()
	_last_reveal = Vector2.INF
	_map_dirty = true
	if not terrain.rows_pruned.is_connected(_on_rows_pruned):
		terrain.rows_pruned.connect(_on_rows_pruned)
	_reveal()


## Vision radius in blocks.
func vision() -> float:
	return _player.stats.get_value(&"vision") if _player else 0.0


## True if the centre of `cell` has been seen.
func is_seen(cell: Vector2i) -> bool:
	var texel := cell * SUB + Vector2i.ONE * (SUB / 2)
	var row: PackedByteArray = _rows.get(texel.y, PackedByteArray())
	return texel.x >= 0 and texel.x < row.size() and row[texel.x] >= 128


## Darkness (0 = clear, 1 = black) at the centre of a cell, as the shader draws it.
func darkness_at(cell: Vector2i) -> float:
	var dist := _terrain.cell_center(cell).distance_to(_player.global_position) / Terrain.BLOCK_SIZE
	var r := vision()
	return (SEEN if is_seen(cell) else UNSEEN) * smoothstep(r - EDGE, r, dist)


func _process(_delta: float) -> void:
	refresh()


## Brings the fog up to date with the car and the camera now (called every
## frame; the game also calls it once when the run starts, so the very first
## frame is already fogged).
func refresh() -> void:
	if _player == null:
		return
	_reveal()
	if not enabled:
		return
	var view := _view_texels()
	if _map_dirty or not _map_rect.encloses(view):
		_rebuild_map(view.grow(MAP_MARGIN * SUB))
	_material.set_shader_parameter(&"eye", _player.global_position)
	_material.set_shader_parameter(&"radius", vision() * Terrain.BLOCK_SIZE)
	_material.set_shader_parameter(&"edge", EDGE * Terrain.BLOCK_SIZE)
	queue_redraw()


## World position of the top-left corner of texel (0, 0).
func _origin() -> Vector2:
	return _terrain.cell_center(Vector2i.ZERO) - Vector2.ONE * Terrain.BLOCK_SIZE / 2.0


## Marks every texel within sight as seen, whenever the car has moved a bit
## or its vision changed. Texels on the circle's rim get partial (anti-aliased)
## values, so the filtered outline is round instead of stair-stepped.
func _reveal() -> void:
	var eye := _player.global_position
	var r := vision()
	if eye.distance_to(_last_reveal) < REVEAL_STEP and r == _last_vision:
		return
	_last_reveal = eye
	_last_vision = r
	var t := float(Terrain.BLOCK_SIZE) / SUB
	var reach := maxf(0.0, r - SEEN_INSET) * Terrain.BLOCK_SIZE / t  # in texels
	var outer := reach + SEEN_SOFT / 2.0
	var local := (eye - _origin()) / t - Vector2(0.5, 0.5)  # in texel-centre coordinates
	var columns := _terrain.width * SUB
	for ty in range(ceili(local.y - outer), floori(local.y + outer) + 1):
		var dy := ty - local.y
		var half := sqrt(maxf(0.0, outer * outer - dy * dy))
		var from := maxi(0, ceili(local.x - half))
		var to := mini(columns - 1, floori(local.x + half))
		if from > to:
			continue
		var row: PackedByteArray = _rows.get(ty, PackedByteArray())
		if row.is_empty():
			row.resize(columns)
		for tx in range(from, to + 1):
			var d := Vector2(tx - local.x, dy).length()
			var value := roundi(clampf((reach - d) / SEEN_SOFT + 0.5, 0.0, 1.0) * 255.0)
			if value > row[tx]:
				row[tx] = value
		_rows[ty] = row
	_map_dirty = true


func _on_rows_pruned(to_row: int) -> void:
	for ty: int in _rows.keys():
		if ty < to_row * SUB:
			_rows.erase(ty)
	_map_dirty = true


## Texels covering the camera's view.
func _view_texels() -> Rect2i:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var t := float(Terrain.BLOCK_SIZE) / SUB
	var top_left := Vector2i(((view.position - _origin()) / t).floor())
	var bottom_right := Vector2i(((view.end - _origin()) / t).ceil())
	return Rect2i(top_left, bottom_right - top_left)


## Copies the seen texels of `rect` into the shader's seen map.
func _rebuild_map(rect: Rect2i) -> void:
	_map_dirty = false
	_map_rect = rect
	var columns := _terrain.width * SUB
	var blank := PackedByteArray()
	blank.resize(rect.size.x)
	# Part of each map row that lies inside the world's columns.
	var from := clampi(rect.position.x, 0, columns)
	var to := clampi(rect.end.x, 0, columns)
	var left := blank.slice(0, from - rect.position.x)
	var right := blank.slice(0, rect.end.x - to)
	var data := PackedByteArray()
	for j in rect.size.y:
		var row: PackedByteArray = _rows.get(rect.position.y + j, PackedByteArray())
		if row.is_empty() or from >= to:
			data.append_array(blank)
		else:
			data.append_array(left)
			data.append_array(row.slice(from, to))
			data.append_array(right)
	var image := Image.create_from_data(rect.size.x, rect.size.y, false, Image.FORMAT_L8, data)
	if _map_texture == null or _map_size != rect.size:
		_map_texture = ImageTexture.create_from_image(image)
		_map_size = rect.size
		_material.set_shader_parameter(&"seen_map", _map_texture)
	else:
		_map_texture.update(image)
	var t := float(Terrain.BLOCK_SIZE) / SUB
	_material.set_shader_parameter(&"map_origin", _origin() + Vector2(rect.position) * t)
	_material.set_shader_parameter(&"map_texels", Vector2(rect.size))


func _draw() -> void:
	if _player == null or not enabled:
		return
	var t := float(Terrain.BLOCK_SIZE) / SUB
	draw_rect(Rect2(to_local(_origin() + Vector2(_map_rect.position) * t), Vector2(_map_rect.size) * t), Color.WHITE)
