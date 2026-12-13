class_name ArtifactManager
extends Node
## The artifacts of a run: owned ones, and which artifact each artifact block
## in the world holds. A block gets its artifact as soon as it exists (chunk
## generated or block placed), so the world can draw it; digging it grants
## exactly that one. Each artifact is owned at most once per run:
## - a block rolls among all artifacts not owned yet (weighted by rarity),
##   preferring ones no other block holds;
## - collecting one re-rolls every other block holding it;
## - once every artifact is owned, blocks are plain relics, sold for scrap.
## Blocks eaten by the worm or pruned give their artifact back to the pool.
## A dug artifact drops as a pickup (Drops.spawn_relic) and is `loose` until
## picked up: no other block may show it meanwhile; a lost one (eaten,
## pruned) goes back to the pool (release_loose).

signal found(data: ArtifactData)
## A block now holds `data` (null: a plain relic).
signal block_changed(cell: Vector2i, data: ArtifactData)
## A block is gone (dug, eaten or pruned).
signal block_removed(cell: Vector2i)

## Paid for a plain relic (no artifact left to find).
const SPARE_VALUE := 100

var owned: Array[ArtifactData] = []
## Artifact block cell -> ArtifactData (null for a plain relic).
var blocks: Dictionary = {}
## Dug artifacts lying as pickups, not owned yet.
var loose: Array[ArtifactData] = []
## Echo Idol: artifacts still to find that each bring another one (set when
## the idol is granted; the game spends them, see echo()).
var echo_left := 0

var _rng := RandomNumberGenerator.new()
var _player: Player
var _terrain: Terrain


## Call before the terrain generates, so every artifact block is seen.
func setup(player: Player, terrain: Terrain, run_seed: int) -> void:
	_player = player
	_terrain = terrain
	_rng.seed = hash([run_seed, &"artifacts"])
	terrain.chunk_generated.connect(_on_chunk_generated)
	terrain.cell_changed.connect(_on_cell_changed)
	terrain.rows_pruned.connect(_on_rows_pruned)


## Whether a ground artifact (not a Miner's gift) is owned.
func has(id: StringName) -> bool:
	return owned.any(func(data: ArtifactData) -> bool: return data.id == id and not data.gift)


## Artifacts not owned yet.
func available() -> Array[ArtifactData]:
	var result: Array[ArtifactData] = []
	for data in Artifacts.all():
		if not has(data.id) and not loose.has(data) and unlocked(data) and fits(data, _player):
			result.append(data)
	return result


## Whether an artifact belongs to the machine `player` drives: every machine's
## shared relics, plus that machine's own (ArtifactData.machine).
static func fits(data: ArtifactData, player: Player) -> bool:
	return data.machine == &"" or (player != null and player.machine != null and player.machine.id == data.machine)


## Every ground artifact `player`'s machine can find (owned or not).
static func for_machine(player: Player) -> Array[ArtifactData]:
	var result: Array[ArtifactData] = []
	for data in Artifacts.all():
		if fits(data, player):
			result.append(data)
	return result


## Whether an artifact can turn up yet: the part it needs (requires) is fitted.
static func unlocked(data: ArtifactData) -> bool:
	return data.requires == &"" or Run.upgrade_level(data.requires) > 0


## A random artifact not owned yet, or null when none is left. With
## `spread`, ones another block already holds are avoided while possible.
func roll(spread := false) -> ArtifactData:
	var candidates := available()
	if spread:
		var held := blocks.values()
		var free := candidates.filter(func(data: ArtifactData) -> bool: return not held.has(data))
		if not free.is_empty():
			candidates.assign(free)
	var weights := candidates.map(func(data: ArtifactData) -> float: return ArtifactData.RARITY_WEIGHT[data.rarity])
	var i := WeightedRandom.pick_index(weights, _rng)
	return candidates[i] if i != -1 else null


## A random artifact not owned yet of `rarity` or lower, or null.
func roll_at_most(rarity: ArtifactData.Rarity) -> ArtifactData:
	var candidates := available().filter(func(data: ArtifactData) -> bool: return data.rarity <= rarity)
	var weights := candidates.map(func(data: ArtifactData) -> float: return ArtifactData.RARITY_WEIGHT[data.rarity])
	var i := WeightedRandom.pick_index(weights, _rng)
	return candidates[i] if i != -1 else null


## Echo Idol: after `found` was found, spends one echo and grants another
## artifact of its rarity or lower. Returns it (null: no echo left, or
## nothing left to find).
func echo(found: ArtifactData) -> ArtifactData:
	if echo_left <= 0 or found.id == &"echo_idol":
		return null
	echo_left -= 1
	var extra := roll_at_most(found.rarity)
	if extra != null:
		grant(extra)
	return extra


## The artifact the block at cell holds (null: plain relic or no block).
func at(cell: Vector2i) -> ArtifactData:
	return blocks.get(cell)


## Removes the block's record and returns what it held (null: plain relic).
## The artifact is now loose (a pickup): other blocks showing it re-roll.
func take(cell: Vector2i) -> ArtifactData:
	var data: ArtifactData = blocks.get(cell)
	if blocks.erase(cell):
		block_removed.emit(cell)
	if data == null or has(data.id) or loose.has(data):
		return null
	loose.append(data)
	for other: Vector2i in blocks.keys():
		if blocks[other] == data:
			_assign(other)
	return data


## A loose artifact was lost before being picked up: back to the pool.
func release_loose(data: ArtifactData) -> void:
	loose.erase(data)


## Makes the artifact block at cell hold `data` (cheats): places the block if needed.
func place(cell: Vector2i, data: ArtifactData) -> void:
	_terrain.set_block(cell, Terrain.Block.ARTIFACT)
	blocks[cell] = data
	block_changed.emit(cell, data)


## Takes a Miner's gift: any number of the same can be owned.
func grant_gift(data: ArtifactData) -> void:
	data.serial = owned.size()
	owned.append(data)
	_player.stats.add_modifier(data.stat, data.add, data.mult, data.source())
	found.emit(data)
	Events.publish(&"artifact_found", {"id": data.id})
	Dev.print_line("Miner's gift: %s %s - %s" % [data.foil_name(), data.display_name, data.description])


## Gifts owned (Miner's artifacts), in the order taken.
func gifts() -> Array[ArtifactData]:
	var result: Array[ArtifactData] = []
	for data in owned:
		if data.gift:
			result.append(data)
	return result


func grant(data: ArtifactData) -> void:
	if data.gift:
		grant_gift(data)
		return
	loose.erase(data)
	if has(data.id):
		return
	owned.append(data)
	_player.stats.add_modifier(data.stat, data.add, data.mult, data.source())
	if data.id == &"echo_idol":
		echo_left = Artifacts.ECHO_FINDS
	# Nobody else can hold it now.
	for cell: Vector2i in blocks.keys():
		if blocks[cell] == data:
			_assign(cell)
	found.emit(data)
	Events.publish(&"artifact_found", {"id": data.id})
	Dev.print_line("Artifact: %s (%s) - %s" % [data.display_name, data.rarity_name(), data.description])


func _assign(cell: Vector2i) -> void:
	blocks[cell] = null  # don't count its old artifact as held
	blocks[cell] = roll(true)
	block_changed.emit(cell, blocks[cell])


func _on_chunk_generated(chunk: Vector2i) -> void:
	var cell := _terrain.artifact_cell(chunk)
	if cell != Terrain.NO_CELL and _terrain.get_block(cell) == Terrain.Block.ARTIFACT and not blocks.has(cell):
		_assign(cell)


func _on_cell_changed(cell: Vector2i) -> void:
	if _terrain.get_block(cell) == Terrain.Block.ARTIFACT:
		if not blocks.has(cell):
			_assign(cell)
	elif blocks.has(cell):
		# Deferred: a dug block is taken by the dig handler, which runs after this.
		_release.call_deferred(cell)


func _release(cell: Vector2i) -> void:
	if blocks.has(cell) and _terrain.get_block(cell) != Terrain.Block.ARTIFACT:
		blocks.erase(cell)
		block_removed.emit(cell)


func _on_rows_pruned(to_row: int) -> void:
	for cell: Vector2i in blocks.keys():
		if cell.y < to_row:
			blocks.erase(cell)
			block_removed.emit(cell)
