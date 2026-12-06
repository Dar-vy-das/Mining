class_name Fog
extends Node2D
## Fog of war over the world. The car sees `vision` blocks around it (player
## stat; Headlights in the shop add more). Ground it has never seen is dark;
## ground it has seen stays dimmed, so old tunnels and caves remain visible.
## The edge of vision fades over EDGE blocks.
##
## Drawn as one quad per cell in view, with a darkness value per grid corner
## so the fade is smooth (vertex colours interpolate across each cell).

## Darkness of ground never seen.
const UNSEEN := 0.96
## Darkness of ground seen before but out of sight now.
const SEEN := 0.6
## Blocks over which vision fades out at its edge.
const EDGE := 1.2
const COLOR := Color(0.02, 0.015, 0.01)

## False hides the fog (cheat).
var enabled := true:
	set(value):
		enabled = value
		visible = value

var _terrain: Terrain
var _player: Player
## Cells seen so far: Vector2i -> true.
var _seen: Dictionary = {}
var _last_cell := Vector2i(1 << 30, 1 << 30)
var _last_vision := -1.0


func setup(terrain: Terrain, player: Player) -> void:
	_terrain = terrain
	_player = player
	_seen.clear()
	_last_cell = Vector2i(1 << 30, 1 << 30)
	if not terrain.rows_pruned.is_connected(_on_rows_pruned):
		terrain.rows_pruned.connect(_on_rows_pruned)
	_reveal()


## Vision radius in blocks.
func vision() -> float:
	return _player.stats.get_value(&"vision") if _player else 0.0


func is_seen(cell: Vector2i) -> bool:
	return _seen.has(cell)


## Darkness (0 = clear, 1 = black) at the centre of a cell.
func darkness_at(cell: Vector2i) -> float:
	return _darkness(_terrain.cell_center(cell), [cell])


func _process(_delta: float) -> void:
	if _player == null:
		return
	_reveal()
	if enabled:
		queue_redraw()


## Marks every cell within vision as seen (when the car changes cell or
## its vision grows).
func _reveal() -> void:
	var cell := _terrain.cell_at(_player.global_position)
	var r := vision()
	if cell == _last_cell and r == _last_vision:
		return
	_last_cell = cell
	_last_vision = r
	var reach := ceili(r)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			if Vector2(dx, dy).length() <= r:
				_seen[cell + Vector2i(dx, dy)] = true


func _on_rows_pruned(to_row: int) -> void:
	for cell: Vector2i in _seen.keys():
		if cell.y < to_row:
			_seen.erase(cell)


## Darkness at a world point; `cells` are the cells touching it (seen if any is).
func _darkness(at: Vector2, cells: Array) -> float:
	var dist := at.distance_to(_player.global_position) / Terrain.BLOCK_SIZE
	var r := vision()
	var out := smoothstep(r - EDGE, r, dist)
	if out <= 0.0:
		return 0.0
	for cell: Vector2i in cells:
		if _seen.has(cell):
			return SEEN * out
	return UNSEEN * out


func _draw() -> void:
	if _player == null or not enabled:
		return
	# Cells covering the camera's view (plus one around it).
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var top_left := _terrain.cell_at(view.position) - Vector2i.ONE
	var bottom_right := _terrain.cell_at(view.end) + Vector2i.ONE
	var cols := bottom_right.x - top_left.x + 1
	var rows := bottom_right.y - top_left.y + 1
	var b := float(Terrain.BLOCK_SIZE)
	var origin := to_local(_terrain.cell_center(top_left)) - Vector2.ONE * b / 2.0
	# Darkness at every grid corner; corner (i, j) is the top-left of cell top_left + (i, j).
	var corners := PackedFloat32Array()
	corners.resize((cols + 1) * (rows + 1))
	for j in rows + 1:
		for i in cols + 1:
			var c := top_left + Vector2i(i, j)
			var world := to_global(origin + Vector2(i, j) * b)
			corners[j * (cols + 1) + i] = _darkness(world,
					[c, c + Vector2i(-1, 0), c + Vector2i(0, -1), c + Vector2i(-1, -1)])
	for j in rows:
		for i in cols:
			var a0 := corners[j * (cols + 1) + i]
			var a1 := corners[j * (cols + 1) + i + 1]
			var a2 := corners[(j + 1) * (cols + 1) + i + 1]
			var a3 := corners[(j + 1) * (cols + 1) + i]
			if a0 + a1 + a2 + a3 < 0.01:
				continue
			var p := origin + Vector2(i, j) * b
			if a0 == a1 and a1 == a2 and a2 == a3:
				draw_rect(Rect2(p, Vector2(b, b)), Color(COLOR, a0))
				continue
			draw_polygon(
				PackedVector2Array([p, p + Vector2(b, 0), p + Vector2(b, b), p + Vector2(0, b)]),
				PackedColorArray([Color(COLOR, a0), Color(COLOR, a1), Color(COLOR, a2), Color(COLOR, a3)]))
