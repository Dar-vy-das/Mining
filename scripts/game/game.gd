extends Node2D
## Gameplay scene: runs one dive. Wires terrain, worm, player, artifacts,
## shops and UI, awards money, reveals a unique artifact for every artifact
## block dug, opens the shop in shop caves, the old miner's gift in miner
## camps, and ends the run on death.
## Tick-based: the car's moves and drill hits spend ticks (Ticks); the worm
## takes a turn for every Worm.TICKS_PER_TURN ticks.

## Rows generated ahead of (below) the player.
const GENERATE_AHEAD := 40
## Columns generated beyond each side of the view.
const GENERATE_SIDE := 16
## Chunks generated per physics frame ahead of time (what's in view is
## always generated at once).
const GENERATE_BUDGET := 1
## The player counts as having entered a new column only once the car's centre
## is this close (fraction of a block) to that column's centre, so wobbling on
## a cell edge doesn't feed the worm extra steps.
const COLUMN_SNAP := 0.3
## Rows kept above the player (and the worm) before terrain is pruned.
const KEEP_BEHIND := 24
const MENU_SCENE := "res://scenes/menu/start_screen.tscn"
## Cheat zoom levels (camera zoom; 0.5 = twice as much world in view).
## Zoom in / out moves one level at a time.
const ZOOM_LEVELS: Array[float] = [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0]
## Standing on an All-Seeing Eye eases the camera out to this zoom (and back
## to the normal zoom after) at EYE_ZOOM_SPEED zoom per second.
const EYE_ZOOM := 0.5
const EYE_ZOOM_SPEED := 1.5
## All-Seeing Eye relic: stepping onto an eye pans the camera to the nearest
## other eye over EYE_PAN_TIME s, holds it EYE_HOLD_TIME s and pans back.
const EYE_PAN_TIME := 1.0
const EYE_HOLD_TIME := 1.2
## Lookout Rotor: flying eases the camera out to this zoom.
const LOOKOUT_ZOOM := 0.65
## Cheat game speeds (Engine.time_scale), cycled by one button.
const SPEEDS: Array[float] = [1.0, 2.0, 4.0, 0.25, 0.5]
const W_NEON := Color(1.0, 0.25, 0.6)
const W_BLOOD := Color(1.0, 0.35, 0.3)

## 0 = random seed each run.
@export var run_seed := 0

@onready var _terrain: Terrain = $Terrain
@onready var _dig_edges: DigEdges = $DigEdges
@onready var _shops: Shops = $Shops
@onready var _relic_blocks: RelicBlocks = $RelicBlocks
@onready var _worm: Worm = $Worm
@onready var _player: Player = $Player
@onready var _break_fx: BreakFx = $BreakFx
@onready var _drops: Drops = $Drops
@onready var _compass: Compass = $Compass
@onready var _camera: Camera2D = $Player/Camera2D
@onready var _artifacts: ArtifactManager = $Artifacts
@onready var _hud = $HUD
@onready var _artifact_screen: ArtifactScreen = $ArtifactScreen
@onready var _shop: ShopScreen = $ShopScreen
@onready var _miners: Miners = $Miners
@onready var _totems: Totems = $Totems
@onready var _miner_screen: MinerScreen = $MinerScreen
@onready var _game_over: GameOverScreen = $GameOverScreen

var _player_cell := Vector2i.ZERO
## Seller tile (its Terrain.shops rect) the car is in, NO_SHOP outside. The
## shop opens on entering it; leaving the tile sends the seller away for good
## (Terrain.close_shop). Stored as the rect, not the index: the worm can destroy shops.
const NO_SHOP := Rect2i(0, 0, 0, 0)
var _in_shop := NO_SHOP
## NPC kind (Terrain.NPC_KINDS) -> its tile the car stands in, once its
## screen has opened there (gift, spin, game), until the car steps out.
var _npc_visit: Dictionary = {}
var _wheels: LuckyWheels
var _gamblers: Gamblers
var _wheel_screen: LuckyWheelScreen
var _gambler_screen: GamblerScreen
var _stations: GasStations
var _station_screen: StationScreen
var _mechanics: Mechanics
var _repair_screen: RepairScreen
var _smiths: Blacksmiths
var _smith_screen: SmithScreen
var _shamans: DiceShamans
var _shaman_screen: DiceShamanScreen
## Camera zoom without the All-Seeing Eye (cheats change it).
var _base_zoom := 1.0
var _on_eye := false
## The fall going on has paid its first row (a full move; reset on landing).
var _fall_paid := false
## All-Seeing Eye relic: the camera pan to the next eye (null: none running).
var _eye_pan: Tween
## Cheat: huge drill power (Dev panel).
var _super_drill := false
## Relic showcase cheat: the next run starts with every artifact around the spawn.
static var _showcase_next := false


func _ready() -> void:
	get_tree().paused = false
	Run.reset(run_seed)
	_player.apply_machine(Profile.selected_machine())
	# Before the terrain generates, so every artifact block gets its artifact.
	_artifacts.setup(_player, _terrain, Run.seed)
	_relic_blocks.setup(_terrain, _artifacts)
	_terrain.setup(Run.seed)
	_dig_edges.setup(_terrain)
	_shops.setup(_terrain)
	_miners.setup(_terrain)
	_wheels = LuckyWheels.new()
	_wheels.name = "Wheels"
	_miners.add_sibling(_wheels)
	_wheels.setup(_terrain)
	_gamblers = Gamblers.new()
	_gamblers.name = "Gamblers"
	_wheels.add_sibling(_gamblers)
	_gamblers.setup(_terrain)
	_stations = GasStations.new()
	_stations.name = "Stations"
	_gamblers.add_sibling(_stations)
	_stations.setup(_terrain)
	_stations.enabled = _player.uses_fuel
	_mechanics = Mechanics.new()
	_mechanics.name = "Mechanics"
	_stations.add_sibling(_mechanics)
	_mechanics.setup(_terrain)
	_smiths = Blacksmiths.new()
	_smiths.name = "Blacksmiths"
	_mechanics.add_sibling(_smiths)
	_smiths.setup(_terrain)
	_shamans = DiceShamans.new()
	_shamans.name = "DiceShamans"
	_smiths.add_sibling(_shamans)
	_shamans.setup(_terrain)
	_wheel_screen = LuckyWheelScreen.new()
	_wheel_screen.name = "LuckyWheelScreen"
	_miner_screen.add_sibling(_wheel_screen)
	_wheel_screen.finished.connect(_on_wheel_finished)
	_gambler_screen = GamblerScreen.new()
	_gambler_screen.name = "GamblerScreen"
	_miner_screen.add_sibling(_gambler_screen)
	_gambler_screen.finished.connect(_on_gamble_finished)
	_station_screen = StationScreen.new()
	_station_screen.name = "StationScreen"
	_miner_screen.add_sibling(_station_screen)
	_station_screen.finished.connect(_on_refuelled)
	_repair_screen = RepairScreen.new()
	_repair_screen.name = "RepairScreen"
	_station_screen.add_sibling(_repair_screen)
	_repair_screen.finished.connect(_on_repaired)
	_smith_screen = SmithScreen.new()
	_smith_screen.name = "SmithScreen"
	_repair_screen.add_sibling(_smith_screen)
	_smith_screen.finished.connect(_on_smelted)
	_shaman_screen = DiceShamanScreen.new()
	_shaman_screen.name = "DiceShamanScreen"
	_smith_screen.add_sibling(_shaman_screen)
	_shaman_screen.finished.connect(_on_dice_rolled)
	_totems.setup(_terrain, _player)
	var darkness := Darkness.new()
	darkness.name = "Darkness"
	_break_fx.add_sibling(darkness)
	darkness.setup(_player, _terrain, _worm, _artifacts, _camps)
	_miner_screen.chosen.connect(_on_gift_chosen)

	_player.terrain = _terrain
	_player.global_position = _terrain.spawn_position()
	_player_cell = _terrain.cell_at(_player.global_position)
	_worm.start(_terrain, _player_cell)
	# After the worm's starting tunnel, so carving it throws no debris.
	_break_fx.setup(_terrain)
	_drops.setup(_terrain, _player)
	_drops.collected.connect(_on_drop_collected)
	_player.odometer_gold.connect(func(at: Vector2) -> void: _drops.spawn(&"gold", at))
	_player.carburetor_gold.connect(func(at: Vector2) -> void:
		_drops.spawn(&"gold", at)  # Alchemist's Carburetor
		Fx.float_text(self, at + Vector2(0, -40), "ALCHEMY!", Color(1, 0.85, 0.25), 24))
	_player.reserve_burned.connect(func(fuel: float) -> void:  # Gold Reserve
		Fx.float_text(self, _player.global_position + Vector2(0, -70), "GOLD BURNED! +%d FUEL" % roundi(fuel), Color(1, 0.75, 0.2), 30))
	_player.revived.connect(func() -> void:  # Phoenix Feather
		Fx.burst(self, _player.global_position, 110.0, Color(1, 0.5, 0.15), 0.7)
		Fx.float_text(self, _player.global_position + Vector2(0, -80), "PHOENIX! BACK FROM THE ASHES", Color(1, 0.6, 0.2), 34))
	_player.rammed.connect(func(cell: Vector2i) -> void:
		Fx.float_text(self, _terrain.cell_center(cell) + Vector2(0, -40), "RAM!", Color(1, 0.5, 0.2), 30))
	_drops.relic_collected.connect(_collect_artifact)
	_drops.relic_lost.connect(func(data: ArtifactData) -> void:
		if data != null:
			_artifacts.release_loose(data))
	_compass.setup(_terrain, _player, _artifacts)
	_compass.stations = _stations
	_shop.player = _player
	_hud.bind(_player, _worm, _artifacts)
	_player.drilled.connect(func() -> void: spend_ticks(Ticks.DRILL_HIT))

	_camera.limit_top = int(_terrain.top_y())
	# The scene is drawn once before any _process runs: put the camera on the
	# car now, or the first frame blinks (camera at the world origin).
	_camera.reset_smoothing()
	_camera.force_update_scroll()

	Events.subscribe(&"block_dug", _on_block_dug)
	Run.ended.connect(_on_run_ended)
	_player.died.connect(Run.end)
	_game_over.restart_requested.connect(_restart)
	_game_over.menu_requested.connect(_to_menu)
	_terrain.shop_destroyed.connect(func(rect: Rect2i) -> void:
		Dev.print_line("The worm destroyed the shop at %d m" % rect.position.y))
	_add_cheats()
	if _showcase_next:
		_showcase_next = false
		_lay_out_showcase()
	Dev.print_line("Run started: machine %s, seed %d" % [_player.machine.id, Run.seed])


func _physics_process(delta: float) -> void:
	if Run.is_over:
		return
	var cell := _terrain.cell_at(_player.global_position)
	_update_eye(cell, delta)
	# Zoomed out (cheat) shows more rows: generate and keep that much more.
	var view_scale := 1.0 / minf(1.0, _camera.zoom.y)
	_generate_around(cell, view_scale)
	Run.update_depth(_terrain.depth_at(_player.global_position))
	if cell.x != _player_cell.x:
		var off_center := absf(_player.global_position.x - _terrain.cell_center(cell).x)
		if off_center > COLUMN_SNAP * Terrain.BLOCK_SIZE:
			cell.x = _player_cell.x
	if _player.is_on_floor():
		_fall_paid = false
	if cell != _player_cell:
		var cells := absi(cell.x - _player_cell.x) + absi(cell.y - _player_cell.y)
		var falling := cell.x == _player_cell.x and cell.y > _player_cell.y and not _player.is_on_floor() and not _player.is_flying()
		_player_cell = cell
		if not falling:
			spend_ticks(cells * Ticks.MOVE)
		elif not _fall_paid:
			_fall_paid = true  # a fall's first row is a full move (digging down drops 1 row a block)
			spend_ticks(Ticks.MOVE + (cells - 1) * Ticks.FALL_ROW)
		else:
			spend_ticks(cells * Ticks.FALL_ROW)  # every further row: half a move
	_terrain.prune_above(mini(cell.y, _worm.head.y) - ceili(KEEP_BEHIND * view_scale))
	# The worm eats the drops its head passes over.
	var head_half := (Worm.HEAD_RADIUS + 0.5) * Terrain.BLOCK_SIZE
	_drops.eat_in(Rect2(_terrain.cell_center(_worm.head) - Vector2.ONE * head_half, Vector2.ONE * head_half * 2.0))
	if _worm.has_caught(cell) and not _player.god_mode:
		_player.die("Eaten by the worm", false)
		return
	_check_shop(cell)
	_check_camps(cell)


## The car spent `amount` ticks: the worm catches up (see Ticks).
func spend_ticks(amount: int) -> void:
	Run.ticks += amount
	if _worm.active:
		_worm.add_ticks(amount, _player_cell)


## Generates the terrain the camera shows now, and a little more ahead (below
## and to the sides) each frame, so nothing pops in at the screen edge.
func _generate_around(cell: Vector2i, view_scale: float) -> void:
	var view := get_viewport_rect().size / _camera.zoom / Terrain.BLOCK_SIZE
	var half := Vector2i(ceili(view.x / 2.0) + 2, ceili(view.y / 2.0) + 4)
	_terrain.ensure_area(Rect2i(cell - half, half * 2 + Vector2i.ONE))
	var ahead := ceili(GENERATE_AHEAD * view_scale)
	var side := half.x + GENERATE_SIDE
	_terrain.ensure_area(Rect2i(cell.x - side, cell.y - half.y, side * 2 + 1, half.y + ahead), GENERATE_BUDGET)


## Opens the shop once the car has landed inside a shop cave. Shops stay:
## step out and come back, and it opens again.
func _check_shop(cell: Vector2i) -> void:
	var shop := _terrain.shop_at(cell)
	if shop == -1:
		_in_shop = NO_SHOP
	elif _terrain.shops[shop] != _in_shop and _player.is_on_floor() and not get_tree().paused:
		_in_shop = _terrain.shops[shop]
		var first_visit := not _shop.visited(hash(_in_shop))
		_shop.open(hash(_in_shop))
		_player.stats.remove_source(DiceShamanScreen.SOURCE)  # the shaman's omens last until a shop
		var kit := _player.stats.get_value(&"shop_repair")
		if first_visit and kit > 0.0 and _player.hull < _player.max_hull():  # Emergency Kit
			_player.heal(kit)
			Fx.float_text(self, _player.global_position + Vector2(0, -70), "+%d HULL" % roundi(kit), Color(0.4, 1, 0.95), 34)
		var tip := roundi(_player.stats.get_value(&"shop_tip") * _shop.shops_visited())
		if first_visit and tip > 0:  # Tip Jar
			Run.add_money(tip)
			Fx.float_text(self, _player.global_position + Vector2(0, -110), "TIP JAR +$%d" % tip, Color(0.5, 1, 0.55), 30)


func _camps(kind: StringName) -> NpcCamps:
	match kind:
		&"wheel": return _wheels
		&"gambler": return _gamblers
		&"station": return _stations
		&"repair": return _mechanics
		&"smith": return _smiths
		&"shaman": return _shamans
	return _miners


## Opens an NPC's screen once the car has landed in its tile (the old
## miner's gift, the lucky wheel's spin, the gambler's game, the gas
## station's pump, the mechanic's repair). The miner, the wheel and the
## gambler (and the dice shaman) are one-offs: stepping out after using
## them sends them away (walking away from the gambler without a bet, or the
## shaman without a roll, leaves him there). Gas stations, repair shops and
## blacksmiths stay: they open again on every visit.
func _check_camps(cell: Vector2i) -> void:
	for kind: StringName in Terrain.NPC_KINDS:
		var camps := _camps(kind)
		var npc := _terrain.npc_at(cell, kind)
		var here: Vector2i = _npc_visit.get(kind, Terrain.NO_CELL)
		if here != Terrain.NO_CELL and npc != here:
			if camps.is_used(here):
				camps.leave(here)
			_npc_visit[kind] = Terrain.NO_CELL
		if npc == Terrain.NO_CELL or npc == here or not camps.is_open(npc) \
				or not _player.is_on_floor() or get_tree().paused:
			continue
		if kind == &"station" and not _player.uses_fuel:
			continue
		_npc_visit[kind] = npc
		match kind:
			&"miner":
				_open_gift(npc.y + 1, hash([Run.seed, npc, camps.uses(npc)]))
			&"wheel":
				_open_wheel(npc.y + 1, hash([Run.seed, npc, &"wheel", camps.uses(npc)]))
			&"gambler":
				_gambler_screen.open(Run.money, npc.y + 1, hash([Run.seed, npc, &"gambler", camps.uses(npc)]), _player.stats.get_value(&"gambler_xray") > 0.0)
			&"station":
				_station_screen.open(_player, npc.y + 1, hash([Run.seed, npc]))
			&"repair":
				_repair_screen.open(_player, npc.y + 1, hash([Run.seed, npc, &"repair"]))
			&"smith":
				_smith_screen.open(_player, hash([Run.seed, npc, &"smith"]))
			&"shaman":
				_shaman_screen.open(hash([Run.seed, npc, &"shaman", camps.uses(npc)]))


func _open_wheel(depth: int, spin_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = spin_seed
	var prizes := LuckyWheelScreen.prizes(rng, depth)
	if _player.stats.get_value(&"wheel_raffle") > 0.0:  # Raffle Ticket
		for prize in prizes:
			prize.count *= Artifacts.RAFFLE_MULT
	_wheel_screen.open(prizes, spin_seed, _player.stats.get_value(&"wheel_rigged") > 0.0)


## The wheel's prize pops out of the wheel as pickups (cargo room applies).
func _on_wheel_finished(item: StringName, count: int) -> void:
	var wheel: Vector2i = _npc_visit.get(&"wheel", Terrain.NO_CELL)
	_wheels.mark_used(wheel, _npc_uses())
	var at := _terrain.cell_center(wheel) + Vector2(0, -90) if wheel != Terrain.NO_CELL else _player.global_position + Vector2(0, -60)
	for i in count:
		_drops.spawn(item, at)
	Fx.burst(self, at, 70.0, Items.color(item), 0.5)
	Fx.float_text(self, at + Vector2(0, -30), "%d × %s!" % [count, Items.display_name(item)], _readable(Items.color(item)), 32)


## A fill-up at a gas station (it stays for the next visit).
func _on_refuelled(amount: float, cost: int) -> void:
	if amount <= 0.0:
		return
	var at := _player.global_position + Vector2(0, -70)
	Fx.float_text(self, at, "+%d FUEL" % roundi(amount), Color(1, 0.75, 0.2), 34)
	Fx.float_text(self, at + Vector2(0, -40), "-$%d" % cost if cost > 0 else "FREE!", W_BLOOD if cost > 0 else Color(0.5, 1, 0.55), 28)


## A repair at the mechanic's (he stays for the next visit).
func _on_repaired(amount: float, cost: int) -> void:
	if amount <= 0.0:
		return
	var at := _player.global_position + Vector2(0, -70)
	Fx.float_text(self, at, "+%d HULL" % roundi(amount), Color(0.4, 1, 0.95), 34)
	Fx.float_text(self, at + Vector2(0, -40), "-$%d" % cost if cost > 0 else "FREE!", W_BLOOD if cost > 0 else Color(0.5, 1, 0.55), 28)


## Bars made at a blacksmith's (he stays for the next visit).
func _on_smelted(bars: int) -> void:
	if bars > 0:
		Fx.float_text(self, _player.global_position + Vector2(0, -70), "+%d BAR%s" % [bars, "" if bars == 1 else "S"], Color(1.0, 0.8, 0.25), 34)


## The dice shaman's roll: its omen (DiceShamanScreen.EFFECTS) happens now.
## Walking away without a roll (0) leaves him there.
func _on_dice_rolled(total: int) -> void:
	if total <= 0:
		return
	_shamans.mark_used(_npc_visit.get(&"shaman", Terrain.NO_CELL), _npc_uses())
	_apply_omen(total)


## Applies the omen of a dice total (DiceShamanScreen.EFFECTS, tuned by its
## constants): 2-6 hurt, 7 nothing, 8-12 help; drill power, double drops
## and gold fever last until the next shop (modifier source DiceShamanScreen.SOURCE).
func _apply_omen(total: int) -> void:
	var stats := _player.stats
	var at := _player.global_position + Vector2(0, -70)
	var effect: Array = DiceShamanScreen.EFFECTS[total]
	Fx.float_text(self, at - Vector2(0, 40), "%d · %s" % [total, effect[0]], [DiceShamanScreen.BAD, Color(0.95, 0.78, 0.5), DiceShamanScreen.GOOD][DiceShamanScreen.mood(total) + 1], 34)
	match total:
		2:
			_omen_hurt(_player.max_hull() * DiceShamanScreen.CURSE_HULL)
		3:
			if _player.uses_fuel:
				var leak := _player.fuel * DiceShamanScreen.LEAK_FUEL
				_player.fuel -= leak
				_player.fuel_changed.emit(_player.fuel, _player.max_fuel())
				Fx.float_text(self, at, "-%d FUEL" % roundi(leak), W_BLOOD, 30)
			else:
				_omen_hurt(_player.max_hull() * DiceShamanScreen.LEAK_HULL)
		4:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([Run.seed, &"pickpocket", Run.ticks])
			for i in DiceShamanScreen.PICKPOCKET_ITEMS:
				var pile: Array[StringName] = []
				for item: StringName in Run.inventory:
					for n in Run.inventory[item]:
						pile.append(item)
				if pile.is_empty():
					break
				var gone := pile[rng.randi_range(0, pile.size() - 1)]
				Run.remove_item(gone)
				Fx.float_text(self, at + Vector2(0, i * 34), "-1 " + Items.display_name(gone), W_BLOOD, 28)
		5:
			stats.add_modifier(&"drill_power", -DiceShamanScreen.DRILL_POWER, 0.0, DiceShamanScreen.SOURCE)
		6:
			var tax := floori(Run.money * DiceShamanScreen.TAX)
			if tax > 0:
				Run.spend_money(tax)
				Fx.float_text(self, at, "-$%d" % tax, W_BLOOD, 30)
		8:
			stats.add_modifier(&"drill_power", DiceShamanScreen.DRILL_POWER, 0.0, DiceShamanScreen.SOURCE)
		9:
			stats.add_modifier(&"double_all", DiceShamanScreen.DOUBLE_CHANCE, 0.0, DiceShamanScreen.SOURCE)
		10:
			_player.add_fuel(_player.max_fuel())
			_player.heal(DiceShamanScreen.BLESS_HULL)
			Fx.float_text(self, at, "+%d HULL" % roundi(DiceShamanScreen.BLESS_HULL), Color(0.4, 1, 0.95), 30)
		11:
			stats.add_modifier(&"midas_chance", DiceShamanScreen.FEVER_CHANCE, 0.0, DiceShamanScreen.SOURCE)
		12:
			_collect_artifact(_artifacts.roll(), at + Vector2(0, -90))


## Omen damage: never takes the last hull point.
func _omen_hurt(amount: float) -> void:
	var hurt := minf(amount, _player.hull - 1.0)
	if hurt > 0.0:
		_player.take_damage(hurt, "Cursed by the dice")
		Fx.float_text(self, _player.global_position + Vector2(0, -70), "-%d HULL" % roundi(hurt), W_BLOOD, 30)


## The gambler's game: the stake is lost, or paid back PAYOUT times.
func _on_gamble_finished(stake: int, won: bool) -> void:
	if stake <= 0:
		return  # walked away: he stays
	_gamblers.mark_used(_npc_visit.get(&"gambler", Terrain.NO_CELL), _npc_uses())
	var at := _player.global_position + Vector2(0, -70)
	if won:
		Run.add_money(stake * (GamblerScreen.PAYOUT - 1))
		Fx.float_text(self, at, "+$%d" % (stake * (GamblerScreen.PAYOUT - 1)), Color(0.5, 1, 0.55), 36)
	else:
		Run.spend_money(stake)
		Fx.float_text(self, at, "-$%d" % stake, W_BLOOD, 36)


func _open_gift(depth: int, gift_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = gift_seed
	var stats := _player.stats
	var offer := Artifacts.miner_offer(rng, depth, Artifacts.MINER_OFFER + int(stats.get_value(&"miner_offer_extra")),
			stats.get_value(&"miner_foil_all") > 0.0)
	_miner_screen.open(offer, -1, 1 + int(stats.get_value(&"miner_picks_extra")))


func _on_gift_chosen(data: ArtifactData) -> void:
	if not _miner_screen.is_open():  # the visit's last pick (Twin Gift takes two)
		_miners.mark_used(_npc_visit.get(&"miner", Terrain.NO_CELL), _npc_uses())
	_artifacts.grant_gift(data)
	var at := _player.global_position + Vector2(0, -60)
	var color := W_NEON if data.is_foil() else data.rarity_color()
	Fx.burst(self, at, 70.0, color, 0.5)
	Fx.float_text(self, at, data.display_name, color, 34)


func _on_block_dug(payload: Dictionary) -> void:
	var data: Dictionary = Terrain.BLOCK_DATA[payload.block]
	# A seller whose floor is dug out from under him runs off.
	var seller := _terrain.shop_at(payload.cell + Vector2i.UP)
	if seller != -1:
		_terrain.close_shop(_terrain.shops[seller])
	var stats := _player.stats
	var at := _terrain.cell_center(payload.cell)
	var fuel: float = stats.get_value(StringName("fuel_per_" + data.material))
	if payload.block == Terrain.Block.STONE and randf() < stats.get_value(&"coal_chance"):
		_drops.spawn(&"coal", at)  # Canary Cage: a lump of coal falls out of the stone
		Fx.float_text(self, at + Vector2(0, -60), "COAL!", Color(0.75, 0.75, 0.8), 24)
	if data.get("item", &"") == &"coal" and stats.get_value(&"fuel_per_coal") > 0.0 and _player.uses_fuel:
		_player.add_fuel(stats.get_value(&"fuel_per_coal"))  # Coal Stoker
		Fx.float_text(self, at + Vector2(0, -60), "+%d FUEL" % roundi(stats.get_value(&"fuel_per_coal")), Color(1, 0.6, 0.2), 22)
	if randf() < stats.get_value(&"lucky_chance"):
		_drops.spawn(&"gold", at)  # Lucky Dice: a gold nugget pops out
		Fx.float_text(self, at + Vector2(0, -84), "LUCKY! GOLD!", Color(1, 0.85, 0.25), 26)
	if fuel > 0.0:
		_player.add_fuel(fuel)
	if data.has("ore"):
		Fx.burst(self, at, 30.0, data.ore)
	if data.has("artifact"):
		# The artifact drops as a pickup; picking it up grants and reveals it.
		var relic := _artifacts.take(payload.cell)
		_drops.spawn_relic(relic, at)
		var weld := stats.get_value(&"relic_repair")
		if weld > 0.0 and _player.hull < _player.max_hull():  # Welding Torch
			_player.heal(weld)
			Fx.float_text(self, at + Vector2(0, -70), "+%d HULL" % roundi(weld), Color(0.4, 1, 0.95), 28)
		Fx.burst(self, at, 50.0, relic.rarity_color() if relic else Color(1, 0.8, 0.3), 0.4)
	else:
		# The ground pays only with a relic (money_per_<material>): ores and
		# gems count as the soil / rock they sit in (their host).
		var ground: StringName = data.get("host", data.material)
		var pay := roundi(stats.get_value(StringName("money_per_" + ground)))
		if pay > 0:
			Run.add_money(pay)
			Fx.float_text(self, at, "+$%d" % pay, Color(0.5, 1, 0.55), 22)
	if data.has("item"):
		# Ores and crystals drop as pickups, collected into the inventory and
		# sold at the next shop.
		# double_<item> (Basic: gold) and the Idol Scale (gems) can drop more:
		# a chance above 1 drops one for sure and rolls for the rest.
		var item: StringName = data.item
		if Items.ORES.has(item) and item != &"gold" and randf() < stats.get_value(&"midas_chance"):
			item = &"gold"  # Midas Touch
			Fx.float_text(self, at + Vector2(0, -60), "MIDAS!", Color(1, 0.85, 0.25), 28)
		var chance := stats.get_value(StringName("double_" + item))
		if data.has("gem"):
			Fx.burst(self, at, 40.0, data.gem)
			chance += stats.get_value(&"gem_double")
		chance += stats.get_value(&"double_all")  # Dice Shaman
		chance = maxf(0.0, chance)
		var count := 1 + floori(chance) + (1 if randf() < fposmod(chance, 1.0) else 0)
		for i in count:
			_drops.spawn(item, at)
		if count > 1:
			Fx.float_text(self, at + Vector2(0, -42), "x%d!" % count, Color(1, 0.8, 0.3), 30)


## A dropped ore / crystal was picked up into the inventory.
## Gold Burner: every gold collected also restores fuel_per_gold fuel (Gold
## Lift: fuel_per_gold_flying more while flying).
func _on_drop_collected(item: StringName, at: Vector2) -> void:
	Run.add_item(item)
	var burn := _player.stats.get_value(&"fuel_per_gold")
	if _player.is_flying():
		burn += _player.stats.get_value(&"fuel_per_gold_flying")  # Gold Lift
	if item == &"gold" and burn > 0.0 and _player.uses_fuel:
		_player.add_fuel(burn)
		Fx.float_text(self, at + Vector2(0, -32), "+%d FUEL" % int(burn), Color(1, 0.6, 0.2), 24)
	Fx.float_text(self, at, "+1 " + Items.display_name(item), _readable(Items.color(item)), 28)


## Grants a picked-up artifact and reveals it; a plain relic (nothing left
## to find) is sold for scrap instead.
func _collect_artifact(found: ArtifactData, at: Vector2) -> void:
	Run.add_artifact()
	if found == null:
		Run.add_money(ArtifactManager.SPARE_VALUE)
		Fx.burst(self, at, 60.0, Color(1, 0.8, 0.3), 0.5)
		Fx.float_text(self, at, "+$%d relic scrap" % ArtifactManager.SPARE_VALUE, Color(0.5, 1, 0.55), 30)
		return
	_artifacts.grant(found)
	var color := found.rarity_color()
	Fx.burst(self, at, 60.0 if found.rarity == ArtifactData.Rarity.COMMON else 90.0, color, 0.5)
	Fx.float_text(self, at, found.display_name, color, 34)
	_artifact_screen.enqueue(found)
	var extra := _artifacts.echo(found)  # Echo Idol
	if extra != null:
		Fx.float_text(self, at + Vector2(0, -44), "ECHO! " + extra.display_name, extra.rarity_color(), 30)
		_artifact_screen.enqueue(extra)


## Uses the miner, the wheel and the gambler may give before leaving (Encore Horn: 2).
func _npc_uses() -> int:
	return 1 + int(_player.stats.get_value(&"npc_encore"))


## Lightens dark item colours (coal) so their name reads on dark tunnels.
func _readable(color: Color) -> Color:
	return color.lightened(0.5) if color.get_luminance() < 0.35 else color


func _on_run_ended(reason: String) -> void:
	Dev.print_line("Run ended at %d m: %s" % [Run.max_depth, reason])
	_hud.popup().close()
	_artifact_screen.close()
	_shop.close()
	_miner_screen.close()
	_wheel_screen.close()
	_gambler_screen.close()
	_station_screen.close()
	_repair_screen.close()
	_smith_screen.close()
	_shaman_screen.close()
	get_tree().paused = true
	Profile.record_run(Run.max_depth)
	_game_over.show_result(reason, _artifacts.owned, ArtifactManager.for_machine(_player).size())


## Relic showcase: every artifact the machine can find (new ones included)
## stacked in a column straight down from the cave floor under the car, so
## digging down collects them one after another, even with the worm chasing.
func _lay_out_showcase() -> void:
	var all := ArtifactManager.for_machine(_player)
	var floor_cell := _terrain.spawn_cell() + Vector2i.DOWN
	for i in all.size():
		_artifacts.place(floor_cell + Vector2i(0, i), all[i])
	Dev.print_line("Relic showcase: %d artifacts in a column under the spawn" % all.size())


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


# --- Cheats (Dev panel, cheat builds only) -----------------------------------

func _add_cheats() -> void:
	Dev.add_cheat(self, "Stop worm", func() -> void: _worm.active = not _worm.active,
		func() -> bool: return not _worm.active)
	Dev.add_cheat(self, "Zoom out", func() -> void: _step_zoom(-1), _zoom_text)
	Dev.add_cheat(self, "Zoom in", func() -> void: _step_zoom(1), _zoom_text)
	Dev.add_cheat(self, "Zoom reset", func() -> void: _set_zoom(1.0), _zoom_text)
	Dev.add_cheat(self, "Game speed", _cycle_speed, func() -> String: return "x%s" % Engine.time_scale)
	Dev.add_cheat(self, "God mode", func() -> void: _player.god_mode = not _player.god_mode,
		func() -> bool: return _player.god_mode)
	Dev.add_cheat(self, "Infinite fuel", func() -> void: _player.infinite_fuel = not _player.infinite_fuel,
		func() -> bool: return _player.infinite_fuel)
	Dev.add_cheat(self, "Super drill", _toggle_super_drill,
		func() -> bool: return _super_drill)
	Dev.add_cheat(self, "Refill hull & fuel", func() -> void:
		_player.heal(_player.max_hull())
		_player.add_fuel(_player.max_fuel()))
	Dev.add_cheat(self, "+$1000", func() -> void: Run.add_money(1000))
	Dev.add_cheat(self, "Relic showcase (restart)", func() -> void:
		_showcase_next = true
		Dev.close()
		_restart())
	Dev.add_cheat(self, "+1 artifact", func() -> void: _collect_artifact(_artifacts.roll(), _player.global_position))
	Dev.add_cheat(self, "All artifacts", func() -> void:
		for found in ArtifactManager.for_machine(_player):
			_artifacts.grant(found))
	Dev.add_cheat(self, "Open shop", func() -> void: _shop.open())
	Dev.add_cheat(self, "Miner's gift", func() -> void:
		_npc_visit[&"miner"] = Terrain.NO_CELL
		Dev.close()
		_open_gift(Run.depth, randi()))
	Dev.add_cheat(self, "Lucky wheel", func() -> void:
		_npc_visit[&"wheel"] = Terrain.NO_CELL
		Dev.close()
		_open_wheel(Run.depth, randi()))
	Dev.add_cheat(self, "Gas station", func() -> void:
		_npc_visit[&"station"] = Terrain.NO_CELL
		Dev.close()
		_station_screen.open(_player, Run.depth, randi()))
	Dev.add_cheat(self, "Repair shop", func() -> void:
		_npc_visit[&"repair"] = Terrain.NO_CELL
		Dev.close()
		_repair_screen.open(_player, Run.depth, randi()))
	Dev.add_cheat(self, "Blacksmith", func() -> void:
		_npc_visit[&"smith"] = Terrain.NO_CELL
		Dev.close()
		_smith_screen.open(_player, randi()))
	Dev.add_cheat(self, "Dice shaman", func() -> void:
		_npc_visit[&"shaman"] = Terrain.NO_CELL
		Dev.close()
		_shaman_screen.open(randi()))
	Dev.add_cheat(self, "Gambler", func() -> void:
		_npc_visit[&"gambler"] = Terrain.NO_CELL
		Dev.close()
		_gambler_screen.open(Run.money, Run.depth, randi()))
	Dev.add_cheat(self, "Teleport down 10 m", func() -> void: _teleport_down(10))
	Dev.add_cheat(self, "Teleport down 50 m", func() -> void: _teleport_down(50))
	Dev.add_cheat(self, "Die", func() -> void: _player.die("Self-destruct (cheat)", false))


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _cycle_speed() -> void:
	var i := SPEEDS.find(Engine.time_scale)
	Engine.time_scale = SPEEDS[(i + 1) % SPEEDS.size()]


## Moves to the next zoom level in or out (dir +1 / -1), stopping at the ends.
func _step_zoom(dir: int) -> void:
	var i := ZOOM_LEVELS.find(_camera.zoom.x)
	if i == -1:
		i = ZOOM_LEVELS.find(1.0)
	_set_zoom(ZOOM_LEVELS[clampi(i + dir, 0, ZOOM_LEVELS.size() - 1)])


func _set_zoom(zoom: float) -> void:
	_base_zoom = zoom
	_camera.zoom = Vector2(zoom, zoom)


## All-Seeing Eye: while the car stands on one, ease the camera out to
## EYE_ZOOM to see where to go; ease back to the normal zoom after. The
## Lookout Rotor does the same (to LOOKOUT_ZOOM) while flying.
func _update_eye(cell: Vector2i, delta: float) -> void:
	var on_eye := _player.is_on_floor() and _terrain.get_block(cell + Vector2i.DOWN) == Terrain.Block.EYE
	if on_eye and not _on_eye:
		Fx.float_text(self, _player.global_position + Vector2(0, -70), "THE EYE SEES ALL", Color(1, 0.8, 0.3), 34)
		if _player.stats.get_value(&"eye_sight") > 0.0:
			_show_next_eye(cell + Vector2i.DOWN)
	_on_eye = on_eye
	var target := minf(EYE_ZOOM, _base_zoom) if on_eye else _base_zoom
	if _player.is_flying() and _player.stats.get_value(&"lookout") > 0.0:
		target = minf(target, LOOKOUT_ZOOM)
	if not is_equal_approx(_camera.zoom.x, target):
		_camera.zoom = _camera.zoom.move_toward(Vector2(target, target), EYE_ZOOM_SPEED * delta)


## All-Seeing Eye relic: from the eye at `base` (its plinth), finds the
## nearest other eye at or below, pans the camera there and back, and points
## the compass at it. Returns that eye's plinth (NO_CELL: none).
func _show_next_eye(base: Vector2i) -> Vector2i:
	var next := _compass.nearest_eye(base, base)
	_compass.eye_target = next
	if next == Terrain.NO_CELL:
		return next
	_terrain.ensure_area(Rect2i(next - Vector2i(12, 16), Vector2i(25, 30)))
	var offset := _terrain.cell_center(next + Vector2i.UP) - _player.global_position
	if _eye_pan:
		_eye_pan.kill()
	_eye_pan = create_tween()
	_eye_pan.tween_property(_camera, ^"offset", offset, EYE_PAN_TIME).set_trans(Tween.TRANS_SINE)
	_eye_pan.tween_interval(EYE_HOLD_TIME)
	_eye_pan.tween_property(_camera, ^"offset", Vector2.ZERO, EYE_PAN_TIME).set_trans(Tween.TRANS_SINE)
	Fx.float_text(self, _player.global_position + Vector2(0, -110), "ANOTHER EYE...", Color(1, 0.8, 0.3), 28)
	return next


func _zoom_text() -> String:
	return "x%s" % String.num(_camera.zoom.x, 2)


func _toggle_super_drill() -> void:
	_super_drill = not _super_drill
	if _super_drill:
		_player.stats.add_modifier(&"drill_power", 1000.0, 0.0, &"cheat_drill")
	else:
		_player.stats.remove_source(&"cheat_drill")


## Moves the car straight down `rows` cells into a cleared cell. The worm
## doesn't take turns for it.
func _teleport_down(rows: int) -> void:
	if Run.is_over:
		return
	var cell := _terrain.cell_at(_player.global_position) + Vector2i(0, rows)
	_terrain.ensure_area(Rect2i(cell.x - 8, cell.y - 12, 17, 12 + GENERATE_AHEAD))
	_terrain.set_block(cell, -1)
	_player.global_position = _terrain.cell_center(cell)
	_player.velocity = Vector2.ZERO
	_player_cell = cell
	_camera.reset_smoothing()
