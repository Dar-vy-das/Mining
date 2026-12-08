class_name Compass
extends Node2D
## Arrows around the car pointing at things, from car parts:
## - Trader's Compass (shop_compass): the nearest shop cave (pink).
## - Relic Dowser (relic_compass): the nearest relic block (its rarity colour).
## - Gold Sniffer (gold_finder = range in blocks): the nearest gold ore block
##   within range (gold).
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

var _terrain: Terrain
var _player: Player
var _artifacts: ArtifactManager
var _timer := 0.0
var _time := 0.0
## [{at: world position, color}] the arrows point at.
var _targets: Array[Dictionary] = []


func setup(terrain: Terrain, player: Player, artifacts: ArtifactManager) -> void:
	_terrain = terrain
	_player = player
	_artifacts = artifacts


## Where each arrow points now: {"shop" / "relic" / "gold": world position}.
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
			var floor_cell := Vector2i(shop.position.x + Terrain.SHOP_HALF_WIDTH, shop.end.y - 1)
			_targets.append({"kind": "shop", "at": _terrain.cell_center(floor_cell), "color": SHOP_COLOR})
	if stats.get_value(&"relic_compass") > 0.0:
		var best := Vector2i.ZERO
		var best_distance := INF
		var color := Color.WHITE
		for relic: Vector2i in _artifacts.blocks:
			var distance := Vector2(relic - cell).length()
			if distance < best_distance:
				best_distance = distance
				best = relic
				var data: ArtifactData = _artifacts.blocks[relic]
				color = data.rarity_color() if data else Color(1, 0.8, 0.3)
		if best_distance < INF:
			_targets.append({"kind": "relic", "at": _terrain.cell_center(best), "color": color})
	var reach := int(stats.get_value(&"gold_finder"))
	if reach > 0:
		var best := Vector2i.ZERO
		var best_distance := INF
		for y in range(cell.y - reach, cell.y + reach + 1):
			for x in range(cell.x - reach, cell.x + reach + 1):
				var probe := Vector2i(x, y)
				if _terrain.get_block(probe) == Terrain.Block.GOLD:
					var distance := Vector2(probe - cell).length()
					if distance <= reach and distance < best_distance:
						best_distance = distance
						best = probe
		if best_distance < INF:
			_targets.append({"kind": "gold", "at": _terrain.cell_center(best), "color": GOLD_COLOR})


func _draw() -> void:
	if _player == null or _player.is_dead:
		return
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
