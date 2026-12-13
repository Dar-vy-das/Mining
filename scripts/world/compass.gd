class_name Compass
extends Node2D
## Arrows around the car pointing at things, from car parts. No range limit,
## but only things at or below the car's row count (you dig down, so nothing
## points back up):
## - Trader's Compass (shop_compass): the nearest seller (pink).
## - Relic Dowser (relic_compass): the nearest relic block (its rarity colour).
## - Gold Sniffer (gold_finder): the nearest gold ore block generated so far (gold).
## - Gas Radar (station_radar, fuel machines): the nearest open gas station
##   within that many blocks (orange).
## - Gold Spotter (gold_spotter, machines without fuel): while flying, gold ore
##   within that many blocks glows through the rock.
## Targets are looked up every RETARGET seconds; an arrow hides once its
## target is next to the car.

const RETARGET := 0.2
## Arrow distance from the car's centre, and its size.
const RING := 78.0
const SIZE := 16.0
## Closer than this (px) and the arrow hides: you're there.
const ARRIVED := Terrain.BLOCK_SIZE * 1.2
const SHOP_COLOR := Color(1.0, 0.3, 0.65)
const GOLD_COLOR := Color(1.0, 0.82, 0.2)
const STATION_COLOR := Color(1.0, 0.45, 0.1)

var _terrain: Terrain
var _player: Player
var _artifacts: ArtifactManager
## Gas stations, for the Gas Radar (set by Game; null: no radar).
var stations: GasStations
var _timer := 0.0
var _time := 0.0
## [{at: world position, color}] the arrows point at.
var _targets: Array[Dictionary] = []


func setup(terrain: Terrain, player: Player, artifacts: ArtifactManager) -> void:
	_terrain = terrain
	_player = player
	_artifacts = artifacts


## Where each arrow points now: {"shop" / "relic" / "gold" / "station": world position}.
func targets() -> Dictionary:
	_retarget()
	var result := {}
	for target in _targets:
		result[target.kind] = target.at
	return result


func _process(delta: float) -> void:
	if _player == null:
		return
	_time += delta
	_timer -= delta
	if _timer <= 0.0:
		_timer = RETARGET
		_retarget()
	queue_redraw()


func _retarget() -> void:
	_targets.clear()
	var stats := _player.stats
	var cell := _terrain.cell_at(_player.global_position)
	if stats.get_value(&"shop_compass") > 0.0:
		var shop := _terrain.nearest_shop(cell)
		if shop.has_area():
			_targets.append({"kind": "shop", "at": _terrain.cell_center(shop.position), "color": SHOP_COLOR})
	if stats.get_value(&"relic_compass") > 0.0:
		var best := Vector2i.ZERO
		var best_distance := INF
		var color := Color.WHITE
		for relic: Vector2i in _artifacts.blocks:
			if relic.y < cell.y:
				continue
			var distance := Vector2(relic - cell).length()
			if distance < best_distance:
				best_distance = distance
				best = relic
				var data: ArtifactData = _artifacts.blocks[relic]
				color = data.rarity_color() if data else Color(1, 0.8, 0.3)
		if best_distance < INF:
			_targets.append({"kind": "relic", "at": _terrain.cell_center(best), "color": color})
	if stats.get_value(&"gold_finder") > 0.0:
		var gold := _terrain.nearest_block_below(cell, Terrain.Block.GOLD)
		if gold != Terrain.NO_CELL:
			_targets.append({"kind": "gold", "at": _terrain.cell_center(gold), "color": GOLD_COLOR})
	var station := nearest_station(cell, int(stats.get_value(&"station_radar")))
	if station != Terrain.NO_CELL:
		_targets.append({"kind": "station", "at": _terrain.cell_center(station), "color": STATION_COLOR})


## Gas Radar: the nearest gas station still open, at or below `cell`'s row
## and within `reach` blocks, or NO_CELL.
func nearest_station(cell: Vector2i, reach: int) -> Vector2i:
	if reach <= 0 or stations == null or not stations.enabled:
		return Terrain.NO_CELL
	var best := Terrain.NO_CELL
	var best_distance := INF
	var from := Terrain.chunk_of(cell - Vector2i(reach, 0))
	var to := Terrain.chunk_of(cell + Vector2i(reach, reach))
	for cy in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			var npc := _terrain.npc_cell(Vector2i(cx, cy), &"station")
			if npc == Terrain.NO_CELL or npc.y < cell.y or not stations.is_open(npc):
				continue
			var distance := Vector2(npc - cell).length()
			if distance <= reach and distance < best_distance:
				best_distance = distance
				best = npc
	return best


## Gold Spotter: gold ore cells within gold_spotter blocks, while flying.
func spotted_gold() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var reach := int(_player.stats.get_value(&"gold_spotter"))
	if reach <= 0 or not _player.is_flying():
		return cells
	var center := _terrain.cell_at(_player.global_position)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := center + Vector2i(dx, dy)
			if _terrain.get_block(cell) == Terrain.Block.GOLD:
				cells.append(cell)
	return cells


func _draw() -> void:
	if _player == null or _player.is_dead:
		return
	var glow := 0.5 + 0.5 * sin(_time * 5.0)
	for cell in spotted_gold():
		var rect := Rect2(to_local(_terrain.cell_center(cell)) - Vector2.ONE * Terrain.BLOCK_SIZE / 2.0, Vector2.ONE * Terrain.BLOCK_SIZE)
		draw_rect(rect.grow(4.0 * glow), Color(GOLD_COLOR, 0.25 + 0.2 * glow))
		draw_rect(rect, GOLD_COLOR, false, 3.0)
	var car := to_local(_player.global_position)
	for target in _targets:
		var to: Vector2 = to_local(target.at) - car
		if to.length() < ARRIVED:
			continue
		var dir := to.normalized()
		var bob := sin(_time * 6.0) * 4.0
		var tip := car + dir * (RING + SIZE + bob)
		var side := dir.orthogonal() * SIZE * 0.7
		var back := tip - dir * SIZE * 1.6
		var points := PackedVector2Array([tip, back + side, back + dir * SIZE * 0.5, back - side])
		var outline := PackedVector2Array()
		for p in points:
			outline.append(p + (p - (tip + back) / 2.0).normalized() * 3.0)
		draw_colored_polygon(outline, Color(0.05, 0.03, 0.02, 0.85))
		draw_colored_polygon(points, target.color)
