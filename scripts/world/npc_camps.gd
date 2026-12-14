class_name NpcCamps
extends Node2D
## Base for the NPCs that stand in one tile of a small cave (Terrain.npc_cell
## of `kind`): draws every camp in view, tracks which have been visited
## (mark_used) and which are gone (leave: they vanish in a puff of dust once
## you step out after a visit). The worm biting into a camp sends its NPC off.
## Subclasses set `kind` and draw a camp in _draw_camp.

const W := preload("res://scripts/ui/wasteland.gd")

var kind: StringName
var _terrain: Terrain
## NPC tile -> true: used up (gift taken, wheel spun, game played; twice
## with the Encore Horn relic, see mark_used).
var _used: Dictionary = {}
## NPC tile -> times used so far.
var _uses: Dictionary = {}
## NPC tile -> true: gone (left after the visit or eaten).
var _gone: Dictionary = {}
var _time := 0.0


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	terrain.block_broken.connect(_on_block_broken)


## Whether the NPC at `cell` is there and not visited yet.
func is_open(cell: Vector2i) -> bool:
	return cell != Terrain.NO_CELL and not _used.has(cell) and not _gone.has(cell)


func is_used(cell: Vector2i) -> bool:
	return _used.has(cell)


func is_gone(cell: Vector2i) -> bool:
	return _gone.has(cell)


## Counts a use of the NPC at `cell`; after `allowed` uses it's used up (and
## leaves once you step out).
func mark_used(cell: Vector2i, allowed := 1) -> void:
	_uses[cell] = _uses.get(cell, 0) + 1
	if _uses[cell] >= allowed:
		_used[cell] = true


## Times the NPC at `cell` has been used.
func uses(cell: Vector2i) -> int:
	return _uses.get(cell, 0)


## The NPC and its camp vanish in a puff of dust.
func leave(cell: Vector2i) -> void:
	if cell == Terrain.NO_CELL or _gone.has(cell):
		return
	_gone[cell] = true
	var center := _terrain.cell_center(cell)
	Fx.burst(self, center, Terrain.BLOCK_SIZE * 1.4, Color(0.6, 0.52, 0.42), 0.6)
	Fx.burst(self, center + Vector2(0, -20), Terrain.BLOCK_SIZE * 0.6, _accent(), 0.4)


## Colour of the second puff when leaving.
func _accent() -> Color:
	return W.SAND


func _on_block_broken(cell: Vector2i, _block: int, source: StringName, _direction: Vector2i) -> void:
	# Its floor gone from under it (any source), or the worm biting into the camp.
	var above := _terrain.npc_cell(Terrain.chunk_of(cell + Vector2i.UP), kind)
	if above == cell + Vector2i.UP:
		leave(above)
	if source == &"worm":
		var npc := _terrain.npc_cell(Terrain.chunk_of(cell), kind)
		if npc != Terrain.NO_CELL and absi(cell.x - npc.x) <= Terrain.CAVE_MAX_SIDE + 1 and absi(cell.y - npc.y) <= 3:
			leave(npc)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _terrain == null:
		return
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var b := float(Terrain.BLOCK_SIZE)
	var from := Terrain.chunk_of(_terrain.cell_at(view.position - Vector2.ONE * b))
	var to := Terrain.chunk_of(_terrain.cell_at(view.end + Vector2.ONE * b))
	for cy in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			var chunk := Vector2i(cx, cy)
			if not _terrain.is_chunk_generated(chunk):
				continue
			var npc := _terrain.npc_cell(chunk, kind)
			if npc != Terrain.NO_CELL and not _gone.has(npc) and _shown():
				var at := to_local(_terrain.cell_center(npc)) + Vector2(0, b / 2.0)
				var t := _time + float(npc.x * 13 + npc.y * 7) * 0.53
				CampFx.glow(self, at + Vector2(0, -40), _accent(), t)
				CampFx.motes(self, at + Vector2(0, -40), _accent(), t)
				var cave := _terrain.npc_cave(chunk, kind)
				CampFx.roof_junk(self, npc, cave, to_local(_terrain.cell_center(npc)), t, _accent())
				_draw_camp(npc, cave)
				_draw_flair(npc, at, _roof_y(npc, cave), t)
				if is_open(npc):
					CampFx.arrow(self, at + Vector2(0, -_head_height() - 6.0), _accent(), t)
				CampFx.shout(self, at + Vector2(0, -_head_height() - (34.0 if is_open(npc) else 8.0)), _shouts(), t, _accent())


func _draw_camp(_npc: Vector2i, _cave: Array[Vector2i]) -> void:
	pass


## The camp's signature effect (CampFx), drawn over it: `floor` is the
## NPC's feet, `roof` the local y of the cave roof above him.
func _draw_flair(_npc: Vector2i, _floor: Vector2, _roof: float, _t: float) -> void:
	pass


## Local y of the cave roof over the NPC's column.
func _roof_y(npc: Vector2i, cave: Array[Vector2i]) -> float:
	var top := npc.y
	for c in cave:
		if c.x == npc.x:
			top = mini(top, c.y)
	return to_local(_terrain.cell_center(Vector2i(npc.x, top))).y - Terrain.BLOCK_SIZE / 2.0


## Lines the NPC shouts now and then (CampFx.shout).
func _shouts() -> Array[String]:
	return []


## Height over the floor of the top of the NPC's head (arrow and bubble sit above).
func _head_height() -> float:
	return 80.0


## Whether camps of this kind are drawn at all.
func _shown() -> bool:
	return true


## Shared floor junk this kind of camp mixes in with its own props
## (CampJunk.Floor values).
func _junk() -> Array:
	return []


## The camp's prop list with its junk mixed in (as -1 - CampJunk.Floor
## value), shuffled for this camp (`first` always nearest the NPC).
func _props_for(npc: Vector2i, props: Array, first := -1) -> Array:
	for j: int in _junk():
		props.append(-1 - j)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(npc)
	for i in range(props.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = props[i]
		props[i] = props[j]
		props[j] = swap
	if first >= 0:
		props.erase(first)
		props.push_front(first)
	return props


## Calls draw_prop(prop, base, height, t) for every cave column but the NPC's,
## nearest first, cycling through `props` (shared junk, below 0, is drawn by
## CampJunk).
func _draw_props(npc: Vector2i, cave: Array[Vector2i], props: Array, t: float, draw_prop: Callable) -> void:
	var b := float(Terrain.BLOCK_SIZE)
	var center := to_local(_terrain.cell_center(npc))
	var floor_y := center.y + b / 2.0
	var columns := Terrain.cave_columns(cave)
	columns.sort_custom(func(a: int, c: int) -> bool: return absi(a - npc.x) < absi(c - npc.x))
	var k := 0
	for x in columns:
		if x == npc.x:
			continue
		var height := cave.filter(func(c: Vector2i) -> bool: return c.x == x).size()
		var prop: int = props[k % props.size()]
		var base := Vector2(center.x + (x - npc.x) * b, floor_y)
		if prop < 0:
			CampJunk.ground(self, -1 - prop, base, height, t + k * 1.3, _accent())
		else:
			draw_prop.call(prop, base, height, t + k * 1.3)
		k += 1
