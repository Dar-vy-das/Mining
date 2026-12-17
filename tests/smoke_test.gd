extends Node
## Gameplay smoke test. Run headless from the project folder:
##   godot --headless res://tests/smoke_test.tscn
## Exits with code 0 on success, 1 on failure.

const GAME := preload("res://scenes/game/game.tscn")
## Clear columns are checked (no caves, nothing unbreakable) down to this depth.
const GUARANTEED_ROWS := 720
const NO_RECT := Rect2i()

var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Profile.persist = false
	Profile.runs = 0
	Profile.best_depth = 0
	Profile.machine = &"basic"
	var game := GAME.instantiate()
	add_child(game)
	var player: Player = game.get_node("Player")
	var terrain: Terrain = game.get_node("Terrain")
	var worm: Worm = game.get_node("Worm")
	var artifacts: ArtifactManager = game.get_node("Artifacts")
	var artifact_screen: ArtifactScreen = game.get_node("ArtifactScreen")
	var hud = game.get_node("HUD")
	var relic_blocks: RelicBlocks = game.get_node("RelicBlocks")
	var shop: ShopScreen = game.get_node("ShopScreen")
	var game_over: GameOverScreen = game.get_node("GameOverScreen")
	# The first artifact sits under the spawn; keep it out of the movement tests.
	var first_artifact := Vector2i(terrain.spawn_cell().x, Terrain.ARTIFACT_FIRST_ROW)
	var trail_starts_below_spawn := terrain.get_block(first_artifact) == Terrain.Block.ARTIFACT
	terrain.set_block(first_artifact, Terrain.Block.DIRT)

	var spawn := terrain.spawn_cell()
	_check(not terrain.has_block(spawn) and not terrain.has_block(spawn + Vector2i.UP) and terrain.is_diggable(spawn + Vector2i.DOWN), "player starts in a cave with a diggable floor")
	_check(terrain.has_block(spawn + Vector2i(0, -3)) and terrain.top_y() < terrain.cell_center(spawn).y - 10 * Terrain.BLOCK_SIZE, "the cave is underground (rock above, no surface)")
	_check(terrain.chunk_count() > 0 and terrain.is_generated(spawn) and not terrain.is_generated(Vector2i(2000, 50)), "terrain is generated on demand in %d x %d chunks (%d so far)" % [Terrain.CHUNK_SIZE, Terrain.CHUNK_SIZE, terrain.chunk_count()])
	_check(worm.head.x + Worm.HEAD_RADIUS < spawn.x - 5, "worm waits off-screen to the left (head x %d, spawn x %d)" % [worm.head.x, spawn.x])
	var tunnel_open := true
	for x in range(worm.head.x, spawn.x + 1):
		tunnel_open = tunnel_open and not terrain.has_block(Vector2i(x, spawn.y)) and terrain.has_block(Vector2i(x, spawn.y + 1))
	_check(tunnel_open, "a flat tunnel joins the spawn cave to the worm")
	var worm_gap := worm.gap_to(spawn)
	var edges: DigEdges = game.get_node("DigEdges")
	_check(edges.get_child_count() == terrain.chunk_count(), "dig edges: one draw node per terrain chunk (%d)" % edges.get_child_count())
	_check(edges.get_index() > terrain.get_index() and edges.get_index() < player.get_index(), "dig edges sit between terrain and car")

	await _frames(30)
	_check(player.is_on_floor(), "player lands on the cave floor")
	_check(worm.head.x == spawn.x - worm.start_gap and worm.gap_to(spawn) == worm_gap, "the worm doesn't move while the player stays in place")
	_check(terrain.biomes.size() >= 3, "biomes loaded (%d)" % terrain.biomes.size())

	# Keep the worm still while testing everything else (re-enabled at the end).
	worm.active = false

	# --- Machines ---
	var menu: Node = load("res://scenes/menu/start_screen.tscn").instantiate()
	_check(menu.has_method(&"_machine_card"), "start screen script loads")
	menu.free()
	var machines := MachineData.load_all()
	_check(not machines.is_empty() and machines[0].id == &"basic", "machines loaded, Basic first (%d)" % machines.size())
	_check(player.machine != null and player.machine.id == &"basic", "run uses the selected machine (Basic)")
	_check(player.uses_fuel and is_equal_approx(player.max_fuel(), 500.0) and player.fuel > 490.0, "Basic runs on fuel with a 500 tank")
	_check(is_equal_approx(player.stats.get_value(&"value_gold"), 1.0) and is_equal_approx(player.stats.get_value(&"double_gold"), 0.5), "Basic: gold sells at its normal price, but drops twice 50% of the time")

	# --- Movement & digging ---
	var x0 := player.global_position.x
	var ticks0 := Run.ticks
	await _hold(&"move_right", 0.5)
	_check(player.global_position.x > x0 + 50.0, "moves right")
	_check(Run.ticks > ticks0 and (Run.ticks - ticks0) % Ticks.MOVE == 0, "every cell driven spends %d ticks (%d)" % [Ticks.MOVE, Run.ticks - ticks0])
	var idle_ticks := Run.ticks
	await _frames(30)
	_check(Run.ticks == idle_ticks, "standing still spends no ticks")
	var x1 := player.global_position.x
	await _hold(&"move_left", 0.5)
	_check(player.global_position.x < x1 - 50.0, "moves left")

	var start := terrain.cell_at(player.global_position)
	await _hold(&"dig_down", 1.5)
	await _frames(30)
	var shaft := terrain.cell_at(player.global_position)
	_check(shaft.y > start.y, "digs down (row %d -> %d)" % [start.y, shaft.y])

	var right := shaft + Vector2i.RIGHT
	var right_diggable := terrain.is_diggable(right)
	await _hold(&"move_right", 2.0)
	_check(not right_diggable or not terrain.has_block(right), "digs right")
	var left := shaft + Vector2i.LEFT
	var left_diggable := terrain.is_diggable(left)
	await _hold(&"move_left", 4.0)
	_check(not left_diggable or not terrain.has_block(left), "digs left")

	# A fall: the first row costs a full move, every row after half a move.
	player.global_position.x = terrain.cell_center(terrain.cell_at(player.global_position)).x
	player.velocity = Vector2.ZERO
	await _frames(5)
	var fall_from := terrain.cell_at(player.global_position)
	for dy in range(1, 7):
		terrain.set_block(fall_from + Vector2i(0, dy), -1)
	terrain.set_block(fall_from + Vector2i(0, 7), Terrain.Block.STONE)
	var fall_ticks := Run.ticks
	await _frames(90)
	_check(terrain.cell_at(player.global_position) == fall_from + Vector2i(0, 6) and Run.ticks - fall_ticks == Ticks.MOVE + 5 * Ticks.FALL_ROW
			and Ticks.FALL_ROW * 2 == Ticks.MOVE and Ticks.MOVE == 4 and Ticks.DRILL_HIT == 1,
			"a 6-row fall: the first row a full move, the other 5 half a move each (%d ticks, got %d)" % [Ticks.MOVE + 5 * Ticks.FALL_ROW, Run.ticks - fall_ticks])
	player.heal(player.max_hull())

	# --- Fuel ---
	var fuel_before := player.fuel
	await _frames(30)
	var idle_free := is_equal_approx(player.fuel, fuel_before)
	player._use_fuel(1.0, 1)
	_check(idle_free and is_equal_approx(fuel_before - player.fuel, player.drive_fuel_use) and is_equal_approx(player.drive_fuel_use, 0.5),
			"standing still burns no fuel; driving burns 0.5 a second")
	player.add_fuel(1000.0)
	_check(is_equal_approx(player.fuel, player.max_fuel()), "fuel refills up to max")
	# Drilling costs fuel per hit: a 5-health block at 1 damage/hit = 5 hits = 2.5 fuel.
	player.global_position.x = terrain.cell_center(terrain.cell_at(player.global_position)).x  # centred: no column change mid-test
	player.velocity = Vector2.ZERO
	var clay_cell := terrain.cell_at(player.global_position) + Vector2i.DOWN
	terrain.set_block(clay_cell, Terrain.Block.CLAY)
	await _frames(5)
	player.add_fuel(1000.0)
	var fuel_start := player.fuel
	var dig_ticks := Run.ticks
	Input.action_press(&"dig_down")
	var hits := 0
	while terrain.get_block(clay_cell) == Terrain.Block.CLAY and hits < 600:
		await get_tree().physics_frame
		hits += 1
	Input.action_release(&"dig_down")
	var used := fuel_start - player.fuel
	_check(not terrain.has_block(clay_cell) and absf(used - 2.5) < 0.05, "drilling a 5-health block uses 2.5 fuel: 0.5 a hit (used %.2f)" % used)
	_check(Run.ticks - dig_ticks == 5 * Ticks.DRILL_HIT, "... and 5 drill hits spend %d ticks (%d)" % [5 * Ticks.DRILL_HIT, Run.ticks - dig_ticks])
	await _frames(30)
	# Damage stays on a block when the drill turns away.
	var dented := terrain.cell_at(player.global_position) + Vector2i.DOWN
	terrain.set_block(dented, Terrain.Block.GRANITE)
	await _frames(5)
	player.add_fuel(1000.0)
	Input.action_press(&"dig_down")
	while terrain.damage_at(dented) < 5.0:
		await get_tree().physics_frame
	Input.action_release(&"dig_down")
	var kept := terrain.damage_at(dented)
	await _hold(&"move_left", 0.3)
	await _frames(10)
	_check(terrain.has_block(dented) and is_equal_approx(terrain.damage_at(dented), kept), "damage stays on a block after turning away (%.1f / 16)" % kept)
	fuel_start = player.fuel
	Input.action_press(&"dig_down")
	while terrain.has_block(dented):
		await get_tree().physics_frame
	Input.action_release(&"dig_down")
	var resume_hits := roundi((fuel_start - player.fuel) / player.stats.get_value(&"fuel_per_hit"))
	_check(resume_hits == 16 - roundi(kept), "coming back finishes the block from where it was (%d more hits)" % resume_hits)
	await _frames(30)

	# --- Endless world ---
	var far_ok := true
	for far_x: int in [400, -400, 3000]:
		var far := Vector2i(far_x, 3)
		terrain.ensure_cell(far)
		var solid := 0
		for dx in 8:
			if terrain.is_diggable(far + Vector2i(dx, 0)):
				solid += 1
		far_ok = far_ok and terrain.is_generated(far) and solid >= 6
	_check(far_ok, "no side walls: diggable ground goes on far left and right (x ±400, 3000)")
	var chunks_before := terrain.chunk_count()
	terrain.ensure_area(Rect2i(5000, 0, 64, 16), 1)
	_check(terrain.chunk_count() == chunks_before + 1, "chunk generation can be spread over frames (budget)")

	# --- Terrain streaming & crystal depths ---
	# A 48-column strip around the spawn, 720 rows deep.
	var strip_x := terrain.spawn_cell().x - 24
	terrain.ensure_area(Rect2i(strip_x, terrain.pruned_to(), 48, 720 - terrain.pruned_to()))
	_check(terrain.biome_at(350).display_name != terrain.biome_at(10).display_name, "deeper rows use deeper biomes")
	var found := {}
	var too_shallow := []
	var trail: Array[Vector2i] = [first_artifact]
	for y in range(terrain.pruned_to(), 720):
		for x in range(strip_x, strip_x + 48):
			var block := terrain.get_block(Vector2i(x, y))
			if block == Terrain.Block.ARTIFACT:
				trail.append(Vector2i(x, y))
			if block == -1 or not Terrain.BLOCK_DATA[block].has("item"):
				continue
			var item: StringName = Terrain.BLOCK_DATA[block].item
			found[item] = found.get(item, 0) + 1
			if Items.min_depth(item) > y:
				too_shallow.append("%s@%d" % [item, y])
	_check(too_shallow.is_empty(), "no crystal or ore above its min depth %s" % str(too_shallow.slice(0, 5)))
	var crystals_found := Items.CRYSTALS.filter(func(id: StringName) -> bool: return found.has(id)).size()
	var ores_found := Items.ORES.filter(func(id: StringName) -> bool: return found.has(id)).size()
	_check(Items.CRYSTALS.size() == 8 and crystals_found == 8, "all 8 crystal types generate (%d found)" % crystals_found)
	_check(ores_found == Items.ORES.size(), "all %d ore types generate (%d found)" % [Items.ORES.size(), ores_found])
	print("      resources in 720 m: ", found, "  artifacts: ", trail.size())
	_check(trail_starts_below_spawn, "the first artifact is right below the spawn")

	# Clear columns: no caves or bedrock, so you can always dig straight down. No fuel caches anywhere.
	var spawn_x := terrain.cell_at(terrain.spawn_position()).x
	_check(terrain.is_clear_column(spawn_x), "the spawn column is a clear column")
	var columns := 0
	var stray_fuel := 0
	var worst := ""
	for x in range(strip_x, strip_x + 48):
		for y in range(1, 720):
			if terrain.get_block(Vector2i(x, y)) == Terrain.Block.FUEL:
				stray_fuel += 1
		if not terrain.is_clear_column(x):
			continue
		columns += 1
		for y in range(1, GUARANTEED_ROWS):
			var cell := Vector2i(x, y)
			var block := terrain.get_block(cell)
			if block == -1:
				if y > 10 and not terrain.is_shop_cell(cell):  # the test's own shaft is near the top
					worst = "x%d y%d is a cave" % [x, y]
					break
				continue
			if not terrain.is_diggable(cell) and not terrain.is_npc_floor(cell):
				worst = "x%d y%d blocked (%d)" % [x, y, block]
				break
	_check(columns >= 5 and worst == "", "clear columns have no caves or bedrock down to %d m (%d columns) %s" % [GUARANTEED_ROWS, columns, worst])
	_check(stray_fuel == 0, "no fuel caches in the ground (fuel comes from gas stations)")
	var tough_cell := Vector2i(-300, 300)
	terrain.ensure_cell(tough_cell)
	terrain.set_block(tough_cell, Terrain.Block.OBSIDIAN)
	_check(terrain.health(tough_cell) == 36, "obsidian takes 36 damage at any depth (no depth multiplier)")
	terrain.set_block(tough_cell, Terrain.Block.STONE)
	var deep_blocks := {}
	for biome in terrain.biomes:
		for block: int in biome.block_weights:
			deep_blocks[block] = mini(deep_blocks.get(block, 1 << 30), biome.start_depth)
	_check(deep_blocks.get(Terrain.Block.BASALT, 0) >= 150 and deep_blocks.get(Terrain.Block.OBSIDIAN, 0) >= 300, "basalt and obsidian only deep down")
	var artifacts_ok := true
	var columns_used := {}
	for i in range(1, trail.size()):
		artifacts_ok = artifacts_ok and not terrain.is_clear_column(trail[i].x) and trail[i].y >= Terrain.ARTIFACT_MIN_ROW
		columns_used[trail[i].x] = true
	_check(artifacts_ok, "artifacts never sit in clear columns or near the top")
	var relic_gap_ok := true
	for i in trail.size():
		for j in range(i + 1, trail.size()):
			relic_gap_ok = relic_gap_ok and Vector2(trail[i] - trail[j]).length() >= Terrain.ARTIFACT_MIN_GAP
	_check(relic_gap_ok, "no two relic blocks closer than %d cells" % Terrain.ARTIFACT_MIN_GAP)
	_check(trail.size() >= 45 and trail.size() <= 100, "artifacts about every 10 m in 48 columns (%d in 720 m)" % trail.size())
	_check(columns_used.size() > trail.size() / 3, "artifacts are scattered at random columns (%d columns)" % columns_used.size())
	var ore_total := 0
	var crystal_total := 0
	for id: StringName in found:
		if Items.DATA[id].material == &"ore":
			ore_total += found[id]
		else:
			crystal_total += found[id]
	var ratio := crystal_total / float(ore_total)
	_check(ratio > 0.35 and ratio < 0.65, "crystals ~half as common as ores (%d vs %d, %.2f)" % [crystal_total, ore_total, ratio])

	# --- Artifacts ---
	var plain_cell := terrain.cell_at(player.global_position) + Vector2i(0, 6)
	var money_plain := Run.money
	for b in [Terrain.Block.DIRT, Terrain.Block.STONE, Terrain.Block.GRANITE, Terrain.Block.CLAY]:
		terrain.set_block(plain_cell, b)
		terrain.remove_block(plain_cell, &"skill")
	_check(Run.money == money_plain, "without relics dirt, clay, stone and granite pay nothing")
	_check(not "level" in Run and not "xp" in Run, "no XP or levels in a run")
	var all_artifacts := ArtifactManager.for_machine(player)
	var shared := Artifacts.all().filter(func(data: ArtifactData) -> bool: return data.machine == &"")
	var basic_only := Artifacts.all().filter(func(data: ArtifactData) -> bool: return data.machine == &"basic")
	_check(Artifacts.all().size() == 41 and shared.size() == 32 and basic_only.size() == 9 and all_artifacts.size() == 41,
			"relics: 32 for every machine + 9 Basic-only (Basic can find %d)" % all_artifacts.size())
	_check(shared.all(func(data: ArtifactData) -> bool: return data.item == &"" and not String(data.stat).trim_prefix("value_").trim_prefix("base_").trim_prefix("double_") in Items.DATA),
			"no shared relic boosts a single ore or crystal (those are the Miner's and the machine's own)")
	var ids := {}
	var forms := {}
	var per_rarity := {}
	for data in Artifacts.all():
		ids[data.id] = true
		forms[data.form] = true
		var key := "%s_%d" % [data.machine, data.rarity]
		per_rarity[key] = per_rarity.get(key, 0) + 1
	_check(ids.size() == Artifacts.all().size() and forms.size() == Artifacts.all().size(), "every artifact is unique and has its own look")
	var tiers_ok := true
	for rarity in ArtifactData.Rarity.values():
		tiers_ok = tiers_ok and per_rarity.get("_%d" % rarity) == (12 if rarity == ArtifactData.Rarity.RARE else 10) and per_rarity.get("basic_%d" % rarity) == 3
	_check(tiers_ok, "10 common, 12 rare and 10 legendary shared relics; 3 / 3 / 3 Basic ones")
	var by_tier := {
		ArtifactData.Rarity.COMMON: [&"gravedigger_shovel", &"rock_crusher", &"canary_cage", &"emergency_kit", &"miners_lamp", &"cutters_loupe",
				&"welding_torch", &"scrap_satchel", &"crash_helmet", &"raffle_ticket", &"lucky_dice", &"gold_pan", &"coal_stoker"],
		ArtifactData.Rarity.RARE: [&"junk_totem", &"crystal_jar", &"idol_scale", &"five_year_warranty", &"miners_bell", &"hagglers_horn",
				&"cargo_compactor", &"loyalty_card", &"restock_token", &"tip_jar", &"safecrackers_stethoscope", &"bottomless_sack", &"gas_card", &"twin_nugget_charm", &"gold_hopper"],
		ArtifactData.Rarity.LEGENDARY: [&"molten_blower", &"mother_lode_map", &"rigged_wheel", &"xray_goggles", &"old_miners_pick",
				&"all_seeing_eye", &"phoenix_feather", &"twin_gift", &"encore_horn", &"echo_idol", &"gold_reserve", &"midas_touch", &"alchemists_carburetor"],
	}
	var rarity_ok := true
	for data in Artifacts.all():
		rarity_ok = rarity_ok and (by_tier[data.rarity] as Array).has(data.id) and (data.add != 0.0 or data.mult != 0.0) and data.description != ""
	_check(rarity_ok, "each relic is in its tier and does something")
	var relic_machine: MachineData = player.machine.duplicate()
	relic_machine.id = &"test_other"
	var machine_saved := player.machine
	player.machine = relic_machine
	var other_pool := artifacts.available()
	player.machine = machine_saved
	_check(other_pool.size() > 0 and other_pool.all(func(data: ArtifactData) -> bool: return data.machine == &"") and ArtifactManager.for_machine(player).size() == 41,
			"another machine never finds Basic's relics (Gas Card, Lucky Dice, ...)")
	var echo_idol := Artifacts.find(&"echo_idol")
	Artifacts.all().erase(echo_idol)  # back before its own check
	for cell: Vector2i in artifacts.blocks:
		if artifacts.blocks[cell] == echo_idol:
			artifacts._assign(cell)
	var generated_ok := not artifacts.blocks.is_empty()
	for cell: Vector2i in artifacts.blocks:
		var held: ArtifactData = artifacts.blocks[cell]
		generated_ok = generated_ok and terrain.get_block(cell) == Terrain.Block.ARTIFACT and held != null \
				and relic_blocks.icon_at(cell) != null and relic_blocks.icon_at(cell).data == held
	_check(generated_ok, "every generated artifact block holds an artifact and is drawn as it (%d blocks)" % artifacts.blocks.size())
	var probe := terrain.cell_at(player.global_position) + Vector2i(0, 6)
	var drops: Drops = game.get_node("Drops")
	var money_before := Run.money
	terrain.set_block(probe, Terrain.Block.ARTIFACT)
	var shown := artifacts.at(probe)
	_check(shown != null and relic_blocks.icon_at(probe).data == shown, "a new artifact block shows its artifact in the world (%s)" % shown.display_name)
	terrain.remove_block(probe, &"skill")
	await _frames(2)
	_check(Run.artifacts == 0 and artifacts.owned.is_empty() and drops.relic_count() == 1 and artifacts.loose == [shown] and not artifact_screen.is_open(),
			"a dug artifact drops as a pickup (not owned until picked up)")
	var loose_unique := true
	for i in 50:
		loose_unique = loose_unique and artifacts.roll() != shown
	_check(loose_unique, "... and no other block can show it meanwhile")
	var hold_room := player.stats.get_value(&"cargo") - Run.cargo_count()
	player.stats.add_modifier(&"cargo", -hold_room, 0.0, &"test_full_hold")
	var car_home := player.global_position
	player.global_position = drops.to_global(drops._drops[drops._drops.size() - 1].pos)
	player.velocity = Vector2.ZERO
	await get_tree().create_timer(Drops.PICKUP_DELAY + 0.1).timeout
	await _frames(2)
	player.global_position = car_home
	player.velocity = Vector2.ZERO
	player.stats.remove_source(&"test_full_hold")
	_check(Run.artifacts == 1 and artifacts.owned.size() == 1 and Run.money == money_before and drops.relic_count() == 0,
			"driving into it picks it up, even with a full hold (and pays no money)")
	var eaten := artifacts.roll()
	var eaten_at := terrain.cell_center(probe + Vector2i(3, 0))
	artifacts.loose.append(eaten)
	drops.spawn_relic(eaten, eaten_at)
	drops.eat_in(Rect2(eaten_at - Vector2(60, 60), Vector2(120, 120)))
	_check(drops.relic_count() == 0 and not artifacts.loose.has(eaten) and artifacts.available().has(eaten), "a relic pickup the worm eats goes back to the pool")
	var first: ArtifactData = artifacts.owned[0]
	_check(first == shown and relic_blocks.icon_at(probe) == null, "digging grants exactly the artifact the block showed")
	_check(artifact_screen.is_open() and get_tree().paused and artifact_screen.current() == first, "the artifact is revealed and the game paused (%s, %s)" % [first.display_name, first.rarity_name()])
	_check(is_equal_approx(player.stats.get_value(first.stat), (player.stats.get_base(first.stat) + first.add) * (1.0 + first.mult)), "its bonus applies (%s)" % first.description)
	_check(hud.relic_count() == 1, "the HUD shelf shows it")
	await get_tree().create_timer(ArtifactScreen.INPUT_DELAY + 0.1, true).timeout
	artifact_screen.claim()
	await _frames(2)
	_check(not get_tree().paused and not artifact_screen.is_open(), "claiming closes the reveal and resumes")
	# HUD cards: tap a relic or the cargo hopper for a card (game paused).
	var popup: HudPopup = hud.popup()
	hud.open_relic(0)
	var relic_card: bool = popup.is_open() and get_tree().paused
	popup.close()
	Run.add_item(&"copper", 3)
	hud.open_cargo()
	var cargo_card: bool = popup.is_open() and get_tree().paused
	popup.close()
	Run.take_inventory()
	_check(relic_card and cargo_card and not popup.is_open() and not get_tree().paused, "tapping a relic or the cargo opens its card (paused); closing resumes")
	var options_taps := [0]
	hud.options_pressed.connect(func() -> void: options_taps[0] += 1)
	var options_button: Button = hud.options_button()
	options_button.pressed.emit()
	_check(options_taps[0] == 1 and options_button.is_visible_in_tree() and not get_tree().paused, "the options button sits in the HUD and taps (no options screen yet)")
	for i in 2:
		terrain.set_block(probe, Terrain.Block.ARTIFACT)
		terrain.remove_block(probe, &"skill")
	drops.collect_relics()
	await get_tree().create_timer(ArtifactScreen.INPUT_DELAY + 0.1, true).timeout
	artifact_screen.claim()
	await get_tree().create_timer(ArtifactScreen.INPUT_DELAY + 0.1, true).timeout
	var second_open := artifact_screen.is_open()
	artifact_screen.claim()
	await _frames(2)
	_check(Run.artifacts == 3 and artifacts.owned.size() == 3 and second_open and not artifact_screen.is_open() and not get_tree().paused, "two artifacts at once are revealed one after another")
	var owned_ids := {}
	for data in artifacts.owned:
		owned_ids[data.id] = true
	var rolls_ok := true
	for i in 200:
		var rolled := artifacts.roll()
		rolls_ok = rolls_ok and rolled != null and not artifacts.has(rolled.id)
	_check(owned_ids.size() == 3 and rolls_ok, "artifacts never repeat in a run")
	var duplicates_ok := true
	for cell: Vector2i in artifacts.blocks:
		duplicates_ok = duplicates_ok and artifacts.blocks[cell] != null and not artifacts.has(artifacts.blocks[cell].id)
	_check(duplicates_ok, "every block shows an artifact not owned yet (no plain relics while any are left)")
	terrain.set_block(probe, Terrain.Block.ARTIFACT)
	terrain.set_block(probe, -1)
	await _frames(1)
	_check(not artifacts.blocks.has(probe) and relic_blocks.icon_at(probe) == null, "an artifact block destroyed without digging gives its artifact back")
	# Echo Idol: the next 2 artifacts found each bring another (same rarity or lower).
	Artifacts.all().append(echo_idol)
	artifacts.grant(echo_idol)
	var echo_ok := artifacts.echo_left == Artifacts.ECHO_FINDS
	var owned_before_echo := artifacts.owned.size()
	var echo_rare := artifacts.roll_at_most(ArtifactData.Rarity.RARE)
	while echo_rare != null and echo_rare.rarity != ArtifactData.Rarity.RARE:
		echo_rare = artifacts.roll_at_most(ArtifactData.Rarity.RARE)
	game._collect_artifact(echo_rare, player.global_position)
	var echo_extra: ArtifactData = artifacts.owned[-1]
	echo_ok = echo_ok and artifacts.owned.size() == owned_before_echo + 2 and echo_extra != echo_rare and echo_extra.rarity <= ArtifactData.Rarity.RARE
	game._collect_artifact(artifacts.roll_at_most(ArtifactData.Rarity.COMMON), player.global_position)
	echo_ok = echo_ok and artifacts.owned.size() == owned_before_echo + 4 and artifacts.owned[-1].rarity == ArtifactData.Rarity.COMMON
	game._collect_artifact(artifacts.roll_at_most(ArtifactData.Rarity.COMMON), player.global_position)
	echo_ok = echo_ok and artifacts.owned.size() == owned_before_echo + 5 and artifacts.echo_left == 0
	_check(echo_ok, "Echo Idol: the next %d artifacts found each bring another one of the same rarity or lower, then no more" % Artifacts.ECHO_FINDS)
	artifact_screen.close()
	get_tree().paused = false
	_cheat("All artifacts")
	await _frames(1)
	var all_plain := artifacts.blocks.values().all(func(held) -> bool: return held == null)
	_check(all_plain and relic_blocks.get_child_count() == 0, "with every artifact owned, blocks become plain relics")
	await _frames(2)
	_check(artifacts.owned.size() == all_artifacts.size() and artifacts.roll() == null and hud.relic_count() == all_artifacts.size(), "all %d artifacts collected and on the HUD shelf" % all_artifacts.size())
	# Relics that would make the checks below random or off are cancelled
	# (test_neutral); their own checks switch them back on.
	for pair: Array in [[&"phoenix", -1.0], [&"midas_chance", -1.0], [&"carburetor_fuel", -Artifacts.CARBURETOR_FUEL],
			[&"gold_reserve", -Artifacts.RESERVE_FUEL], [&"fuel_per_coal", -Artifacts.STOKER_FUEL], [&"relic_repair", -Artifacts.TORCH_REPAIR],
			[&"cargo", -Artifacts.SATCHEL_CARGO], [&"gold_cargo_free", -1.0], [&"double_gold", -Artifacts.TWIN_NUGGET_CHANCE],
			[&"shop_tip", -Artifacts.TIP_PER_SHOP], [&"shop_restock", -1.0], [&"wheel_raffle", -1.0], [&"wheel_rigged", -1.0],
			[&"miner_foil_all", -1.0], [&"miner_picks_extra", -1.0], [&"eye_sight", -1.0], [&"relic_compass", -1.0], [&"games_double", -1.0], [&"vault_double", -1.0], [&"grab_double", -1.0]]:
		player.stats.add_modifier(pair[0], pair[1], 0.0, &"test_neutral")
	player.stats.add_modifier(&"fall_damage", 0.0, Artifacts.HELMET_SAVE, &"test_neutral")
	player.stats.add_modifier(&"value_gold", 0.0, -Artifacts.GOLD_PAN_MULT, &"test_neutral")
	money_before = Run.money
	player.stats.add_modifier(&"lucky_chance", -1.0, 0.0, &"test_scrap_luck")  # Lucky Dice is owned
	player.stats.add_modifier(&"coal_chance", -1.0, 0.0, &"test_scrap_luck")  # ... and the Canary Cage
	terrain.set_block(probe, Terrain.Block.ARTIFACT)
	terrain.remove_block(probe, &"skill")
	player.stats.remove_source(&"test_scrap_luck")
	drops.collect_relics()
	await _frames(2)
	_check(Run.money == money_before + ArtifactManager.SPARE_VALUE and not artifact_screen.is_open(), "with every artifact owned, a relic sells for scrap ($%d)" % ArtifactManager.SPARE_VALUE)

	# Relic showcase cheat layout (the cheat itself reloads the scene).
	var cheat_labels := Dev._cheats.map(func(cheat) -> String: return cheat.label)
	var floor_cell := terrain.spawn_cell() + Vector2i.DOWN
	var saved := {}
	for dy in all_artifacts.size():
		saved[floor_cell + Vector2i(0, dy)] = terrain.get_block(floor_cell + Vector2i(0, dy))
	game._lay_out_showcase()
	var showcase_ok := true
	var shown_ids := {}
	for cell: Vector2i in saved:
		var held := artifacts.at(cell)
		if held != null and terrain.get_block(cell) == Terrain.Block.ARTIFACT and relic_blocks.icon_at(cell) != null:
			shown_ids[held.id] = true
	showcase_ok = shown_ids.size() == all_artifacts.size()
	for cell: Vector2i in saved:
		terrain.set_block(cell, saved[cell])
	await _frames(1)
	_check(cheat_labels.has("Relic showcase (restart)") and showcase_ok, "relic showcase stacks all %d artifacts straight down under the spawn" % shown_ids.size())

	# --- Money from mining (every artifact owned) ---
	# Lucky Dice: a sure win, then no luck at all so the sums below are exact.
	player.stats.add_modifier(&"lucky_chance", 1.0, 0.0, &"test_luck")
	terrain.set_block(probe, Terrain.Block.DIRT)
	money_before = Run.money
	var drops_before_luck := drops.count()
	terrain.remove_block(probe, &"skill")
	_check(drops.count() == drops_before_luck + 1 and drops._drops[-1].item == &"gold" and Run.money - money_before == roundi(Artifacts.SOIL_MONEY),
			"Lucky Dice: a lucky block drops a gold nugget (and the shovel still pays $%d)" % Artifacts.SOIL_MONEY)
	player.stats.remove_source(&"test_luck")
	player.stats.add_modifier(&"lucky_chance", -1.0, 0.0, &"test_luck")
	# Canary Cage: only stone drops coal.
	player.stats.add_modifier(&"coal_chance", 1.0, 0.0, &"test_canary")
	drops._drops.clear()
	terrain.set_block(probe, Terrain.Block.DIRT)
	terrain.remove_block(probe, &"skill")
	var canary_dirt := drops.count()
	terrain.set_block(probe, Terrain.Block.STONE)
	terrain.remove_block(probe, &"skill")
	_check(canary_dirt == 0 and drops.count() == 1 and drops._drops[-1].item == &"coal" and is_equal_approx(Artifacts.COAL_CHANCE, 0.1),
			"Canary Cage: a stone block has a 10% chance to drop a lump of coal (dirt never does)")
	player.stats.remove_source(&"test_canary")
	player.stats.add_modifier(&"coal_chance", -1.0, 0.0, &"test_luck")
	drops._drops.clear()  # ore dug by earlier steps may be lying around or carried
	Run.take_inventory()
	player.stats.add_modifier(&"gem_double", -1.0, 0.0, &"test_no_idol")  # Idol Scale is owned: no second gem here
	terrain.set_block(probe, Terrain.Block.RUBY)
	money_before = Run.money
	terrain.remove_block(probe, &"skill")
	_check(drops.count() == 1 and Run.money == money_before + roundi(Artifacts.ROCK_MONEY), "a mined ore drops as a pickup; only the Rock Crusher pays (ruby sits in rock: +$%d)" % Artifacts.ROCK_MONEY)
	money_before = Run.money
	drops.collect_all()
	_check(Run.inventory == {&"ruby": 1} and Run.money == money_before, "picking it up puts it in the inventory (still no money)")
	shop.sell_all()
	_check(Run.money - money_before == roundi(100 * 1.2 * 1.5 * 1.5), "ruby pays 100 +20%% (Cutter's Loupe) x1.5 (Crystal Jar) x1.5 (Molten Blower) = $270 (got $%d)" % (Run.money - money_before))
	money_before = Run.money
	player.stats.add_modifier(&"double_gold", -0.5, 0.0, &"test_no_double")  # one gold for the sums
	terrain.set_block(probe, Terrain.Block.GOLD)
	terrain.remove_block(probe, &"skill")
	drops.collect_all()
	player.stats.remove_source(&"test_no_double")
	var gold_sale := shop.sell_all()
	_check(gold_sale.size() == 1 and gold_sale[0].count == 1 and Run.cargo_count() == 0, "selling empties the inventory")
	# Idol Scale: a crystal can drop a second gem.
	player.stats.remove_source(&"test_no_idol")
	player.stats.add_modifier(&"gem_double", 1.0 - player.stats.get_value(&"gem_double"), 0.0, &"test_idol")  # exactly 100%
	terrain.set_block(probe, Terrain.Block.QUARTZ)
	terrain.remove_block(probe, &"skill")
	_check(drops.count() == 2, "Idol Scale: a lucky crystal drops two gems")
	player.stats.remove_source(&"test_idol")
	player.stats.add_modifier(&"gem_double", -1.0, 0.0, &"test_idol")
	terrain.set_block(probe, Terrain.Block.QUARTZ)
	terrain.remove_block(probe, &"skill")
	_check(drops.count() == 3, "... an unlucky one just one")
	player.stats.remove_source(&"test_idol")
	drops._drops.clear()
	money_before += roundi(Artifacts.ROCK_MONEY) + 2 * roundi(Artifacts.SOIL_MONEY)  # gold in rock, two quartz in dirt
	_check(Run.money - money_before == roundi(50 * 1.2 * 1.5 * 1.5), "Basic: gold pays 50 +20%% (Miner's Lamp) x1.5 x1.5 = $135 (got $%d)" % (Run.money - money_before))
	# Basic: gold can drop twice (double_gold); over 100% one more for sure.
	player.stats.add_modifier(&"double_gold", 0.5, 0.0, &"test_double")
	terrain.set_block(probe, Terrain.Block.GOLD)
	terrain.remove_block(probe, &"skill")
	var sure_two := drops.count()
	player.stats.add_modifier(&"double_gold", 0.5, 0.0, &"test_double_more")
	for i in 20:
		terrain.set_block(probe, Terrain.Block.GOLD)
		terrain.remove_block(probe, &"skill")
	player.stats.remove_source(&"test_double")
	player.stats.remove_source(&"test_double_more")
	var many := drops.count() - sure_two
	_check(sure_two == 2 and many > 40 and many < 60, "double_gold 100%%: gold drops two; 150%%: two plus a 50%% third (%d from 20)" % many)
	drops._drops.clear()
	money_before = Run.money
	for b in [Terrain.Block.DIRT, Terrain.Block.STONE, Terrain.Block.GRANITE, Terrain.Block.CLAY]:
		terrain.set_block(probe, b)
		terrain.remove_block(probe, &"skill")
	_check(Run.money == money_before + 2 * roundi(Artifacts.SOIL_MONEY) + 2 * roundi(Artifacts.ROCK_MONEY), "with Gravedigger Shovel and Rock Crusher, dirt and clay pay $%d, stone and granite $%d" % [Artifacts.SOIL_MONEY, Artifacts.ROCK_MONEY])
	money_before = Run.money
	for b in [Terrain.Block.COAL, Terrain.Block.QUARTZ]:
		terrain.set_block(probe, b)
		terrain.remove_block(probe, &"skill")
	_check(Run.money == money_before + roundi(Artifacts.ROCK_MONEY) + roundi(Artifacts.SOIL_MONEY), "ore in stone pays the Rock Crusher, a gem in dirt the Gravedigger Shovel")
	drops._drops.clear()
	player.stats.remove_source(&"test_luck")
	# No luck from here on, so money sums stay exact (Lucky Dice is owned).
	player.stats.add_modifier(&"lucky_chance", -1.0, 0.0, &"test_no_luck")
	player.stats.add_modifier(&"coal_chance", -1.0, 0.0, &"test_no_luck")
	# Drops: fall and rest on the ground, picked up by touching the car,
	# pulled in from range by the Magnet.
	var car_cell := terrain.cell_at(player.global_position)
	var far_cell := car_cell + Vector2i(3, 0)
	for x in range(car_cell.x + 1, car_cell.x + 5):
		terrain.set_block(Vector2i(x, car_cell.y), -1)
		terrain.set_block(Vector2i(x, car_cell.y + 1), Terrain.Block.STONE)
	drops.spawn(&"gold", terrain.cell_center(far_cell))
	await _frames(60)
	var rest_y := terrain.cell_center(far_cell).y + Terrain.BLOCK_SIZE / 2.0 - Drops.RADIUS
	_check(drops.count() == 1 and absf(drops._drops[0].pos.y - rest_y) < 2.0, "a drop falls and rests on the floor 3 blocks away")
	money_before = Run.money
	player.stats.add_modifier(&"magnet_range", 3.0, 0.0, &"test_magnet")
	await _frames(40)
	_check(drops.count() == 0 and Run.inventory.get(&"gold", 0) == 1, "the Magnet (3 levels) pulls it in from 3 blocks into the inventory")
	player.stats.remove_source(&"test_magnet")
	drops.spawn(&"gold", terrain.cell_center(car_cell) + Vector2(0, -10))
	await _frames(30)
	_check(drops.count() == 0, "touching a drop picks it up")
	# A full cargo hold leaves drops lying.
	Run.add_item(&"coal", int(player.stats.get_value(&"cargo")) - Run.cargo_count())
	drops.spawn(&"gold", terrain.cell_center(car_cell) + Vector2(0, -10))
	await _frames(30)
	_check(drops.count() == 1, "with a full cargo hold a drop stays on the ground")
	drops._drops.clear()
	Run.take_inventory()
	drops.spawn(&"gold", terrain.cell_center(worm.head))
	await _frames(2)
	_check(drops.count() == 0, "the worm eats drops its head passes over")
	terrain.set_block(probe, Terrain.Block.STONE)
	var rock_before := player.drill_damage(probe)
	player.stats.add_modifier(&"dig_rock", 5.0, 0.0, &"test")
	var rock_after := player.drill_damage(probe)
	terrain.set_block(probe, Terrain.Block.DIRT)
	var soil_speed := player.drill_damage(probe)
	player.stats.remove_source(&"test")
	_check(rock_after > rock_before and is_equal_approx(player.drill_damage(probe), soil_speed), "drill damage bonus applies per material")
	terrain.set_block(probe, -1)

	_check(not ClassDB.class_exists(&"GameEvent") and not ResourceLoader.exists("res://scripts/events/game_event.gd"), "no event system")

	# --- Machine without fuel ---
	var electric := MachineData.new()
	electric.id = &"test_electric"
	electric.uses_fuel = false
	player.apply_machine(electric)
	var fuel_fixed := player.fuel
	await _hold(&"move_right", 0.3)
	player.add_fuel(30.0)
	_check(not player.uses_fuel and is_equal_approx(player.fuel, fuel_fixed) and not player.is_dead, "a machine without fuel never drains or refuels")
	player.apply_machine(MachineData.find(&"basic"))
	_check(player.uses_fuel, "switching back to Basic uses fuel again")

	# --- Shop caves ---
	var in_strip := terrain.shops.filter(func(r: Rect2i) -> bool: return r.position.x >= strip_x and r.end.x <= strip_x + 48 and r.end.y < 720)
	var shops_ok := in_strip.size() >= 50
	var cave_widths := {}
	for rect: Rect2i in in_strip:
		shops_ok = shops_ok and rect.size == Vector2i.ONE and terrain.is_clear_column(rect.position.x) \
				and (rect.position.y - Terrain.SHOP_FIRST_ROW - Terrain.SHOP_ROW) % Terrain.SHOP_SPACING == 0
		var cave := terrain.shop_cave(rect)
		var cave_cols := Terrain.cave_columns(cave)
		cave_widths[cave_cols.size()] = true
		shops_ok = shops_ok and cave.has(rect.position) and cave_cols.size() >= 4 and cave_cols.size() <= Terrain.CAVE_MAX_SIDE * 2 + 1
		for cell in cave:
			shops_ok = shops_ok and not terrain.has_block(cell) and cell.y <= rect.position.y
		for x in cave_cols:
			var under := Vector2i(x, rect.position.y + 1)
			if x == rect.position.x:
				shops_ok = shops_ok and terrain.get_block(under) == Terrain.Block.BEDROCK and terrain.is_npc_floor(under) and not terrain.is_diggable(under)
			else:
				shops_ok = shops_ok and terrain.is_diggable(under)
	var shallowest := terrain.shops[0]
	for rect in terrain.shops:
		if rect.position.y < shallowest.position.y:
			shallowest = rect
	_check(shallowest.position.y >= 30, "no shop before 30 m (first at %d m)" % shallowest.position.y)
	_check(cave_widths.size() >= 3, "shop caves come in different shapes (widths %s)" % str(cave_widths.keys()))
	_check(shops_ok, "a shop (seller in one tile of a small random cave) every %d m in every %d columns, on clear columns, open inside, bedrock under the seller, the rest of the floor diggable (%d in 48 x 720 m)" % [Terrain.SHOP_SPACING, Terrain.SHOP_SEGMENT, in_strip.size()])
	# All-Seeing Eyes: a totem on an unbreakable plinth in a small cave.
	var strip_chunks := range(Terrain.chunk_of(Vector2i(strip_x, 0)).x, Terrain.chunk_of(Vector2i(strip_x + 47, 0)).x + 1)
	var eyes: Array[Vector2i] = []
	var eye_caves: Array = []
	var eyes_ok := true
	for cy in range(0, 45):
		for cx: int in strip_chunks:
			var chunk := Vector2i(cx, cy)
			var base := terrain.eye_cell(chunk)
			if base == Terrain.NO_CELL:
				continue
			var cave := terrain.eye_cave(chunk)
			eyes.append(base)
			eye_caves.append(cave)
			eyes_ok = eyes_ok and terrain.get_block(base) == Terrain.Block.EYE and not terrain.is_diggable(base) \
					and base.y >= Terrain.EYE_MIN_ROW and cave.has(base + Vector2i.UP) and Terrain.chunk_of(base) == chunk
			for cell: Vector2i in cave:
				eyes_ok = eyes_ok and not terrain.has_block(cell) and not terrain.is_clear_column(cell.x) and Terrain.chunk_of(cell) == chunk
	_check(eyes.size() >= 3 and eyes_ok, "All-Seeing Eye totems: on unbreakable plinths in small open caves, never in clear columns (%d in ~64 x 720 m)" % eyes.size())
	var eye_camera: Camera2D = game.get_node("Player/Camera2D")
	var eye: Vector2i = eyes[0]
	player.global_position = terrain.cell_center(eye + Vector2i.UP)
	player.velocity = Vector2.ZERO
	await _frames(90)
	var eye_zoom := eye_camera.zoom.x
	var beside := eye.x + 1 if Terrain.cave_columns(eye_caves[0]).has(eye.x + 1) else eye.x - 1
	player.global_position = terrain.cell_center(Vector2i(beside, eye.y - 1)) + Vector2(0, -2)
	await _frames(90)
	_check(is_equal_approx(eye_zoom, 0.5) and is_equal_approx(eye_camera.zoom.x, 1.0), "standing at the totem zooms out to x0.5, stepping off zooms back (x%s)" % String.num(eye_zoom, 2))
	_check(terrain.get_block(eye) == Terrain.Block.EYE, "the totem stays after you leave")
	# --- The new relics (every artifact is owned; test_neutral cancels the
	# ones below, each check switches its own back on) ---
	var compass: Compass = game.get_node("Compass")
	# All-Seeing Eye: stepping onto an eye pans to the nearest other eye below and points at it.
	player.stats.add_modifier(&"eye_sight", 1.0, 0.0, &"test_eye")
	player.global_position = terrain.cell_center(eye + Vector2i.UP)
	player.velocity = Vector2.ZERO
	await _frames(20)
	var next_eye := compass.eye_target
	var panning: bool = game._eye_pan != null and game._eye_pan.is_running() and eye_camera.offset.length() > 1.0
	var closest_ok: bool = next_eye != Terrain.NO_CELL and next_eye != eye and next_eye.y >= eye.y
	for other: Vector2i in eyes:
		if other != eye and other.y >= eye.y + 1:
			closest_ok = closest_ok and Vector2(next_eye - (eye + Vector2i.UP)).length() <= Vector2(other - (eye + Vector2i.UP)).length() + 0.01
	_check(closest_ok and panning and compass.targets().has("eye"),
			"All-Seeing Eye: an eye totem pans the camera to the nearest other eye below, and an arrow points to it (%s)" % next_eye)
	game._eye_pan.kill()
	eye_camera.offset = Vector2.ZERO
	compass.eye_target = Terrain.NO_CELL
	player.global_position = terrain.cell_center(Vector2i(beside, eye.y - 1)) + Vector2(0, -2)
	await _frames(5)
	player.stats.remove_source(&"test_eye")
	# Mother Lode Map: an arrow to the nearest relic block below.
	player.stats.add_modifier(&"relic_compass", 1.0, 0.0, &"test_map")
	var map_from := terrain.cell_at(player.global_position)
	var relic_aim := compass.nearest_relic(map_from)
	var nearest_known := INF
	for cell: Vector2i in artifacts.blocks:
		if cell.y >= map_from.y:
			nearest_known = minf(nearest_known, Vector2(cell - map_from).length())
	_check(relic_aim != Terrain.NO_CELL and relic_aim.y >= map_from.y and (not terrain.is_generated(relic_aim) or terrain.get_block(relic_aim) == Terrain.Block.ARTIFACT)
			and Vector2(relic_aim - map_from).length() <= nearest_known + 0.01 and compass.targets().has("relic"),
			"Mother Lode Map: an arrow points to the nearest relic block below")
	player.stats.remove_source(&"test_map")
	var spot := map_from + Vector2i(4, 4)
	terrain.ensure_area(Rect2i(spot - Vector2i(2, 2), Vector2i(5, 5)))
	var spot_was := terrain.get_block(spot)  # put back after the digging checks
	drops._drops.clear()
	# Welding Torch: a relic block dug repairs 20 hull.
	player.stats.add_modifier(&"relic_repair", Artifacts.TORCH_REPAIR, 0.0, &"test_torch")
	player.hull = 50.0
	terrain.set_block(spot, Terrain.Block.ARTIFACT)
	terrain.remove_block(spot, &"skill")
	player.stats.remove_source(&"test_torch")
	_check(is_equal_approx(player.hull, 50.0 + Artifacts.TORCH_REPAIR), "Welding Torch: a relic block dug repairs %d hull" % roundi(Artifacts.TORCH_REPAIR))
	drops.collect_relics()
	await _frames(2)
	player.hull = player.max_hull()
	# Coal Stoker: mining coal gives fuel.
	player.stats.add_modifier(&"fuel_per_coal", Artifacts.STOKER_FUEL, 0.0, &"test_stoker")
	player.fuel = 100.0
	terrain.set_block(spot, Terrain.Block.COAL)
	terrain.remove_block(spot, &"skill")
	player.stats.remove_source(&"test_stoker")
	_check(is_equal_approx(player.fuel, 100.0 + Artifacts.STOKER_FUEL), "Coal Stoker: a coal ore mined gives +%d fuel" % roundi(Artifacts.STOKER_FUEL))
	# Midas Touch: an ore drops as gold (sure here), a crystal never.
	player.stats.add_modifier(&"midas_chance", 2.0, 0.0, &"test_midas")
	drops._drops.clear()
	terrain.set_block(spot, Terrain.Block.IRON)
	terrain.remove_block(spot, &"skill")
	var midas_ore: StringName = drops._drops[-1].item if drops.count() > 0 else &""
	terrain.set_block(spot, Terrain.Block.QUARTZ)
	terrain.remove_block(spot, &"skill")
	var midas_gem: StringName = drops._drops[-1].item if drops.count() > 0 else &""
	player.stats.remove_source(&"test_midas")
	drops._drops.clear()
	_check(midas_ore == &"gold" and midas_gem == &"quartz", "Midas Touch: a mined ore can drop as gold (crystals never do)")
	# Gold Pick (part): gold ore breaks in one hit.
	terrain.set_block(spot, Terrain.Block.GOLD)
	var gold_health := terrain.health(spot)
	var gold_hit_plain := player.drill_damage(spot)
	player.stats.add_modifier(&"gold_pick", 1.0, 0.0, &"test_pick")
	var picked_hit := player.drill_damage(spot)
	player.stats.remove_source(&"test_pick")
	terrain.set_block(spot, spot_was)
	_check(gold_hit_plain < gold_health and is_equal_approx(picked_hit, float(gold_health)),
			"Gold Pick: gold ore breaks in one hit (%.1f -> %.1f damage of %d)" % [gold_hit_plain, picked_hit, gold_health])
	# Gold Hopper: gold takes no cargo room.
	Run.take_inventory()
	Run.add_item(&"gold", 5)
	Run.add_item(&"iron", 2)
	var load_plain := player.cargo_load()
	player.stats.add_modifier(&"gold_cargo_free", 1.0, 0.0, &"test_hopper")
	var load_hopper := player.cargo_load()
	player.stats.remove_source(&"test_hopper")
	_check(load_plain == 7 and load_hopper == 2, "Gold Hopper: gold takes no cargo room (7 -> 2)")
	# Gold Reserve: a dry tank burns a cargo gold for 50 fuel.
	player.stats.add_modifier(&"gold_reserve", Artifacts.RESERVE_FUEL, 0.0, &"test_reserve")
	player.fuel = 0.5
	player._spend_fuel(1.0)
	player.stats.remove_source(&"test_reserve")
	_check(not player.is_dead and is_equal_approx(player.fuel, Artifacts.RESERVE_FUEL - 0.5) and Run.inventory.get(&"gold", 0) == 4,
			"Gold Reserve: an empty tank burns a cargo gold for %d fuel instead of ending the run" % roundi(Artifacts.RESERVE_FUEL))
	Run.take_inventory()
	# An empty tank stalls the car (no explosion); fuel brings it back.
	player.fuel = 0.5
	player._spend_fuel(1.0)
	await _frames(5)
	var stalled_alive := player.is_stalled() and not player.is_dead and not Run.is_over and player.stall_time > 0.0
	player.add_fuel(10.0)
	await _frames(2)
	_check(stalled_alive and not player.is_stalled() and player.stall_time == 0.0 and Player.STALL_TIME == 5.0,
			"an empty tank stalls the car (no death yet: the run ends after 5 s stalled); fuel brings it back")
	# Alchemist's Carburetor: a gold nugget for every 50 fuel burned.
	var alchemy := [0]
	player.carburetor_gold.connect(func(_at: Vector2) -> void: alchemy[0] += 1)
	player.stats.add_modifier(&"carburetor_fuel", Artifacts.CARBURETOR_FUEL, 0.0, &"test_carburetor")
	player.fuel = 200.0
	player.carburetor_burned = 0.0
	player._spend_fuel(120.0)
	player.stats.remove_source(&"test_carburetor")
	_check(alchemy[0] == 2 and is_equal_approx(player.carburetor_burned, 20.0) and drops.count() == 2,
			"Alchemist's Carburetor: 120 fuel burned drops 2 gold nuggets")
	drops._drops.clear()
	player.fuel = player.max_fuel()
	# Phoenix Feather: a crash brings the car back once (sure here).
	player.stats.add_modifier(&"phoenix", 2.0, 0.0, &"test_phoenix")
	player.hull = 5.0
	player.take_damage(50.0, "test crash")
	player.stats.remove_source(&"test_phoenix")
	_check(not player.is_dead and not Run.is_over and player.phoenix_used and is_equal_approx(player.hull, player.max_hull()),
			"Phoenix Feather: a crash can bring the car back with a full hull (then it burns up)")
	# Crash Helmet: half fall damage.
	player.stats.add_modifier(&"fall_damage", 0.0, -Artifacts.HELMET_SAVE, &"test_helmet")
	var helmet_fall := player.fall_damage(6.0)
	player.stats.remove_source(&"test_helmet")
	_check(is_equal_approx(helmet_fall, 16.0) and is_equal_approx(player.fall_damage(6.0), 32.0), "Crash Helmet: falls deal half damage (32 -> 16)")
	var satchel := Artifacts.find(&"scrap_satchel")
	_check(satchel.stat == &"cargo" and is_equal_approx(satchel.add, 10.0), "Scrap Satchel: +10 cargo")
	# Raffle Ticket and Rigged Wheel: doubled prizes, always the jackpot.
	var wheel_screen_r: LuckyWheelScreen = game.get_node("LuckyWheelScreen")
	player.stats.add_modifier(&"wheel_raffle", 1.0, 0.0, &"test_wheel")
	player.stats.add_modifier(&"wheel_rigged", 1.0, 0.0, &"test_wheel")
	var raffle_rng := RandomNumberGenerator.new()
	raffle_rng.seed = 77
	var plain_wedges := LuckyWheelScreen.prizes(raffle_rng, 100)
	game._open_wheel(100, 77)
	var raffle_ok := wheel_screen_r.wheel_prizes().size() == plain_wedges.size()
	for i in plain_wedges.size():
		raffle_ok = raffle_ok and wheel_screen_r.wheel_prizes()[i].count == plain_wedges[i].count * Artifacts.RAFFLE_MULT
	wheel_screen_r.spin(true)
	var rigged_ok: bool = wheel_screen_r.wheel_prizes()[wheel_screen_r.result()].jackpot
	wheel_screen_r.close()
	get_tree().paused = false
	player.stats.remove_source(&"test_wheel")
	_check(raffle_ok, "Raffle Ticket: the lucky wheel's prizes are doubled")
	_check(rigged_ok, "Rigged Wheel: the wheel lands on its jackpot")
	# X-Ray Goggles: the gambler's nugget shows through the cans.
	var gambler_screen_x: GamblerScreen = game.get_node("GamblerScreen")
	gambler_screen_x.open(100, 30, 5, true)
	var xray_on := gambler_screen_x._xray
	gambler_screen_x.close()
	gambler_screen_x.open(100, 30, 5, false)
	var xray_off := gambler_screen_x._xray
	gambler_screen_x.close()
	get_tree().paused = false
	await _frames(2)
	_check(xray_on and not xray_off and player.stats.get_value(&"gambler_xray") > 0.0, "X-Ray Goggles: the gambler's game shows the nugget through the cans")
	# Old Miner's Pick and Twin Gift: every gift foiled, take two.
	var miner_screen_t: MinerScreen = game.get_node("MinerScreen")
	var gifts_at := artifacts.gifts().size()
	player.stats.add_modifier(&"miner_foil_all", 1.0, 0.0, &"test_gifts")
	player.stats.add_modifier(&"miner_picks_extra", 1.0, 0.0, &"test_gifts")
	game._open_gift(100, 5)
	var all_foiled := miner_screen_t.offer().all(func(data: ArtifactData) -> bool: return data.is_foil())
	miner_screen_t.pick(0)
	var still_open := miner_screen_t.is_open()
	miner_screen_t.pick(0)
	miner_screen_t.pick(1)
	await _frames(2)
	player.stats.remove_source(&"test_gifts")
	_check(all_foiled, "Old Miner's Pick: every gift the miner offers is rainbow foiled")
	_check(still_open and not miner_screen_t.is_open() and artifacts.gifts().size() == gifts_at + 2 and not get_tree().paused, "Twin Gift: take two of the miner's gifts (the same one only once)")
	for data in artifacts.gifts():
		player.stats.remove_source(data.source())
		artifacts.owned.erase(data)
	# Encore Horn: the lucky wheel and the gambler pay double (no second go).
	player.stats.add_modifier(&"games_double", 1.0, 0.0, &"test_encore")
	var encore_mult: int = game._games_mult()
	var encore_gambler: GamblerScreen = game.get_node("GamblerScreen")
	encore_gambler.open(1000, 40, 9, false, encore_mult)
	var encore_win := encore_gambler.win_total()
	encore_gambler.close()
	get_tree().paused = false
	player.stats.remove_source(&"test_encore")
	var stake_40 := GamblerScreen.stake_at(40)
	_check(encore_mult == 2 and game._games_mult() == 1 and encore_win == stake_40 + stake_40 * (GamblerScreen.PAYOUT - 1) * 2,
			"Encore Horn: the lucky wheel and the gambler pay double")
	# Gold Pan and Twin Nugget Charm (Basic): gold +50%, +25% double gold.
	var pan_before := Items.value_of(&"gold", player.stats)
	var double_before := player.stats.get_value(&"double_gold")
	player.stats.add_modifier(&"value_gold", 0.0, Artifacts.GOLD_PAN_MULT, &"test_pan")
	player.stats.add_modifier(&"double_gold", Artifacts.TWIN_NUGGET_CHANCE, 0.0, &"test_pan")
	_check(Items.value_of(&"gold", player.stats) == roundi(pan_before * 1.5) or absi(Items.value_of(&"gold", player.stats) - roundi(pan_before * 1.5)) <= 1,
			"Gold Pan: gold sells for +50%% ($%d -> $%d)" % [pan_before, Items.value_of(&"gold", player.stats)])
	_check(is_equal_approx(player.stats.get_value(&"double_gold"), double_before + 0.25), "Twin Nugget Charm: +25%% double gold (%d%%)" % roundi(player.stats.get_value(&"double_gold") * 100.0))
	player.stats.remove_source(&"test_pan")

	# --- Old miner: camps, gifts and foils ---
	var camps: Array[Vector2i] = []
	var camps_ok := true
	for cy in range(0, 45):
		for cx: int in strip_chunks:
			var chunk := Vector2i(cx, cy)
			var miner := terrain.miner_cell(chunk)
			if miner == Terrain.NO_CELL:
				continue
			camps.append(miner)
			var cave := terrain.miner_cave(chunk)
			camps_ok = camps_ok and cave.has(miner) and miner.y >= Terrain.MINER_MIN_ROW and terrain.eye_cell(chunk) == Terrain.NO_CELL \
					and terrain.miner_at(miner) == miner and terrain.miner_at(miner + Vector2i.LEFT) == Terrain.NO_CELL
			for cell: Vector2i in cave:
				camps_ok = camps_ok and not terrain.has_block(cell) and not terrain.is_clear_column(cell.x) and terrain.shop_at(cell) == -1
			for x in Terrain.cave_columns(cave):
				camps_ok = camps_ok and terrain.has_block(Vector2i(x, miner.y + 1))
			camps_ok = camps_ok and terrain.get_block(miner + Vector2i.DOWN) == Terrain.Block.BEDROCK and not terrain.is_diggable(miner + Vector2i.DOWN)
	_check(camps.size() >= 6 and camps_ok, "miner camps: the miner in one tile of a small open cave on bedrock (solid floor around), not in clear columns, shops or eye chunks (%d in ~64 x 720 m)" % camps.size())
	_check(Artifacts.all().all(func(data: ArtifactData) -> bool: return not data.gift), "the miner's gifts are never found in the ground")
	var gift_rng := RandomNumberGenerator.new()
	gift_rng.seed = 7
	var offers_ok := true
	for i in 200:
		var offer := Artifacts.miner_offer(gift_rng, 120)
		var offer_ids := offer.map(func(data: ArtifactData) -> StringName: return data.id)
		var foiled := offer.filter(func(data: ArtifactData) -> bool: return data.is_foil())
		offers_ok = offers_ok and offer.size() == 3 and foiled.size() == 1 and offer_ids[0] != offer_ids[1] and offer_ids[1] != offer_ids[2] and offer_ids[0] != offer_ids[2]
		for data: ArtifactData in offer:
			offers_ok = offers_ok and data.gift and data.form == Artifacts.ITEM_FORMS[data.item][0] and data.display_name.ends_with(Artifacts.ITEM_FORMS[data.item][1]) and data.stat == StringName("base_" + data.item) \
					and Items.min_depth(data.item) <= 120 + Artifacts.MINER_LOOKAHEAD \
					and is_equal_approx(data.add, Artifacts.BASE_SHARE[&"item"] * (1.0 + ArtifactData.FOIL_BONUS[data.foil]))
	_check(offers_ok, "an offer: 3 item relics (e.g. Coal Burning Skull) for different items found by that depth, exactly one rainbow foiled (+25%)")
	# Shares of the base value add up: linear, however many.
	var price_stats := StatBlock.new({&"value_gold": 1.0, &"value_ore": 1.0, &"value_all": 1.0, &"machine_value": 1.0})
	var gold_gift := Artifacts.miner_gift(&"gold")
	price_stats.add_modifier(gold_gift.stat, gold_gift.add, 0.0, &"g1")
	price_stats.add_modifier(gold_gift.stat, gold_gift.add, 0.0, &"g2")
	var two_picks := Items.value_of(&"gold", price_stats)
	_check(two_picks == 90, "base-value bonuses add up linearly: gold 50 + 2 Gold Spiked Helmets x 40%% = $%d" % two_picks)
	# Landing in his tile opens the gift; leaving after taking one sends him away.
	var miner_screen: MinerScreen = game.get_node("MinerScreen")
	var miners: Miners = game.get_node("Miners")
	var camp: Vector2i = camps[0]
	var gifts_before := artifacts.gifts().size()
	var gold_value := Items.value_of(&"gold", player.stats)
	player.global_position = terrain.cell_center(camp)
	player.velocity = Vector2.ZERO
	await _frames(30)
	_check(miner_screen.is_open() and miner_screen.offer().size() == Artifacts.MINER_OFFER + Artifacts.BELL_EXTRA and get_tree().paused,
			"landing in the miner's tile opens his gift (game paused), %d to choose from with the Miner's Bell" % (Artifacts.MINER_OFFER + Artifacts.BELL_EXTRA))
	_check(Artifacts.miner_offer(RandomNumberGenerator.new(), 120).size() == Artifacts.MINER_OFFER, "... (%d without it)" % Artifacts.MINER_OFFER)
	miner_screen._offer[0] = Artifacts.miner_gift(&"gold")
	miner_screen.pick(0)
	await _frames(10)
	_check(not miner_screen.is_open() and not get_tree().paused and artifacts.gifts().size() == gifts_before + 1 and not miners.has_gift(camp) and not miners.is_gone(camp),
			"taking one closes it and keeps the gift; he stays while you're in his tile")
	_check(Items.value_of(&"gold", player.stats) > gold_value, "the gold gift raises gold's price ($%d -> $%d)" % [gold_value, Items.value_of(&"gold", player.stats)])
	artifacts.grant(Artifacts.miner_gift(&"gold"))
	_check(artifacts.gifts().size() == gifts_before + 2, "the same gift can be owned again")
	var camp_cave := terrain.miner_cave(Terrain.chunk_of(camp))
	var aside := camp.x + 1 if Terrain.cave_columns(camp_cave).has(camp.x + 1) else camp.x - 1
	player.global_position = terrain.cell_center(Vector2i(aside, camp.y))
	await _frames(20)
	_check(miners.is_gone(camp) and not miner_screen.is_open(), "leaving his tile, the miner vanishes")
	player.global_position = terrain.cell_center(camp)
	await _frames(20)
	_check(not miner_screen.is_open(), "... and his tile doesn't open again")
	for data in artifacts.gifts():
		player.stats.remove_source(data.source())
		artifacts.owned.erase(data)
	# --- Lucky wheel and gambler: camps like the miner's ---
	var npc_found := {&"wheel": [], &"gambler": [], &"station": [], &"repair": [], &"smith": [], &"grab": [], &"vault": []}
	var npcs_ok := true
	for cy in range(0, 45):
		for cx: int in strip_chunks:
			var chunk := Vector2i(cx, cy)
			var kinds_here := 0
			for npc_kind: StringName in Terrain.NPC_KINDS:
				var npc := terrain.npc_cell(chunk, npc_kind)
				if npc == Terrain.NO_CELL:
					continue
				kinds_here += 1
				if npc_kind == &"miner":
					continue
				npc_found[npc_kind].append(npc)
				npcs_ok = npcs_ok and npc.y >= Terrain.NPC_RULES[npc_kind][1] and terrain.npc_cave(chunk, npc_kind).has(npc) and not terrain.has_block(npc) \
						and terrain.get_block(npc + Vector2i.DOWN) == Terrain.Block.BEDROCK and terrain.is_npc_floor(npc + Vector2i.DOWN) \
						and terrain.npc_at(npc, npc_kind) == npc and terrain.miner_at(npc) == Terrain.NO_CELL
			npcs_ok = npcs_ok and kinds_here <= 1 and (kinds_here == 0 or terrain.eye_cell(chunk) == Terrain.NO_CELL)
	_check(npc_found[&"wheel"].size() >= 3 and npc_found[&"gambler"].size() >= 3 and npcs_ok,
			"lucky wheels (%d) and gamblers (%d): one tile of a small cave on bedrock, at most one NPC a chunk" % [npc_found[&"wheel"].size(), npc_found[&"gambler"].size()])
	# Spacing: no two eyes or same-kind NPCs closer than FEATURE_MIN_GAP, no
	# two shops in a band closer than 2 clear columns.
	var gap_ok := true
	var spaced := {&"eye": eyes.duplicate()}
	for kind: StringName in Terrain.NPC_KINDS:
		spaced[Terrain.feature_group(kind)] = []
	for cy in range(0, 45):
		for cx: int in strip_chunks:
			for kind: StringName in Terrain.NPC_KINDS:
				var at := terrain.npc_cell(Vector2i(cx, cy), kind)
				if at != Terrain.NO_CELL:
					spaced[Terrain.feature_group(kind)].append(at)
	var spaced_count := 0
	for kind: StringName in spaced:
		var list: Array = spaced[kind]
		spaced_count += list.size()
		for i in list.size():
			for j in range(i + 1, list.size()):
				gap_ok = gap_ok and Vector2(list[i] - list[j]).length() >= Terrain.FEATURE_MIN_GAP
	_check(gap_ok and spaced_count > 50, "no two eyes, NPCs of the same kind, or games (wheel, gambler, grab, vault), closer than %d cells (%d checked)" % [Terrain.FEATURE_MIN_GAP, spaced_count])
	var shop_gap_ok := true
	var shop_columns_used := {}
	for band in 40:
		var shop_row := Terrain.SHOP_FIRST_ROW + band * Terrain.SHOP_SPACING
		var previous := -100000
		for segment in range(-6, 7):
			var shop_x := terrain._shop_rect_for(Vector2i(terrain._segment_origin() + segment * Terrain.SHOP_SEGMENT, shop_row)).position.x
			shop_gap_ok = shop_gap_ok and shop_x - previous >= 2 * Terrain.CLEAR_COLUMN_SPACING
			shop_columns_used[posmod(shop_x - terrain._segment_origin(), Terrain.SHOP_SEGMENT)] = true
			previous = shop_x
	_check(shop_gap_ok and shop_columns_used.size() == 3, "shops in a band are at least %d columns apart (all 3 clear columns still used)" % (2 * Terrain.CLEAR_COLUMN_SPACING))
	var prize_rng := RandomNumberGenerator.new()
	prize_rng.seed = 3
	var prizes_ok := true
	for prize_depth: int in [15, 60, 200, 500]:
		var wedges := LuckyWheelScreen.prizes(prize_rng, prize_depth)
		prizes_ok = prizes_ok and wedges.size() == LuckyWheelScreen.SEGMENTS.size()
		for wedge: Dictionary in wedges:
			prizes_ok = prizes_ok and Items.min_depth(wedge.item) <= prize_depth + LuckyWheelScreen.LOOKAHEAD \
					and wedge.count >= 1 and wedge.count <= LuckyWheelScreen.MAX_COUNT
	_check(prizes_ok, "wheel prizes: 8 wedges of 1-%d ores / crystals found by that depth" % LuckyWheelScreen.MAX_COUNT)
	# The wheel: landing opens a free spin; the prize pops out as pickups.
	var wheel_screen: LuckyWheelScreen = game.get_node("LuckyWheelScreen")
	var wheels: LuckyWheels = game.get_node("Wheels")
	var wheel: Vector2i = npc_found[&"wheel"][0]
	drops._drops.clear()
	Run.take_inventory()
	player.global_position = terrain.cell_center(wheel)
	player.velocity = Vector2.ZERO
	await _frames(30)
	_check(wheel_screen.is_open() and get_tree().paused and wheel_screen.wheel_prizes().size() == 8, "landing at the lucky wheel opens a free spin (game paused)")
	await get_tree().create_timer(LuckyWheelScreen.INPUT_DELAY + 0.1, true).timeout
	wheel_screen.spin(true)
	var wedge_size := TAU / 8.0
	var under_pointer := floori(fposmod(-PI / 2.0 - wheel_screen._angle, TAU) / wedge_size)
	var prize: Dictionary = wheel_screen.wheel_prizes()[wheel_screen.result()]
	_check(under_pointer == wheel_screen.result(), "the wheel stops with the won wedge under the pointer")
	wheel_screen.collect()
	await _frames(5)
	_check(not wheel_screen.is_open() and not get_tree().paused and drops.count() == prize.count and wheels.is_used(wheel),
			"collecting pays the wedge as pickups (%d × %s)" % [prize.count, prize.item])
	drops.collect_all()
	_check(Run.inventory.get(prize.item, 0) == prize.count, "... picked up into the inventory")
	Run.take_inventory()
	var wheel_cave := terrain.npc_cave(Terrain.chunk_of(wheel), &"wheel")
	player.global_position = terrain.cell_center(Vector2i(wheel.x + 1 if Terrain.cave_columns(wheel_cave).has(wheel.x + 1) else wheel.x - 1, wheel.y))
	await _frames(20)
	player.global_position = terrain.cell_center(wheel)
	await _frames(20)
	_check(wheels.is_gone(wheel) and not wheel_screen.is_open(), "stepping out, the wheel man vanishes (one spin)")
	# The gambler: walk away freely; one game, a win pays x2.
	var gambler_screen: GamblerScreen = game.get_node("GamblerScreen")
	var gamblers: Gamblers = game.get_node("Gamblers")
	var money_saved := Run.money
	Run.money = 1000
	var gambler: Vector2i = npc_found[&"gambler"][0]
	var gambler_cave := terrain.npc_cave(Terrain.chunk_of(gambler), &"gambler")
	var gambler_aside := Vector2i(gambler.x + 1 if Terrain.cave_columns(gambler_cave).has(gambler.x + 1) else gambler.x - 1, gambler.y)
	player.global_position = terrain.cell_center(gambler)
	player.velocity = Vector2.ZERO
	await _frames(30)
	var gambler_offer := GamblerScreen.stake_at(gambler.y + 1)
	_check(gambler_screen.is_open() and get_tree().paused and gambler_screen.offer() == gambler_offer and gambler_screen.can_bet()
			and GamblerScreen.stake_at(25) == 70 and GamblerScreen.stake_at(100) == 220 and GamblerScreen.stake_at(300) == 620,
			"landing at the gambler opens his game: one flat stake by depth ($%d here; $70 at 25 m, $220 at 100 m, $620 at 300 m)" % gambler_offer)
	await get_tree().create_timer(GamblerScreen.INPUT_DELAY + 0.1, true).timeout
	gambler_screen.leave()
	await _frames(10)
	var walked := not gambler_screen.is_open() and not gamblers.is_used(gambler) and Run.money == 1000
	player.global_position = terrain.cell_center(gambler_aside)
	await _frames(15)
	player.global_position = terrain.cell_center(gambler)
	await _frames(30)
	_check(walked and not gamblers.is_gone(gambler) and gambler_screen.is_open(), "walking away without a bet keeps him there (opens again on coming back)")
	await get_tree().create_timer(GamblerScreen.INPUT_DELAY + 0.1, true).timeout
	gambler_screen.bet(true)
	gambler_screen.pick(gambler_screen.prize_slot())
	gambler_screen.leave()
	await _frames(5)
	_check(Run.money == 1000 + gambler_offer * (GamblerScreen.PAYOUT - 1) and gamblers.is_used(gambler), "finding the nugget pays the stake x%d ($%d -> $%d)" % [GamblerScreen.PAYOUT, gambler_offer, Run.money])
	player.global_position = terrain.cell_center(gambler_aside)
	await _frames(20)
	_check(gamblers.is_gone(gambler), "after one game he's gone when you step out")
	var gambler_2: Vector2i = npc_found[&"gambler"][1]
	player.global_position = terrain.cell_center(gambler_2)
	player.velocity = Vector2.ZERO
	await _frames(30)
	await get_tree().create_timer(GamblerScreen.INPUT_DELAY + 0.1, true).timeout
	var cash_in := Run.money
	var second_offer := gambler_screen.offer()
	var second_level := gambler_screen.level()
	gambler_screen.bet()
	await get_tree().create_timer(GamblerScreen.shuffle_time(second_level) + 0.3, true).timeout
	var shuffled := gambler_screen.phase == GamblerScreen.Phase.PICK
	gambler_screen.pick((gambler_screen.prize_slot() + 1) % 3)
	gambler_screen.leave()
	await _frames(5)
	_check(shuffled and Run.money == cash_in - second_offer and second_offer > 0, "he shows the nugget and shuffles; a wrong can loses the stake ($%d -> $%d)" % [cash_in, Run.money])
	var broke_screen_money := Run.money
	gambler_screen.open(GamblerScreen.stake_at(60) - 1, 60, 1)
	await get_tree().create_timer(GamblerScreen.INPUT_DELAY + 0.1, true).timeout
	var too_poor := not gambler_screen.can_bet()
	gambler_screen.bet(true)
	var no_game := gambler_screen.phase == GamblerScreen.Phase.STAKE
	gambler_screen.leave()
	get_tree().paused = false
	await _frames(2)
	_check(too_poor and no_game and Run.money == broke_screen_money, "short of his stake, there's no game")
	var levels_ok := second_level == 1 and gambler_screen.level() == 2
	for i in range(1, GamblerScreen.LEVELS.size()):
		levels_ok = levels_ok and GamblerScreen.LEVELS[i].swaps > GamblerScreen.LEVELS[i - 1].swaps \
				and GamblerScreen.LEVELS[i].swap_time < GamblerScreen.LEVELS[i - 1].swap_time
	var games_saved := gambler_screen.games_played
	gambler_screen.games_played = 99
	levels_ok = levels_ok and gambler_screen.level() == 4 and GamblerScreen.LEVELS[4].name == "IMPOSSIBLE"
	gambler_screen.games_played = games_saved
	_check(levels_ok, "every game this run makes the gambler harder: Tricky, Hard, Very Hard, Brutal, Impossible (more moves, faster)")
	# Tricks: a fake-out changes nothing, a rotation moves every can one slot round.
	gambler_screen._slot_of = [0, 1, 2]
	gambler_screen._apply_swap([0, 2, GamblerScreen.Move.FEINT])
	var feint_still: bool = gambler_screen._slot_of == [0, 1, 2]
	gambler_screen._apply_swap([0, 1, GamblerScreen.Move.ROTATE])
	var rotated: bool = gambler_screen._slot_of == [1, 2, 0]
	gambler_screen._apply_swap([0, -1, GamblerScreen.Move.ROTATE])
	gambler_screen._apply_swap([0, 2, GamblerScreen.Move.SWAP])
	var swapped: bool = gambler_screen._slot_of == [2, 1, 0]
	_check(feint_still and rotated and swapped and GamblerScreen.PAYOUT == 2 and GamblerScreen.LEVELS[0].swaps >= 9
			and float(GamblerScreen.LEVELS[4].feint) > 0.0 and float(GamblerScreen.LEVELS[4].rotate) > 0.0,
			"the gambler hustles: fake-outs and rotations mixed in, from 9 moves on the first game; a win pays x2")
	# Gas station: land at the pump to fill up (paid per unit); it stays.
	# Gas Card and 5 Year Warranty are owned: paid service first, free after.
	player.stats.add_modifier(&"free_fuel", -1.0, 0.0, &"test_paid")
	player.stats.add_modifier(&"free_repair", -1.0, 0.0, &"test_paid")
	var station_screen: StationScreen = game.get_node("StationScreen")
	var stations: GasStations = game.get_node("Stations")
	_check(npc_found[&"station"].size() >= 4, "gas stations are common (%d in the strip)" % npc_found[&"station"].size())
	var station: Vector2i = npc_found[&"station"][0]
	var station_cave := terrain.npc_cave(Terrain.chunk_of(station), &"station")
	var station_aside := Vector2i(station.x + 1 if Terrain.cave_columns(station_cave).has(station.x + 1) else station.x - 1, station.y)
	Run.money = 1000
	player.fuel = 20.0
	player.global_position = terrain.cell_center(station)
	player.velocity = Vector2.ZERO
	await _frames(30)
	var idle_open := station_screen.is_open()
	await get_tree().create_timer(StationScreen.INPUT_DELAY + 0.1, true).timeout
	station_screen.leave()
	player.global_position = terrain.cell_center(station_aside)
	await _frames(20)
	player.global_position = terrain.cell_center(station)
	await _frames(30)
	var station_open := station_screen.is_open() and get_tree().paused
	_check(idle_open and station_open and not stations.is_gone(station), "driving on without a fill-up, the station stays: it opens again on coming back")
	var station_deal := station_screen.deal()
	await get_tree().create_timer(StationScreen.INPUT_DELAY + 0.1, true).timeout
	station_screen.fill()
	await _frames(5)
	_check(station_open and is_equal_approx(player.fuel, player.max_fuel()) and Run.money == 1000 - station_deal.cost and station_deal.cost > 0 and not station_screen.is_open(),
			"landing at a gas station's pump fills the tank for $%d" % station_deal.cost)
	player.global_position = terrain.cell_center(station_aside)
	await _frames(20)
	player.fuel = 20.0
	player.global_position = terrain.cell_center(station)
	await _frames(30)
	_check(not stations.is_gone(station) and station_screen.is_open(), "after a fill-up the station stays: it opens again on coming back")
	await get_tree().create_timer(StationScreen.INPUT_DELAY + 0.1, true).timeout
	station_screen.leave()
	await _frames(5)
	# Repair shop: the mechanic patches the hull for cash, and stays.
	var repair_screen: RepairScreen = game.get_node("RepairScreen")
	var mechanics: Mechanics = game.get_node("Mechanics")
	_check(npc_found[&"repair"].size() >= 2, "repair shops turn up (%d in the strip)" % npc_found[&"repair"].size())
	var mechanic: Vector2i = npc_found[&"repair"][0]
	var mechanic_cave := terrain.npc_cave(Terrain.chunk_of(mechanic), &"repair")
	var mechanic_aside := Vector2i(mechanic.x + 1 if Terrain.cave_columns(mechanic_cave).has(mechanic.x + 1) else mechanic.x - 1, mechanic.y)
	Run.money = 1000
	player.hull = player.max_hull() - 40.0
	player.global_position = terrain.cell_center(mechanic)
	player.velocity = Vector2.ZERO
	await _frames(30)
	var repair_open := repair_screen.is_open() and get_tree().paused
	var repair_deal := repair_screen.deal()
	await get_tree().create_timer(StationScreen.INPUT_DELAY + 0.1, true).timeout
	repair_screen.fill()
	await _frames(5)
	_check(repair_open and is_equal_approx(player.hull, player.max_hull()) and repair_deal.cost == ceili(40.0 * RepairScreen.price_per_hull(mechanic.y + 1) - 0.0001)
			and Run.money == 1000 - repair_deal.cost and not repair_screen.is_open(), "landing at the mechanic's repairs the hull to full for $%d" % repair_deal.cost)
	player.global_position = terrain.cell_center(mechanic_aside)
	await _frames(20)
	player.hull = player.max_hull() - 10.0
	player.global_position = terrain.cell_center(mechanic)
	await _frames(30)
	_check(not mechanics.is_gone(mechanic) and repair_screen.is_open(), "after a repair the mechanic stays: he opens again on coming back")
	await get_tree().create_timer(StationScreen.INPUT_DELAY + 0.1, true).timeout
	repair_screen.leave()
	await _frames(5)
	# Blacksmith: smelts BAR_ORES ores into a bar (1 cargo slot, +BAR_BONUS value), and stays.
	var smith_screen: SmithScreen = game.get_node("SmithScreen")
	var smiths: Blacksmiths = game.get_node("Blacksmiths")
	_check(npc_found[&"smith"].size() >= 2, "blacksmiths turn up (%d in the strip)" % npc_found[&"smith"].size())
	var smith: Vector2i = npc_found[&"smith"][0]
	var smith_cave := terrain.npc_cave(Terrain.chunk_of(smith), &"smith")
	var smith_aside := Vector2i(smith.x + 1 if Terrain.cave_columns(smith_cave).has(smith.x + 1) else smith.x - 1, smith.y)
	var bar_value := Items.value_of(&"copper_bar", player.stats)
	_check(Items.bar_of(&"coal") == &"" and Items.bar_of(&"gold") == &"gold_bar" and Items.display_name(&"gold_bar") == "Gold Bar"
			and bar_value == roundi(Items.BAR_ORES * Items.value_of(&"copper", player.stats) * (1.0 + Items.BAR_BONUS)) and bar_value > Items.BAR_ORES * Items.value_of(&"copper", player.stats),
			"a bar sells for its %d ores + %d%% ($%d a copper bar); coal makes none" % [Items.BAR_ORES, roundi(Items.BAR_BONUS * 100.0), bar_value])
	Run.take_inventory()
	Run.add_item(&"copper", 12)
	Run.add_item(&"coal", 6)
	Run.add_item(&"iron", 3)
	var load_before_smelt := player.cargo_load()
	player.global_position = terrain.cell_center(smith)
	player.velocity = Vector2.ZERO
	await _frames(30)
	var smith_open := smith_screen.is_open() and get_tree().paused
	await get_tree().create_timer(SmithScreen.INPUT_DELAY + 0.1, true).timeout
	smith_screen.smelt_all()
	var load_after_smelt := player.cargo_load()
	smith_screen.leave()
	await _frames(5)
	_check(smith_open and Run.inventory.get(&"copper", 0) == 2 and Run.inventory.get(&"copper_bar", 0) == 2 and Run.inventory.get(&"coal", 0) == 6
			and Run.inventory.get(&"iron", 0) == 3 and not Run.inventory.has(&"iron_bar") and load_after_smelt == load_before_smelt - 8 and not smith_screen.is_open(),
			"landing at the blacksmith's smelts 12 copper into 2 bars + 2 ore (cargo %d -> %d); short piles and coal stay" % [load_before_smelt, load_after_smelt])
	player.global_position = terrain.cell_center(smith_aside)
	await _frames(20)
	player.global_position = terrain.cell_center(smith)
	await _frames(30)
	_check(not smiths.is_gone(smith) and smith_screen.is_open(), "after smelting the blacksmith stays: he opens again on coming back")
	await get_tree().create_timer(SmithScreen.INPUT_DELAY + 0.1, true).timeout
	smith_screen.leave()
	await _frames(5)
	var bar_sale := shop.sell_all()
	var bar_line: Array = bar_sale.filter(func(line: Dictionary) -> bool: return line.item == &"copper_bar")
	_check(bar_line.size() == 1 and bar_line[0].money == 2 * bar_value, "the shop buys bars at their price ($%d for 2)" % (2 * bar_value))
	player.global_position = terrain.cell_center(smith_aside)
	await _frames(20)
	# Grab rat: Smash & Grab, open doors till three match, win that item; a one-off.
	var grab_screen: GrabScreen = game.get_node("GrabScreen")
	var grabs: GrabRats = game.get_node("GrabRats")
	_check(npc_found[&"grab"].size() >= 2 and Terrain.feature_group(&"grab") == Terrain.feature_group(&"wheel"),
			"grab rats turn up (%d in the strip), spaced with the games" % npc_found[&"grab"].size())
	var deal_rng := RandomNumberGenerator.new()
	var deals_ok := true
	for deal_depth: int in [20, 60, 200, 400]:
		deal_rng.seed = deal_depth
		var dealt := GrabScreen.deal(deal_rng, deal_depth)
		var dealt_types: Array = dealt.types
		var dealt_doors: Array = dealt.doors
		deals_ok = deals_ok and dealt_types.size() == 3 and dealt_doors.size() == GrabScreen.COLS * GrabScreen.ROWS
		for id: StringName in dealt_types:
			deals_ok = deals_ok and dealt_doors.count(id) == GrabScreen.PER_TYPE and Items.min_depth(id) <= deal_depth
		deals_ok = deals_ok and Items.DATA[dealt_types[0]].value <= Items.DATA[dealt_types[2]].value
	_check(deals_ok and GrabScreen.COLS * GrabScreen.ROWS == 12, "grab doors: 4x3, 4 each of 3 items found by that depth")
	var grab: Vector2i = npc_found[&"grab"][0]
	var grab_cave := terrain.npc_cave(Terrain.chunk_of(grab), &"grab")
	var grab_aside := Vector2i(grab.x + 1 if Terrain.cave_columns(grab_cave).has(grab.x + 1) else grab.x - 1, grab.y)
	Run.take_inventory()
	drops._drops.clear()
	player.global_position = terrain.cell_center(grab)
	player.velocity = Vector2.ZERO
	await _frames(30)
	var grab_open := grab_screen.is_open() and get_tree().paused
	await get_tree().create_timer(GrabScreen.INPUT_DELAY + 0.1, true).timeout
	grab_screen.leave()
	await _frames(5)
	var grab_waits := not grab_screen.is_open() and grabs.is_open(grab)
	player.global_position = terrain.cell_center(grab_aside)
	await _frames(20)
	player.global_position = terrain.cell_center(grab)
	await _frames(30)
	await get_tree().create_timer(GrabScreen.INPUT_DELAY + 0.1, true).timeout
	# Open doors left to right until three match.
	var picks := 0
	for door in grab_screen.doors.size():
		if grab_screen.won != &"":
			break
		grab_screen.pick(door)
		picks += 1
	var grab_item := grab_screen.won
	var grab_prize := grab_screen.prize_of(grab_item)
	var cheapest_pays_most := grab_screen.prize_of(grab_screen.types[0]) == GrabScreen.PRIZES[0] and GrabScreen.PRIZES[0] > GrabScreen.PRIZES[2]
	grab_screen.pick(0)  # no more doors once won
	grab_screen.collect()
	await _frames(5)
	_check(grab_open and grab_waits and grab_item != &"" and grab_screen.found(grab_item) == GrabScreen.MATCH and picks <= 7 and cheapest_pays_most
			and drops.count() == grab_prize and grabs.is_used(grab) and not grab_screen.is_open() and not get_tree().paused,
			"landing at the grab rat opens Smash & Grab: three of %s after %d doors pays %d of it; walking away before a door leaves him" % [grab_item, picks, grab_prize])
	drops._drops.clear()
	player.global_position = terrain.cell_center(grab_aside)
	await _frames(20)
	_check(grabs.is_gone(grab), "after the grab the grab rat leaves")
	grab_screen.open(60, 3, 2)
	var doubled := grab_screen.prize_of(grab_screen.types[0]) == GrabScreen.PRIZES[0] * 2
	grab_screen.close()
	player.stats.add_modifier(&"grab_double", 1.0, 0.0, &"test_grab")
	var sack: bool = game._grab_mult() == 2
	player.stats.remove_source(&"test_grab")
	_check(doubled and sack and game._grab_mult() == 1, "Bottomless Loot Sack: Smash & Grab pays double")
	# Safecracker: Vault Crack, guess the 4-digit code in 6 tries; a one-off.
	var vault_screen: VaultScreen = game.get_node("VaultScreen")
	var vaults: Safecrackers = game.get_node("Safecrackers")
	_check(npc_found[&"vault"].size() >= 2 and Terrain.feature_group(&"vault") == Terrain.feature_group(&"wheel"),
			"safecrackers turn up (%d in the strip), spaced with the games" % npc_found[&"vault"].size())
	var code_rng := RandomNumberGenerator.new()
	var codes_ok := true
	for code_seed in 30:
		code_rng.seed = code_seed
		var made := VaultScreen.make_code(code_rng)
		var unique := {}
		for d in made:
			unique[d] = true
			codes_ok = codes_ok and d >= 1 and d <= VaultScreen.DIGITS
		codes_ok = codes_ok and made.size() == VaultScreen.CODE_LEN and unique.size() == VaultScreen.CODE_LEN
		var prize_id := VaultScreen.prize_item(code_rng, 60)
		codes_ok = codes_ok and Items.min_depth(prize_id) <= 60
	var test_code: Array[int] = [1, 2, 3, 4]
	var test_guess: Array[int] = [2, 1, 3, 6]
	var scored := VaultScreen.score(test_code, test_guess)
	_check(codes_ok and scored == [VaultScreen.Mark.ELSEWHERE, VaultScreen.Mark.ELSEWHERE, VaultScreen.Mark.RIGHT, VaultScreen.Mark.NONE],
			"vault codes: 4 different digits 1-6; marks are right / elsewhere / none like Mastermind")
	var vault: Vector2i = npc_found[&"vault"][0]
	var vault_cave := terrain.npc_cave(Terrain.chunk_of(vault), &"vault")
	var vault_aside := Vector2i(vault.x + 1 if Terrain.cave_columns(vault_cave).has(vault.x + 1) else vault.x - 1, vault.y)
	Run.take_inventory()
	drops._drops.clear()
	player.global_position = terrain.cell_center(vault)
	player.velocity = Vector2.ZERO
	await _frames(30)
	var vault_open := vault_screen.is_open() and get_tree().paused
	await get_tree().create_timer(VaultScreen.INPUT_DELAY + 0.1, true).timeout
	vault_screen.leave()
	await _frames(5)
	var vault_waits := not vault_screen.is_open() and vaults.is_open(vault)
	player.global_position = terrain.cell_center(vault_aside)
	await _frames(20)
	player.global_position = terrain.cell_center(vault)
	await _frames(30)
	await get_tree().create_timer(VaultScreen.INPUT_DELAY + 0.1, true).timeout
	# A wrong guess (the code turned one step: every digit elsewhere), then the code.
	var the_code: Array[int] = vault_screen.code.duplicate()
	for k in VaultScreen.CODE_LEN:
		vault_screen.press(the_code[(k + 1) % VaultScreen.CODE_LEN])
	vault_screen.press(the_code[1])  # full: ignored
	vault_screen.submit()
	var first_marks: Array[int] = vault_screen.marks[0]
	var wrong_ok := first_marks.all(func(m: int) -> bool: return m == VaultScreen.Mark.ELSEWHERE) and not vault_screen.cracked \
			and vault_screen.known(the_code[0]) == VaultScreen.Mark.ELSEWHERE
	vault_screen.press(the_code[0])
	vault_screen.press(the_code[0])  # repeat: ignored
	vault_screen.back()
	for d in the_code:
		vault_screen.press(d)
	vault_screen.submit()
	var vault_item := vault_screen.item
	var vault_prize := vault_screen.prize_count()
	vault_screen.leave()  # too late to walk away
	var cracked_ok := vault_screen.cracked and vault_screen.is_open() and vault_prize == VaultScreen.PAYS[1]
	vault_screen.collect()
	await _frames(5)
	_check(vault_open and vault_waits and wrong_ok and cracked_ok and drops.count() == vault_prize and vaults.is_used(vault)
			and not vault_screen.is_open() and not get_tree().paused,
			"landing at the safecracker opens Vault Crack: cracked on try 2 pays %d × %s; walking away before a guess leaves him" % [vault_prize, vault_item])
	drops._drops.clear()
	player.global_position = terrain.cell_center(vault_aside)
	await _frames(20)
	_check(vaults.is_gone(vault), "after the crack the safecracker leaves")
	vault_screen.open(60, 3, 2)
	await get_tree().create_timer(VaultScreen.INPUT_DELAY + 0.1, true).timeout
	var doubled_crack := vault_screen.prize_count() == VaultScreen.PAYS[0] * 2
	var wrong: Array[int] = vault_screen.code.duplicate()
	wrong.reverse()
	if wrong == vault_screen.code:
		wrong = [wrong[1], wrong[0], wrong[2], wrong[3]]
	for t in VaultScreen.TRIES:
		for d in wrong:
			vault_screen.press(d)
		vault_screen.submit()
	var alarm_ok := vault_screen.failed and not vault_screen.cracked and vault_screen.prize_count() == 0
	vault_screen.give_up()
	await _frames(2)
	player.stats.add_modifier(&"vault_double", 1.0, 0.0, &"test_vault")
	var stethoscope: bool = game._vault_mult() == 2
	player.stats.remove_source(&"test_vault")
	_check(doubled_crack and alarm_ok and not vault_screen.is_open() and stethoscope and game._vault_mult() == 1,
			"six wrong tries set off the alarm (nothing); Safecracker's Stethoscope: the vault crack pays double")
	get_tree().paused = false
	game._artifact_screen.close()
	get_tree().paused = false
	Run.take_inventory()
	player.hull = player.max_hull()
	player.fuel = player.max_fuel()
	await _frames(3)
	Run.money = 7
	player.hull = 10.0
	var short_repair := RepairScreen.quote(player, 100, Run.money)
	_check(RepairScreen.repair(player, 100) == short_repair.amount and short_repair.amount > 0.0 and player.hull < player.max_hull() and Run.money == 7 - short_repair.cost and Run.money >= 0,
			"short of cash, he patches what your cash covers (+%d hull for $%d)" % [roundi(short_repair.amount), short_repair.cost])
	player.hull = player.max_hull()
	_check(RepairScreen.price_per_hull(200) > RepairScreen.price_per_hull(20), "repairs cost more deeper down")
	player.stats.remove_source(&"test_paid")
	Run.money = 0
	player.hull = 10.0
	player.fuel = 10.0
	var free_fix := RepairScreen.repair(player, 100)
	var free_fill := FuelPump.fill(player, 100)
	_check(is_equal_approx(player.hull, player.max_hull()) and is_equal_approx(player.fuel, player.max_fuel()) and free_fix > 0.0 and free_fill > 0.0 and Run.money == 0,
			"5 Year Warranty and Gas Card: repairs and fill-ups are free (with no cash)")
	player.stats.add_modifier(&"free_fuel", -1.0, 0.0, &"test_paid")
	player.fuel = player.max_fuel()
	Run.money = money_saved
	player.global_position = car_home
	player.velocity = Vector2.ZERO
	await _frames(20)
	var basic_parts := UpgradeData.load_for(&"basic")
	var commons := basic_parts.filter(func(u: UpgradeData) -> bool: return not u.is_rare())
	var rares := basic_parts.filter(func(u: UpgradeData) -> bool: return u.is_rare())
	var legendaries := basic_parts.filter(func(u: UpgradeData) -> bool: return u.is_legendary())
	var common_ids := commons.map(func(u: UpgradeData) -> StringName: return u.id)
	_check(common_ids == [&"drill_power", &"hull", &"magnet", &"cargo_rack", &"gold_sniffer", &"gas_radar", &"ore_bit", &"rock_teeth", &"gold_burner", &"saw_teeth", &"gold_lift", &"lean_mixture", &"side_bit", &"gold_tread", &"gold_ballast"], "Basic's common parts: %s" % str(common_ids))
	var drill_path := basic_parts.filter(func(u: UpgradeData) -> bool: return u.requires == &"long_drill")
	var drill_rarities := [0, 0, 0]
	for u: UpgradeData in drill_path.filter(func(u: UpgradeData) -> bool: return not u.no_fuel_only):
		drill_rarities[u.rarity] += 1
	_check(drill_rarities == [3, 3, 3] and drill_path.all(func(u: UpgradeData) -> bool: return u.is_rare() or u.max_level() == 5),
			"the drilling path (needs Long Drill): 3 legendary, 3 rare and 3 common parts (5 levels each)")
	var fly_path := basic_parts.filter(func(u: UpgradeData) -> bool: return u.requires in [&"helicopter_wings", &"rotor_saw", &"pogo_stomp"])
	var fly_rarities := [0, 0, 0]
	for u: UpgradeData in fly_path.filter(func(u: UpgradeData) -> bool: return not u.no_fuel_only):
		fly_rarities[u.rarity] += 1
	_check(fly_rarities == [3, 3, 3] and fly_path.all(func(u: UpgradeData) -> bool: return u.is_rare() or u.max_level() == 5),
			"the flying path (needs Helicopter Wings): 3 legendary, 3 rare and 3 common parts")
	var drive_path := basic_parts.filter(func(u: UpgradeData) -> bool: return u.requires == &"spiked_wheels")
	var drive_rarities := [0, 0, 0]
	for u: UpgradeData in drive_path.filter(func(u: UpgradeData) -> bool: return not u.no_fuel_only):
		drive_rarities[u.rarity] += 1
	_check(drive_rarities == [3, 3, 3] and drive_path.all(func(u: UpgradeData) -> bool: return u.is_rare() or u.max_level() == 5),
			"the driving path (needs Spiked Wheels): 3 legendary, 3 rare and 3 common parts")
	var all_paths := drill_path + fly_path + drive_path
	var no_fuel_commons := all_paths.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.COMMON and not u.fuel_only).size()
	var fuel_commons := all_paths.filter(func(u: UpgradeData) -> bool: return u.rarity == UpgradeData.Rarity.COMMON and not u.no_fuel_only).size()
	_check(fuel_commons == 9 and no_fuel_commons == 6 and basic_parts.all(func(u: UpgradeData) -> bool: return not u.no_fuel_only),
			"machines without fuel just miss the 3 fuel commons (no stand-ins)")
	var legendary_ids := legendaries.map(func(u: UpgradeData) -> StringName: return u.id)
	_check(rares.filter(func(u: UpgradeData) -> bool: return not u.is_legendary()).map(func(u: UpgradeData) -> StringName: return u.id) == [&"shop_compass", &"gold_pick", &"rebound_hammer", &"deep_bore", &"gold_rush", &"skyhook_magnet", &"long_blades", &"spring_coil", &"gold_grinder", &"road_fury", &"gold_odometer"] and rares.size() == 23 and legendary_ids == [&"long_drill", &"wide_drill", &"spiked_wheels", &"helicopter_wings", &"bedrock_breaker", &"rotor_saw", &"fault_line", &"pogo_stomp", &"lookout_rotor", &"battering_ram", &"wide_plough", &"scrap_trailer"] and rares.all(func(u: UpgradeData) -> bool: return u.max_level() == 1),
			"Basic has 11 rare and 12 legendary parts, all one-offs")
	_check(legendaries.all(func(u: UpgradeData) -> bool: return u.id in [&"long_drill", &"helicopter_wings", &"spiked_wheels"] or u.requires != &""),
			"every legendary part is a playstyle's key part or belongs to its path")
	var gold_sniffer: UpgradeData = commons.filter(func(u: UpgradeData) -> bool: return u.id == &"gold_sniffer")[0]
	_check(gold_sniffer.max_level() == 1, "Gold Sniffer has no range to upgrade (1 level)")
	var pick_part: UpgradeData = rares.filter(func(u: UpgradeData) -> bool: return u.id == &"gold_pick")[0]
	_check(pick_part.max_level() == 1 and pick_part.stat == &"gold_pick" and pick_part.needs_item == &"gold", "Gold Pick: a rare one-off (gold ore breaks in one hit)")
	_check(UpgradeData.load_for(&"no_such_machine").is_empty(), "parts are per machine (a machine without a parts folder has none)")
	var first_shop := shallowest
	Run.take_inventory()
	Run.add_item(&"gold", 2)
	Run.add_item(&"coal", 3)
	var money_at_shop := Run.money
	var cargo_value := Items.value_of(&"gold", player.stats) * 2 + Items.value_of(&"coal", player.stats) * 3
	player.global_position = terrain.cell_center(first_shop.position)
	player.velocity = Vector2.ZERO
	await _frames(10)
	_check(shop.is_open() and get_tree().paused, "landing in the seller's tile opens the shop and pauses")
	_check(shop.showing_sale() and Run.cargo_count() == 0 and Run.money == money_at_shop + cargo_value, "entering a shop sells the whole inventory ($%d) and shows the receipt first" % cargo_value)
	_check(shop._sale.size() == 2 and shop._sale[0].item == &"gold" and shop._sale[0].count == 2, "the receipt lists each item, its count and money, best first")
	shop.browse_parts()
	_check(not shop.showing_sale(), "BROWSE PARTS goes on to the parts")
	var stocked := shop.stock()
	var stocked_rares := stocked.filter(func(u: UpgradeData) -> bool: return u.is_rare())
	_check(shop.loyal() and stocked.size() == ShopScreen.LOYAL_COMMONS + ShopScreen.LOYAL_RARES and stocked_rares.size() == ShopScreen.LOYAL_RARES
			and stocked_rares.all(func(u: UpgradeData) -> bool: return not u.is_legendary()), "with the Loyalty Card a shop stocks %d common parts and %d rare one" % [ShopScreen.LOYAL_COMMONS, ShopScreen.LOYAL_RARES])
	_check(shop.wild_part() != null and shop.wild_part().is_rare() and not stocked.has(shop.wild_part()), "... and one wild rare-or-legendary part, not one of the others (%s)" % shop.wild_part().id)
	player.stats.add_modifier(&"shop_stock", -1.0, 0.0, &"test_no_loyalty")
	var plain_roll := shop._roll(4242)
	player.stats.remove_source(&"test_no_loyalty")
	_check((plain_roll[0] as Array).size() == ShopScreen.COMMONS_PER_SHOP and (plain_roll[1] as Array).is_empty() and plain_roll[2] != null and (plain_roll[2] as UpgradeData).is_rare(),
			"without it a shop stocks just %d common parts and the wild rare-or-legendary part (3 offers)" % ShopScreen.COMMONS_PER_SHOP)
	var first_stock := shop._roll(hash(first_shop))
	_check(first_stock[1] + first_stock[0] == stocked and first_stock[2] == shop.wild_part(), "the same shop seed rolls the same stock")
	var wild_rarities := {}
	var wild_legendaries := 0
	var legendary_elsewhere := false
	player.stats.add_modifier(&"shop_stock", -1.0, 0.0, &"test_no_loyalty")  # its rare slot would take the only open rare
	for i in 300:
		var roll := shop._roll(i)
		wild_rarities[roll[2].rarity] = true
		if roll[2].is_legendary():
			wild_legendaries += 1
		legendary_elsewhere = legendary_elsewhere or (roll[0] + roll[1]).any(func(u: UpgradeData) -> bool: return u.is_legendary())
	player.stats.remove_source(&"test_no_loyalty")
	_check(wild_rarities.size() == 2 and not wild_rarities.has(UpgradeData.Rarity.COMMON) and not legendary_elsewhere, "the wild part is rare or legendary; legendaries only turn up there")
	_check(wild_legendaries > 20 and wild_legendaries < 75, "a legendary is in about 15%% of shops (%d of 300)" % wild_legendaries)
	var sieve_part := shop.find(&"gold_pick")
	var depth_now := Run.depth
	Run.depth = Items.min_depth(&"gold") - 1
	var sieve_early := shop._can_fit(sieve_part)
	Run.depth = Items.min_depth(&"gold")
	var sieve_late := shop._can_fit(sieve_part)
	Run.depth = depth_now
	_check(not sieve_early and sieve_late, "the Gold Pick is only stocked once gold can be dug (%d m)" % Items.min_depth(&"gold"))
	var drill_bit := shop.find(&"drill_power")
	# Haggler's Horn is owned: 25% off; full prices from here on.
	var haggled := shop.price(drill_bit)
	player.stats.add_modifier(&"shop_discount", -Artifacts.HAGGLE_DISCOUNT, 0.0, &"test_full_price")
	_check(haggled == roundi(ShopScreen.BASE_PRICE * (1.0 - Artifacts.HAGGLE_DISCOUNT) / 5.0) * 5 and haggled < shop.price(drill_bit),
			"Haggler's Horn: shop parts cost 25%% less ($%d instead of $%d)" % [haggled, shop.price(drill_bit)])
	_check(shop.shop_index() == 0 and shop.price(drill_bit) == ShopScreen.BASE_PRICE, "a common part costs $%d in the first shop" % ShopScreen.BASE_PRICE)
	_check(shop.price(shop.find(&"shop_compass")) == 105 and shop.price(shop.find(&"long_drill")) == 140, "rare parts cost x1.5, legendary ones x2")
	shop.enter(777)
	var second_price := shop.price(drill_bit)
	shop.enter(778)
	var third_price := shop.price(drill_bit)
	shop.enter(hash(first_shop))
	_check(second_price == 90 and third_price == 110 and shop.price(drill_bit) == ShopScreen.BASE_PRICE, "every new shop is x%s dearer: $%d, %d, %d" % [ShopScreen.PRICE_GROWTH, ShopScreen.BASE_PRICE, second_price, third_price])
	_check(shop.stock() == stocked, "coming back to a shop shows the stock it had")
	Run.add_money(1000)
	var bought: UpgradeData = stocked[-1]
	_check(shop.buy(bought) and not shop.stock().has(bought) and shop.stock().size() == stocked.size() - 1, "a part bought leaves the shop (%s)" % bought.id)
	shop.enter(777)
	shop.enter(hash(first_shop))
	_check(not shop.stock().has(bought), "... and stays gone")
	player.stats.remove_source(StringName("upgrade_" + bought.id))
	Run.upgrades.erase(bought.id)
	shop._stocks.erase(hash(first_shop))
	shop.enter(hash(first_shop))
	_check(not "_foiled" in shop and not shop.has_method(&"foiled_part"), "no rainbow foil parts in shops")
	Run.spend_money(Run.money)
	_check(not shop.buy(shop.find(&"drill_power")) and Run.upgrade_level(&"drill_power") == 0, "can't buy parts without money")
	Run.add_money(5000)
	var cash := Run.money
	var power0 := player.stats.get_value(&"drill_power")
	_check(shop.buy(shop.find(&"drill_power")) and is_equal_approx(player.stats.get_value(&"drill_power"), power0 + 3.0) and Run.money == cash - shop.price(drill_bit), "Drill Bit: +3 drill power for the shop's price")
	_check(not "drill_speed" in player.stats._base, "no drill speed stat (the game is turn-based)")
	# Fuel prices (gas stations): to full, priced per unit by depth. The shop sells no fuel.
	_check(not "_pump" in shop and not shop.has_method(&"refuel"), "the shop has no fuel pump")
	player.fuel = 50.0
	var pump_cash := Run.money
	var pump_deal := FuelPump.quote(player, Run.depth, Run.money)
	var pumped := FuelPump.fill(player, Run.depth)
	_check(is_equal_approx(pumped, player.max_fuel() - 50.0) and is_equal_approx(player.fuel, player.max_fuel()) and Run.money == pump_cash - pump_deal.cost
			and pump_deal.cost == ceili((player.max_fuel() - 50.0) * FuelPump.price_per_fuel(Run.depth) - 0.0001),
			"a fill-up tops the tank up for $%d ($%.3f a unit at %d m)" % [pump_deal.cost, FuelPump.price_per_fuel(Run.depth), Run.depth])
	_check(FuelPump.price_per_fuel(200) > FuelPump.price_per_fuel(20), "fuel costs more deeper down")
	player.fuel = 50.0
	var short_cash := Run.money
	Run.money = 3
	var short_deal := FuelPump.quote(player, Run.depth, Run.money)
	FuelPump.fill(player, Run.depth)
	_check(short_deal.cost <= 3 and Run.money == 3 - short_deal.cost and player.fuel > 50.0 and player.fuel < player.max_fuel(), "short of cash, the pump sells what your cash buys")
	player.stats.remove_source(&"test_paid")
	Run.money = short_cash
	player.fuel = player.max_fuel()
	player.take_damage(30.0)
	var hull0 := player.hull
	shop.buy(shop.find(&"hull"))
	_check(is_equal_approx(player.max_hull(), 140.0) and is_equal_approx(player.hull, hull0 + 40.0), "Armor Plating: +40 max hull, repaired by 40")
	var tank := shop.find(&"cargo_rack")
	Run.add_money(100000)
	while shop.buy(tank):
		pass
	_check(Run.upgrade_level(&"cargo_rack") == tank.max_level() and tank.is_maxed(Run.upgrade_level(&"cargo_rack")), "parts stop at max level (%d)" % tank.max_level())
	# Fall damage is flat: falls past 2 blocks deal 8 a block.
	_check(is_equal_approx(player.fall_damage(2.0), 0.0) and is_equal_approx(player.fall_damage(6.0), 32.0) and shop.find(&"shock_absorbers") == null,
			"fall damage: 2 blocks free, then 8 a block (6 blocks: 32); no Shock Absorbers")
	shop.close()
	await _frames(10)
	_check(not shop.is_open() and not get_tree().paused and terrain.shops.has(first_shop), "leaving the shop resumes, staying in his tile doesn't reopen it")
	game._check_shop(Vector2i(0, -1000))  # stepped out of his tile
	var shop_stays: bool = terrain.shops.has(first_shop) and terrain.shop_at(first_shop.position) != -1 and game._in_shop == game.NO_SHOP
	game._check_shop(first_shop.position)  # ... and back in
	await _frames(3)
	_check(shop_stays and shop.is_open(), "the seller stays after a visit: stepping back into his tile opens the shop again")
	shop.close()
	await _frames(3)
	# Emergency Kit (owned): the first visit to each shop repairs 40 hull.
	var kit_shop: Rect2i = terrain.shops[-1]
	game._check_shop(Vector2i(0, -1000))
	player.hull = 30.0
	game._check_shop(kit_shop.position)
	await _frames(3)
	var kit_first := player.hull
	shop.close()
	await _frames(3)
	game._check_shop(Vector2i(0, -1000))
	game._check_shop(kit_shop.position)
	await _frames(3)
	_check(is_equal_approx(kit_first, 30.0 + Artifacts.KIT_REPAIR) and is_equal_approx(player.hull, kit_first),
			"Emergency Kit: the first visit to a shop repairs %d hull, coming back doesn't" % roundi(Artifacts.KIT_REPAIR))
	shop.close()
	await _frames(3)
	# Tip Jar: the first visit to a shop pays TIP_PER_SHOP for every shop visited.
	var tip_shop := NO_RECT
	for rect: Rect2i in terrain.shops:
		if not shop.visited(hash(rect)):
			tip_shop = rect
	player.stats.add_modifier(&"shop_tip", Artifacts.TIP_PER_SHOP, 0.0, &"test_tip")
	shop.close()
	get_tree().paused = false
	await _frames(2)
	Run.take_inventory()
	var cash_before_tip := Run.money
	game._check_shop(Vector2i(0, -1000))
	game._check_shop(tip_shop.position)
	await _frames(3)
	var tip_paid := Run.money - cash_before_tip
	player.stats.remove_source(&"test_tip")
	_check(tip_shop != NO_RECT and tip_paid == roundi(Artifacts.TIP_PER_SHOP) * shop.shops_visited() and shop.shops_visited() >= 2,
			"Tip Jar: a new shop pays $%d for each of the %d shops visited ($%d)" % [roundi(Artifacts.TIP_PER_SHOP), shop.shops_visited(), tip_paid])
	# Restock Token: one free reroll of a shop's parts.
	shop.browse_parts()
	var no_token := shop.can_restock()
	player.stats.add_modifier(&"shop_restock", 1.0, 0.0, &"test_restock")
	var token_ready := shop.can_restock()
	var rerolled := shop.restock()
	_check(not no_token and token_ready and rerolled and not shop.restock() and not shop.can_restock() and shop.wild_part() == shop._roll(hash([shop._seed, &"restock"]))[2],
			"Restock Token: a shop restocks its parts once, for free")
	player.stats.remove_source(&"test_restock")
	shop.close()
	game._check_shop(first_shop.position)
	player.hull = player.max_hull()
	await _frames(3)
	var other_machine := MachineData.new()
	other_machine.id = &"other"
	player.machine = other_machine
	_check(shop.upgrades().is_empty(), "another machine doesn't get Basic's parts")
	player.machine = MachineData.find(&"basic")

	# Rare parts.
	Run.add_money(100000)
	var down := terrain.cell_at(player.global_position) + Vector2i.DOWN
	_check(player.drill_cells(down, Vector2i.DOWN) == [down], "the plain drill hits one block")
	var path_locked := not shop._can_fit(shop.find(&"wide_drill")) and not shop._can_fit(shop.find(&"ore_bit")) and not shop._can_fit(shop.find(&"fault_line"))
	_check(shop.buy(shop.find(&"long_drill")) and not shop.buy(shop.find(&"long_drill")), "rare parts are one-offs")
	_check(path_locked and shop._can_fit(shop.find(&"wide_drill")) and shop._can_fit(shop.find(&"ore_bit")) and shop._can_fit(shop.find(&"fault_line")),
			"the drilling path's parts only turn up once Long Drill is fitted")
	_check(player.drill_cells(down, Vector2i.DOWN) == [down, down + Vector2i.DOWN], "Long Drill: every hit also drills the block behind")
	shop.buy(shop.find(&"wide_drill"))
	_check(player.drill_cells(down, Vector2i.DOWN).size() == 6 and player.drill_cells(down + Vector2i.RIGHT, Vector2i.RIGHT).has(down + Vector2i(2, 1)), "Wide Drill: also the blocks on each side (3 wide)")
	for cell in player.drill_cells(down, Vector2i.DOWN):
		terrain.set_block(cell, Terrain.Block.STONE)
	player._hit(down)
	var all_hit := player.drill_cells(down, Vector2i.DOWN).all(func(cell: Vector2i) -> bool: return terrain.damage_at(cell) > 0.0)
	var target_damage := terrain.damage_at(down)
	var halved := player.drill_cells(down, Vector2i.DOWN).all(func(cell: Vector2i) -> bool:
		return cell == down or is_equal_approx(terrain.damage_at(cell), target_damage * Player.EXTRA_DRILL_SHARE))
	_check(all_hit and halved, "one drill hit damages all 6 blocks: the target fully, the other 5 at 50%")
	# Compass parts: arrows to the nearest shop and gold ore.
	_check(compass.targets().is_empty(), "no compass arrows without the parts")
	player.stats.add_modifier(&"shop_compass", 1.0, 0.0, &"test_compass")
	player.stats.add_modifier(&"gold_finder", 1.0, 0.0, &"test_compass")
	var at_cell := terrain.cell_at(player.global_position)
	var gold_cell := at_cell + Vector2i(3, 2)
	terrain.set_block(gold_cell, Terrain.Block.GOLD)
	var aims: Dictionary = compass.targets()
	var shop_rect := terrain.nearest_shop(at_cell)
	_check(aims.has("shop") and shop_rect.has_area() and shop_rect.has_point(terrain.cell_at(aims.shop)) and shop_rect.position.y >= at_cell.y,
			"Trader's Compass points at the nearest shop below")
	_check(aims.has("gold") and terrain.cell_at(aims.gold) == gold_cell, "Gold Sniffer points at the nearest gold ore")
	terrain.set_block(gold_cell, Terrain.Block.STONE)
	var gold_above := at_cell + Vector2i(1, -1)
	var was_above := terrain.get_block(gold_above)
	terrain.set_block(gold_above, Terrain.Block.GOLD)
	aims = compass.targets()
	_check(not aims.has("gold") or terrain.cell_at(aims.gold).y >= at_cell.y, "... never at gold above the car")
	var far_gold := terrain.nearest_block_below(at_cell, Terrain.Block.GOLD)
	_check(far_gold == Terrain.NO_CELL or Vector2(far_gold - at_cell).length() > 3.0, "... and has no range limit (nearest below now %s)" % str(far_gold - at_cell))
	terrain.set_block(gold_above, was_above)
	player.stats.remove_source(&"test_compass")
	# Gas Radar: the nearest open gas station below, within its range.
	var radar_station := Terrain.NO_CELL
	for radar_found: Vector2i in npc_found[&"station"]:
		if stations.is_open(radar_found):
			radar_station = radar_found
			break
	var radar_from := radar_station + Vector2i(0, -3)
	var radar_near := compass.nearest_station(radar_from)
	_check(radar_station != Terrain.NO_CELL and radar_near != Terrain.NO_CELL
			and Vector2(radar_near - radar_from).length() <= 3.01 and radar_near.y >= radar_from.y, "Gas Radar: finds the nearest open gas station below within range")
	_check(compass.nearest_station(radar_station + Vector2i(0, 1)) != radar_station, "... never one above the car")
	stations.enabled = false
	_check(compass.nearest_station(radar_from) == Terrain.NO_CELL, "... and none for machines without fuel")
	stations.enabled = true
	var far_from := radar_from + Vector2i(0, 200)
	var far_station := compass.nearest_station(far_from)
	var radar_far_ok := far_station != Terrain.NO_CELL and far_station.y >= far_from.y
	for cy in range(Terrain.chunk_of(far_from).y, Terrain.chunk_of(far_from).y + 6):
		for cx in range(Terrain.chunk_of(far_from).x - 6, Terrain.chunk_of(far_from).x + 7):
			var other_station := terrain.npc_cell(Vector2i(cx, cy), &"station")
			if other_station != Terrain.NO_CELL and other_station.y >= far_from.y:
				radar_far_ok = radar_far_ok and Vector2(other_station - far_from).length() >= Vector2(far_station - far_from).length() - 0.01
	_check(radar_far_ok, "... with no range limit: it finds the nearest one anywhere below (from 200 m deeper: %s away)" % str(far_station - far_from))
	var radar := shop.find(&"gas_radar")
	player.stats.add_modifier(&"station_radar", 1.0, 0.0, &"test_radar")
	var radar_aim: Dictionary = compass.targets()
	player.stats.remove_source(&"test_radar")
	_check(radar.rarity == UpgradeData.Rarity.COMMON and radar.max_level() == 1 and radar.fuel_only and radar_aim.has("station"),
			"Gas Radar: common, one level, fuel machines only; its arrow shows the nearest station")
	var no_worm_parts := basic_parts.all(func(u: UpgradeData) -> bool: return not String(u.stat).contains("worm") and u.stat != &"move_speed")
	_check(no_worm_parts and not "stall_every" in worm, "no part affects the worm or driving speed")
	var rolled_rare: Array = shop._roll(1)[1]
	_check(rolled_rare.size() == 1 and not (rolled_rare[0] as UpgradeData).id in [&"long_drill", &"wide_drill"] or rolled_rare.is_empty(), "fitted rare parts aren't stocked again")
	# Legendary parts.
	# Bedrock Breaker: bedrock can be dug, at BEDROCK_DRILL_HEALTH.
	var bedrock_cell := terrain.cell_at(player.global_position) + Vector2i(0, 5)
	terrain.set_block(bedrock_cell, Terrain.Block.BEDROCK)
	var bedrock_hard := not terrain.is_diggable(bedrock_cell) and not terrain.damage_block(bedrock_cell, 1000.0) and terrain.has_block(bedrock_cell)
	_check(shop.buy(shop.find(&"bedrock_breaker")) and not shop.buy(shop.find(&"bedrock_breaker")), "Bedrock Breaker is a one-off")
	await _frames(1)
	var bedrock_soft := terrain.is_diggable(bedrock_cell) and terrain.health(bedrock_cell) == Terrain.BEDROCK_DRILL_HEALTH
	terrain.damage_block(bedrock_cell, Terrain.BEDROCK_DRILL_HEALTH - 1.0)
	var bedrock_holds := terrain.has_block(bedrock_cell)
	terrain.damage_block(bedrock_cell, 1.0)
	var seller_floor := terrain.shops[-1].position + Vector2i.DOWN  # (the first shop's tile was dug around by earlier steps)
	_check(terrain.is_npc_floor(seller_floor) and not terrain.is_diggable(seller_floor) and not terrain.damage_block(seller_floor, 1000.0) and terrain.has_block(seller_floor),
			"... but the bedrock under a seller or miner never breaks")
	_check(bedrock_hard and bedrock_soft and bedrock_holds and not terrain.has_block(bedrock_cell),
			"Bedrock Breaker: bedrock can't be dug without it, with it it breaks after %d damage" % Terrain.BEDROCK_DRILL_HEALTH)
	# Drilling path: Ore Bit, Rock Teeth, Gold Burner, Fault Line, Rebound
	# Hammer, Deep Bore, Gold Rush.
	var path_here := terrain.cell_at(player.global_position)
	var probe_ore := path_here + Vector2i(6, 4)
	terrain.set_block(probe_ore, Terrain.Block.GOLD)
	var gold_hit := player.drill_damage(probe_ore)
	shop.buy(shop.find(&"ore_bit"))
	var ore_bit_ok := is_equal_approx(player.drill_damage(probe_ore), gold_hit + 0.4)
	terrain.set_block(probe_ore, Terrain.Block.DIRT)
	var dirt_hit := player.drill_damage(probe_ore)
	terrain.set_block(probe_ore, Terrain.Block.STONE)
	var stone_hit := player.drill_damage(probe_ore)
	shop.buy(shop.find(&"rock_teeth"))
	var rock_teeth_ok := is_equal_approx(player.drill_damage(probe_ore), stone_hit + 0.4)
	terrain.set_block(probe_ore, Terrain.Block.DIRT)
	_check(ore_bit_ok and rock_teeth_ok and is_equal_approx(player.drill_damage(probe_ore), dirt_hit),
			"Ore Bit: +4 power on ores and crystals; Rock Teeth: +4 on rock; neither on dirt")
	terrain.set_block(probe_ore, -1)
	shop.buy(shop.find(&"gold_burner"))
	player.fuel = 50.0
	game._on_drop_collected(&"gold", player.global_position)
	var after_gold := player.fuel
	game._on_drop_collected(&"coal", player.global_position)
	_check(is_equal_approx(after_gold, 51.0) and is_equal_approx(player.fuel, 51.0), "Gold Burner: every gold collected restores +1 fuel (not other ores)")
	Run.take_inventory()
	player.fuel = player.max_fuel()
	# Fuel parts: only for machines that use fuel.
	var fuel_machine_fit := shop._can_fit(shop.find(&"gold_burner")) and shop._can_fit(shop.find(&"ore_bit"))
	player.uses_fuel = false
	var no_fuel_fit := not shop._can_fit(shop.find(&"gold_burner")) and not shop._can_fit(shop.find(&"lean_mixture")) and shop._can_fit(shop.find(&"ore_bit"))
	player.uses_fuel = true
	_check(fuel_machine_fit and no_fuel_fit, "fuel parts only for fuel machines")
	# Gold Tread: +4 wheel power a level while the cargo holds 10+ gold.
	player.stats.add_modifier(&"gold_tread", 8.0, 0.0, &"test_tread")
	Run.take_inventory()
	Run.add_item(&"gold", Player.TREAD_GOLD - 1)
	var tread_short := player.tread_power()
	Run.add_item(&"gold")
	var tread_on := player.tread_power()
	var tread_tag: bool = hud.buff_texts().has("TREAD +8")
	Run.take_inventory()
	player.stats.remove_source(&"test_tread")
	# Cargo Compactor (owned): crystals ride free, a full hold still takes them.
	Run.take_inventory()
	drops._drops.clear()
	Run.add_item(&"coal", int(player.stats.get_value(&"cargo")))
	Run.add_item(&"ruby", 3)
	var compact_load := player.cargo_load()
	drops.spawn(&"amethyst", player.global_position)
	drops.spawn(&"coal", player.global_position)
	await _frames(30)
	_check(compact_load == int(player.stats.get_value(&"cargo")) and Run.inventory.get(&"amethyst", 0) == 1 and Run.inventory.get(&"coal", 0) == int(player.stats.get_value(&"cargo")),
			"Cargo Compactor: crystals take no cargo room (a full hold still picks up gems, not ore)")
	Run.take_inventory()
	drops._drops.clear()
	_check(tread_short == 0.0 and is_equal_approx(tread_on, 8.0) and tread_tag and shop.find(&"gold_tread").add == 4.0, "Gold Tread: +4 wheel power per level once the cargo holds %d gold (none with %d)" % [Player.TREAD_GOLD, Player.TREAD_GOLD - 1])
	# Fault Line: a broken dirt block shatters the touching dirt, without chaining.
	shop.buy(shop.find(&"fault_line"))
	var fault_cell := path_here + Vector2i.DOWN
	var fault_hits := player.drill_cells(fault_cell, Vector2i.DOWN)
	var saved_blocks := {}
	for dy in range(0, 4):
		for dx in range(-4, 5):
			var cell := fault_cell + Vector2i(dx, dy)
			saved_blocks[cell] = terrain.get_block(cell)
			terrain.set_block(cell, Terrain.Block.STONE)
	for cell in fault_hits:
		terrain.set_block(cell, Terrain.Block.DIRT)
	var side_dirt := fault_cell + Vector2i(2, 0)
	var far_dirt := fault_cell + Vector2i(3, 0)
	terrain.set_block(side_dirt, Terrain.Block.DIRT)
	terrain.set_block(far_dirt, Terrain.Block.DIRT)
	var stone_beside := fault_cell + Vector2i(-2, 0)
	player.hammer_count = 0
	player.stats.add_modifier(&"drill_power", 100.0, 0.0, &"test_power")  # one hit breaks dirt
	player._hit(fault_cell)
	player.stats.remove_source(&"test_power")
	_check(fault_hits.all(func(cell: Vector2i) -> bool: return not terrain.has_block(cell)) and not terrain.has_block(side_dirt)
			and terrain.get_block(far_dirt) == Terrain.Block.DIRT and terrain.damage_at(far_dirt) == 0.0
			and terrain.get_block(stone_beside) == Terrain.Block.STONE and terrain.damage_at(stone_beside) == 0.0,
			"Fault Line: the touching dirt shatters, other blocks don't, and it doesn't chain")
	# Rebound Hammer: every 4th hit +50%, shown on the HUD.
	shop.buy(shop.find(&"rebound_hammer"))
	for cell in fault_hits:
		terrain.set_block(cell, Terrain.Block.OBSIDIAN)
	var obsidian_hit := player.drill_damage(fault_cell)
	player.hammer_count = 0
	for i in 3:
		player._hit(fault_cell)
	var ready_shown: bool = player.hammer_ready() and hud.buff_texts().any(func(t: String) -> bool: return t.begins_with("HAMMER"))
	player._hit(fault_cell)
	var hammered := terrain.damage_at(fault_cell)
	_check(ready_shown and player.hammer_count == 0 and (is_equal_approx(hammered, obsidian_hit * 4.5) or (obsidian_hit * 4.5 >= 36.0 and not terrain.has_block(fault_cell))),
			"Rebound Hammer: the 4th hit deals +50%% (%.1f of %.1f), and the HUD shows when it's coming" % [hammered, obsidian_hit * 4.5])
	# Deep Bore: stacks per block broken digging down; Gold Rush: 3 hits +10 after gold.
	shop.buy(shop.find(&"deep_bore"))
	shop.buy(shop.find(&"gold_rush"))
	for cell in fault_hits:
		terrain.set_block(cell, Terrain.Block.DIRT)
	player.bore_stacks = 0
	player.stats.add_modifier(&"drill_power", 100.0, 0.0, &"test_power")
	player._hit(fault_cell)
	var one_stack := player.bore_stacks == 1 and is_equal_approx(player.bonus_power(), Player.BORE_STACK_POWER)
	player.bore_stacks = Player.BORE_MAX_STACKS
	terrain.set_block(fault_cell, Terrain.Block.DIRT)
	player._hit(fault_cell)
	var capped: bool = player.bore_stacks == Player.BORE_MAX_STACKS and hud.buff_texts().has("BORE x%d" % Player.BORE_MAX_STACKS)
	var bore_side := path_here + Vector2i.RIGHT
	var bore_side_was := terrain.get_block(bore_side)
	terrain.set_block(bore_side, Terrain.Block.OBSIDIAN)
	player._hit(bore_side)
	_check(one_stack and capped and player.bore_stacks == 0, "Deep Bore: +2 power per block broken digging down (10 stacks at most), cleared by drilling sideways")
	terrain.set_block(fault_cell, Terrain.Block.GOLD)
	terrain.damage_block(fault_cell, terrain.health(fault_cell) - 0.5)
	player.rush_hits = 0
	player._hit(fault_cell)
	var rushed := player.rush_hits == Player.RUSH_HITS and is_equal_approx(player.bonus_power(), Player.RUSH_POWER + player.bore_stacks * Player.BORE_STACK_POWER)
	player._hit(bore_side)
	_check(rushed and player.rush_hits == Player.RUSH_HITS - 1 and hud.buff_texts().has("GOLD RUSH 2"), "Gold Rush: gold ore gives the next 3 hits +10 power")
	player.rush_hits = 0
	player.stats.remove_source(&"test_power")
	terrain.set_block(bore_side, bore_side_was)
	for cell: Vector2i in saved_blocks:
		terrain.set_block(cell, saved_blocks[cell])
	await _frames(5)
	# Chainsaw Wheels: driving cuts the floor under the wheels.
	var floor_row := terrain.cell_at(player.global_position).y + 1
	var floor_x := terrain.cell_at(player.global_position).x
	var reset_floor := func() -> void:
		for x in range(floor_x - 3, floor_x + 4):
			terrain.set_block(Vector2i(x, floor_row), Terrain.Block.STONE)
	var floor_cut := func() -> bool:
		for x in range(floor_x - 3, floor_x + 4):
			var cell := Vector2i(x, floor_row)
			if terrain.damage_at(cell) > 0.0 or not terrain.has_block(cell):
				return true
		return false
	reset_floor.call()
	await _frames(3)
	Input.action_press(&"move_right")
	await _frames(12)
	Input.action_release(&"move_right")
	var plain_wheels: bool = not floor_cut.call()
	Input.action_press(&"move_left")
	await _frames(12)
	Input.action_release(&"move_left")
	var styles_locked := UpgradeData.chosen_playstyle() == &"long_drill" and not shop._can_fit(shop.find(&"spiked_wheels")) \
			and not shop._can_fit(shop.find(&"helicopter_wings")) and not shop.buy(shop.find(&"spiked_wheels"))
	var style_rolls_ok := true
	for i in 100:
		var style_roll := shop._roll(i)
		style_rolls_ok = style_rolls_ok and not (style_roll[0] + style_roll[1] + [style_roll[2]]).any(func(u) -> bool: return u != null and u.id in [&"spiked_wheels", &"helicopter_wings"])
	_check(styles_locked and style_rolls_ok, "once Long Drill is fitted, the other playstyles' key parts (Spiked Wheels, Helicopter Wings) never turn up")
	Run.upgrades.erase(&"long_drill")  # the tests try every playstyle in one run
	var drive_locked := not shop._can_fit(shop.find(&"battering_ram")) and not shop._can_fit(shop.find(&"side_bit"))
	shop.buy(shop.find(&"spiked_wheels"))
	_check(drive_locked and shop._can_fit(shop.find(&"battering_ram")) and shop._can_fit(shop.find(&"side_bit")), "the driving path's parts only turn up once Spiked Wheels are fitted")
	_check(player.wheel_cells().size() >= 1 and player.wheel_cells().all(func(c: Vector2i) -> bool: return c.y == floor_row), "the wheels sit on the floor row")
	Input.action_press(&"move_right")
	await _frames(12)
	Input.action_release(&"move_right")
	_check(plain_wheels and floor_cut.call(), "Spiked Wheels: driving cuts the blocks under the wheels (plain wheels don't)")
	# Standing still with a direction held (drilling a wall): the wheels don't cut the floor.
	reset_floor.call()
	await _frames(3)
	var spins := [0]
	var count_spin := func() -> void: spins[0] += 1
	player.drilled.connect(count_spin)
	player.velocity = Vector2.ZERO
	var spin_cell: Vector2i = player.wheel_cells()[0]
	var spin_grounded := player.is_grounded()
	player._saw_floor(Player.DRILL_TICK * 2.0 + 0.001, 1)
	player.drilled.disconnect(count_spin)
	_check(spin_grounded and spins[0] == 0 and terrain.has_block(spin_cell) and terrain.damage_at(spin_cell) == 0.0,
			"Spiked Wheels: standing still (drilling a wall) the wheels don't cut the floor")
	reset_floor.call()
	player._wheel_bite()
	var bitten := terrain.damage_at(spin_cell)
	reset_floor.call()
	player._cut_floor(player.stats.get_value(&"wheel_saw"))
	_check(is_equal_approx(bitten, terrain.damage_at(spin_cell) * Player.WHEEL_BITE), "Spiked Wheels: rolling onto a new cell bites its floor for %dx a cut" % roundi(Player.WHEEL_BITE))
	reset_floor.call()
	player.stats.remove_source(&"upgrade_spiked_wheels")
	Input.action_press(&"move_left")
	await _frames(12)
	Input.action_release(&"move_left")
	reset_floor.call()
	await _frames(20)
	# Driving path. Scrap Trailer: cargo, tank and wheel power; it and the Wide Plough widen the cut.
	var cargo_before := player.stats.get_value(&"cargo")
	var tank_before := player.max_fuel()
	var wheels_plain := player.wheel_cells()
	shop.buy(shop.find(&"scrap_trailer"))
	var below_car := terrain.cell_at(player.global_position) + Vector2i.DOWN
	_check(is_equal_approx(player.stats.get_value(&"cargo"), cargo_before + Player.TRAILER_CARGO) and is_equal_approx(player.max_fuel(), tank_before + Player.TRAILER_FUEL)
			and is_equal_approx(player.stats.get_value(&"wheel_power"), Player.TRAILER_WHEEL_POWER) and player.wheel_cells() == wheels_plain,
			"Scrap Trailer: +10 cargo, +50 tank, +5 wheel power (it doesn't cut on its own)")
	shop.buy(shop.find(&"wide_plough"))
	_check(player.wheel_cells().has(below_car + Vector2i(player.facing, 0)) and player.wheel_cells().has(below_car - Vector2i(player.facing, 0)),
			"Wide Plough: the cut covers the car + the trailer + one more cell ahead")
	# The trailer rolls over a 1-block hole; a run-up into a wall rams it.
	shop.buy(shop.find(&"battering_ram"))
	var rams := [0]
	player.rammed.connect(func(_c: Vector2i) -> void: rams[0] += 1)
	var road_x := terrain.cell_at(player.global_position).x
	var road_row := terrain.cell_at(player.global_position).y
	terrain.ensure_area(Rect2i(road_x - 4, road_row - 3, 14, 6))
	var road_saved := {}
	for x in range(road_x - 2, road_x + 8):
		for y in range(road_row - 2, road_row + 2):
			road_saved[Vector2i(x, y)] = terrain.get_block(Vector2i(x, y))
			terrain.set_block(Vector2i(x, y), Terrain.Block.STONE if y == road_row + 1 else -1)
	var road_hole := Vector2i(road_x + 2, road_row + 1)
	var road_wall := Vector2i(road_x + 6, road_row)
	terrain.set_block(road_hole, -1)
	terrain.set_block(road_wall, Terrain.Block.STONE)
	player.stats.add_modifier(&"wheel_saw", -1.0, 0.0, &"test_no_saw")  # keep the road whole
	await _frames(2)
	player.global_position = terrain.cell_center(Vector2i(road_x, road_row))
	player.velocity = Vector2.ZERO
	await _frames(20)
	Input.action_press(&"move_right")
	await _frames(90)
	Input.action_release(&"move_right")
	var road_cell := terrain.cell_at(player.global_position)
	_check(road_cell.y == road_row and road_cell.x > road_hole.x, "Scrap Trailer: driving rolls over a 1-block hole (at %s)" % str(road_cell - Vector2i(road_x, road_row)))
	_check(rams[0] >= 1 and (not terrain.has_block(road_wall) or terrain.damage_at(road_wall) > 0.0), "Battering Ram: a run-up into a wall rams it (3x dig damage)")
	player.stats.remove_source(&"test_no_saw")
	# Road Fury, Gold Grinder, Gold Odometer, Side Bit, Gold Ballast, Freewheel Hub.
	shop.buy(shop.find(&"road_fury"))
	player.run_cells = 4
	var fury_four := player.fury_stacks() == 4
	player.run_cells = 30
	_check(fury_four and player.fury_stacks() == Player.FURY_MAX_STACKS and hud.buff_texts().has("FURY x%d" % Player.FURY_MAX_STACKS), "Road Fury: a stack per cell driven straight, 10 at most")
	player.run_cells = 0
	shop.buy(shop.find(&"gold_grinder"))
	var grind_cells := player.wheel_cells()
	for cell in grind_cells:
		terrain.set_block(cell, Terrain.Block.STONE)
	terrain.set_block(grind_cells[0], Terrain.Block.GOLD)
	terrain.damage_block(grind_cells[0], terrain.health(grind_cells[0]) - 0.1)
	player.grinder_cuts = 0
	player._cut_floor(1.0)
	var ground_gold := player.grinder_cuts == Player.GRINDER_CUTS
	player._cut_floor(1.0)
	_check(ground_gold and player.grinder_cuts == Player.GRINDER_CUTS - 1 and hud.buff_texts().has("GRINDER %d" % (Player.GRINDER_CUTS - 1)), "Gold Grinder: wheel-cut gold doubles the next 5 cuts")
	player.grinder_cuts = 0
	shop.buy(shop.find(&"gold_odometer"))
	var nuggets := [0]
	player.odometer_gold.connect(func(_at: Vector2) -> void: nuggets[0] += 1)
	player.odometer = 0
	for i in Player.ODOMETER_CELLS:
		player._count_odometer()
	_check(nuggets[0] == 1 and player.odometer == 0 and hud.buff_texts().has("ODO 0/%d" % Player.ODOMETER_CELLS), "Gold Odometer: a gold nugget every 15 cells driven")
	shop.buy(shop.find(&"side_bit"))
	shop.buy(shop.find(&"gold_ballast"))
	Run.take_inventory()
	var no_ballast := is_equal_approx(player.side_power(), 4.0)
	Run.add_item(&"gold", 3)
	var three_gold := is_equal_approx(player.ballast_power(), 3.0)
	Run.add_item(&"gold", 10)
	_check(no_ballast and three_gold and is_equal_approx(player.ballast_power(), 5.0) and is_equal_approx(player.side_power(), 9.0),
			"Side Bit: +4 sideways power; Gold Ballast: +1 per gold in cargo, 5 per level at most")
	Run.take_inventory()
	for id: StringName in [&"scrap_trailer", &"wide_plough", &"battering_ram", &"road_fury", &"gold_grinder", &"gold_odometer", &"side_bit", &"gold_ballast", &"spiked_wheels"]:
		player.stats.remove_source(StringName("upgrade_" + id))
		Run.upgrades.erase(id)
	for cell: Vector2i in road_saved:
		terrain.set_block(cell, road_saved[cell])
	for cell in grind_cells:
		terrain.set_block(cell, Terrain.Block.STONE)
	await _frames(2)
	player.global_position = terrain.cell_center(Vector2i(road_x, road_row))
	player.velocity = Vector2.ZERO
	await _frames(30)
	# Helicopter Wings: hold fly_up to climb (room above cleared first).
	var heli_cell := terrain.cell_at(player.global_position)
	for dy in range(1, 4):
		for dx in range(-1, 2):
			terrain.set_block(heli_cell + Vector2i(dx, -dy), -1)
	await _frames(3)
	var ground_y := player.global_position.y
	Input.action_press(&"fly_up")
	await _frames(10)
	var grounded := absf(player.global_position.y - ground_y) < 1.0
	var locked := not shop._can_fit(shop.find(&"rotor_saw"))
	shop.buy(shop.find(&"helicopter_wings"))
	_check(locked and shop._can_fit(shop.find(&"rotor_saw")), "the Rotor Saw part only turns up once Helicopter Wings are fitted")
	await _frames(20)
	var climbed := ground_y - player.global_position.y
	Input.action_release(&"fly_up")
	_check(grounded and climbed > 40.0, "Helicopter Wings: holding fly_up lifts the car (%.0f px; can't fly without them)" % climbed)
	var hull_before_drop := player.hull
	await _frames(60)
	_check(player.is_on_floor() and is_equal_approx(player.hull, hull_before_drop), "... and it drops back down when released")
	# Flying into a side wall doesn't drill it (only on the floor).
	var fly_hits := [0]
	var count_hit := func() -> void: fly_hits[0] += 1
	player.drilled.connect(count_hit)
	heli_cell = terrain.cell_at(player.global_position)
	var wall_cells: Array[Vector2i] = []
	for dy in range(0, 4):
		for side in [-1, 1]:
			wall_cells.append(heli_cell + Vector2i(side, -dy))
	var reset_walls := func() -> void:
		for cell: Vector2i in wall_cells:
			terrain.set_block(cell, Terrain.Block.DIRT)
	reset_walls.call()
	await _frames(3)
	Input.action_press(&"fly_up")
	await _frames(6)  # airborne first: on the floor any car drills sideways
	Input.action_press(&"move_right")
	await _frames(40)
	var flying_dug: int = fly_hits[0]
	Input.action_release(&"fly_up")
	Input.action_release(&"move_right")
	_check(flying_dug == 0, "flying into a wall doesn't drill it")
	await _frames(40)
	# Rotor Saw: flying chews the blocks beside and above, no fuel or ticks per hit.
	reset_walls.call()
	terrain.set_block(heli_cell + Vector2i.DOWN, Terrain.Block.STONE)
	player.global_position = terrain.cell_center(heli_cell)
	player.velocity = Vector2.ZERO
	await _frames(20)
	shop.buy(shop.find(&"rotor_saw"))
	await _frames(3)
	fly_hits[0] = 0
	Input.action_press(&"fly_up")
	await _frames(20)
	Input.action_release(&"fly_up")
	var sawn := wall_cells.filter(func(cell: Vector2i) -> bool: return terrain.damage_at(cell) > 0.0 or not terrain.has_block(cell)).size()
	_check(sawn >= 2 and fly_hits[0] == 0, "Rotor Saw: flying saws the blocks beside the car (%d) without drill hits (no fuel or ticks)" % sawn)
	player.drilled.disconnect(count_hit)
	for cell: Vector2i in wall_cells:
		terrain.set_block(cell, -1)
	await _frames(40)
	# Long Blades and Saw Teeth (need the Rotor Saw), Skyhook Magnet, Lean Mixture, Gold Lift.
	_check(player.rotor_cells().size() == 5, "the Rotor Saw reaches the 5 cells beside and above")
	var rotor_cell := terrain.cell_at(player.global_position) + Vector2i(1, -1)
	terrain.set_block(rotor_cell, Terrain.Block.DIRT)
	var rotor_before := player.drill_damage(rotor_cell, player.stats.get_value(&"rotor_power"))
	shop.buy(shop.find(&"long_blades"))
	shop.buy(shop.find(&"saw_teeth"))
	_check(player.rotor_cells().size() == 14 and is_equal_approx(player.drill_damage(rotor_cell, player.stats.get_value(&"rotor_power")), rotor_before + 0.3),
			"Long Blades: the Rotor Saw reaches 2 blocks out; Saw Teeth: +3 power on its hits")
	terrain.set_block(rotor_cell, -1)
	player.stats.add_modifier(&"magnet_range", 2.0, 0.0, &"test_skyhook")
	shop.buy(shop.find(&"skyhook_magnet"))
	shop.buy(shop.find(&"lean_mixture"))
	shop.buy(shop.find(&"gold_lift"))
	var ground_range := player.magnet_range()
	player.fuel = 100.0
	Input.action_press(&"fly_up")
	await _frames(6)
	var sky_range := player.magnet_range()
	var fuel_before_burn := player.fuel
	player._use_fuel(1.0, 0)  # one second hovering
	var burned := fuel_before_burn - player.fuel
	var gold_fuel := player.fuel
	game._on_drop_collected(&"gold", player.global_position)
	var lifted := player.fuel - gold_fuel
	var flight_cam: Camera2D = player.get_node("Camera2D")
	var zoom_plain := flight_cam.zoom.x
	shop.buy(shop.find(&"lookout_rotor"))
	await _frames(40)
	var zoom_lookout := flight_cam.zoom.x
	Input.action_release(&"fly_up")
	await _frames(40)
	_check(is_equal_approx(zoom_plain, 1.0) and zoom_lookout < 0.8 and is_equal_approx(flight_cam.zoom.x, 1.0),
			"Lookout Rotor: flying eases the camera out (%.2f), landing eases it back" % zoom_lookout)
	player.stats.remove_source(&"test_skyhook")
	Run.take_inventory()
	_check(is_equal_approx(sky_range, ground_range * 2.0) and ground_range >= 2.0, "Skyhook Magnet: magnet range doubles while flying (%.0f -> %.0f)" % [ground_range, sky_range])
	_check(is_equal_approx(burned, player.idle_fuel_use + Player.FLY_FUEL_USE - 0.15), "Lean Mixture: flying burns 0.15 fuel/s less (%.2f a second)" % burned)
	_check(is_equal_approx(lifted, 2.0), "Gold Lift: gold collected while flying restores +1 more fuel (with Gold Burner: %.1f)" % lifted)
	await _frames(40)
	# Pogo Stomp: a long landing stomps the ground (wider from higher up), no fall damage, and hops back up.
	_check(not shop._can_fit(shop.find(&"spring_coil")), "Spring Coil only turns up once Pogo Stomp is fitted")
	shop.buy(shop.find(&"pogo_stomp"))
	_check(player.pogo_cells(3.0).size() == 1 and player.pogo_cells(6.0).size() == 3 and player.pogo_cells(10.0).size() == 5,
			"Pogo Stomp hits 1 block, 3 from a 5-block fall, 5 from a 9-block fall")
	var pogo_home := player.global_position
	var pogo_top := terrain.cell_at(player.global_position) + Vector2i(0, 14)
	terrain.ensure_area(Rect2i(pogo_top - Vector2i(4, 2), Vector2i(9, 12)))
	for y in range(-1, 8):
		for dx in range(-3, 4):
			terrain.set_block(pogo_top + Vector2i(dx, y), Terrain.Block.STONE if y == 6 or y == -1 or absi(dx) == 3 else -1)
	for dx in range(-2, 3):
		terrain.set_block(pogo_top + Vector2i(dx, 7), Terrain.Block.STONE)
		terrain.set_block(pogo_top + Vector2i(dx, 1), Terrain.Block.STONE)
	var hops := [0]
	player.bounced.connect(func() -> void: hops[0] += 1)
	await _frames(2)
	player.global_position = terrain.cell_center(pogo_top)
	player.velocity = Vector2.ZERO
	await _frames(20)
	for dx in range(-2, 3):
		terrain.set_block(pogo_top + Vector2i(dx, 1), -1)
	var pogo_hull := player.hull
	var charges: Array[int] = []
	for f in 40:
		await get_tree().physics_frame
		charges.append(player.pogo_charge())
	var stomped := terrain.get_block(pogo_top + Vector2i(0, 6)) == -1 and terrain.get_block(pogo_top + Vector2i(1, 6)) == Terrain.Block.STONE
	_check(charges.has(1) and not charges.has(3), "the springs glow as the fall gets long enough for a wider stomp")
	_check(stomped and hops[0] >= 1 and is_equal_approx(player.hull, pogo_hull),
			"Pogo Stomp: a 5-block fall breaks the stone below (1 wide), hops back up and does no fall damage")
	player.global_position = pogo_home
	player.velocity = Vector2.ZERO
	await _frames(40)
	# Take the rare parts off again for the tests below.
	for cell in player.drill_cells(down, Vector2i.DOWN):
		terrain.set_block(cell, -1 if cell == down else Terrain.Block.DIRT)
	for part in rares:
		player.stats.remove_source(StringName("upgrade_" + part.id))
		Run.upgrades.erase(part.id)
	await _frames(10)

	# --- Dev console & cheats (debug builds) ---
	_check(Dev.enabled, "dev tools are on in debug builds")
	Dev.print_line("smoke test line")
	_check(Dev._lines[-1].ends_with("smoke test line"), "console keeps printed lines")
	Dev.toggle()
	_check(Dev.is_open() and Dev.current_tab() == Dev.TAB_CHEATS, "the dev window opens on the Cheats tab by default")
	Dev.close()
	Dev.open(Dev.TAB_CHEATS)
	_check(Dev.is_open() and Dev.current_tab() == Dev.TAB_CHEATS and Dev._cheat_grid.get_child_count() == Dev._cheats.size(), "dev window: cheats tab lists the game's cheats (%d)" % Dev._cheats.size())
	Dev.open(Dev.TAB_CONSOLE)
	_check(Dev.is_open() and Dev.current_tab() == Dev.TAB_CONSOLE and Dev._log.text.contains("smoke test line"), "dev window: console tab shows the log")
	_check(Dev._lines[-1].contains(":") and Dev._lines[-1].contains("."), "console lines carry a clock time")
	Dev.close()
	_check(not Dev.is_open(), "dev window closes")
	_cheat("Game speed")
	_check(Engine.time_scale == 2.0, "game speed cheat (x2)")
	while Engine.time_scale != 1.0:
		_cheat("Game speed")
	var camera: Camera2D = player.get_node("Camera2D")
	var zooms: Array[float] = []
	for i in 4:
		_cheat("Zoom out")
		zooms.append(camera.zoom.x)
	_check(zooms == [0.75, 0.5, 0.25, 0.25], "zoom out steps x0.75 → x0.5 → x0.25, then stops %s" % str(zooms))
	_cheat("Zoom reset")
	_cheat("Zoom in")
	_check(camera.zoom.x == 1.5, "zoom in steps to x1.5 (x%.2f)" % camera.zoom.x)
	_cheat("Zoom reset")
	_check(is_equal_approx(camera.zoom.x, 1.0), "zoom reset cheat")
	_cheat("God mode")
	var god_hull := player.hull
	player.take_damage(50.0)
	_check(player.god_mode and player.hull == god_hull, "god mode: no hull damage")
	_cheat("God mode")
	_cheat("Infinite fuel")
	var cheat_fuel := player.fuel
	await _frames(10)
	_check(player.fuel == cheat_fuel, "infinite fuel: no fuel use")
	_cheat("Infinite fuel")
	var cheat_money := Run.money
	_cheat("+$1000")
	_check(Run.money == cheat_money + 1000, "money cheat")
	_cheat("Super drill")
	_check(player.stats.get_value(&"drill_power") >= 1000.0, "super drill cheat")
	_cheat("Super drill")
	_check(player.stats.get_value(&"drill_power") < 1000.0, "super drill turns off")
	var tp_from := terrain.cell_at(player.global_position)
	var tp_worm := worm.head
	_cheat("Teleport down 10 m")
	_check(terrain.cell_at(player.global_position) == tp_from + Vector2i(0, 10) and worm.head == tp_worm, "teleport down 10 m (the worm doesn't move)")
	await _frames(20)
	_check(not player.is_dead, "the car survives the teleport")

	# --- Damage ---
	var hull_before := player.hull
	player.take_damage(10.0)
	_check(is_equal_approx(player.hull, hull_before - 10.0) and not player.is_dead, "damage reduces hull")

	# --- Break effect ---
	var break_fx: BreakFx = game.get_node("BreakFx")
	await _frames(60)  # let earlier debris settle
	var fx_cell := terrain.cell_at(player.global_position) + Vector2i(0, 3)
	terrain.set_block(fx_cell, Terrain.Block.STONE)
	var fx_before := break_fx.particle_count()
	terrain.remove_block(fx_cell, &"drill", Vector2i.DOWN)
	_check(break_fx.particle_count() > fx_before, "a drilled block bursts into debris (%d particles)" % (break_fx.particle_count() - fx_before))
	await _frames(60)
	_check(break_fx.particle_count() == 0, "debris fades away")

	# --- Worm ---
	var eaten_shop: Rect2i = terrain.shops[-1]
	var eaten_cell := eaten_shop.position
	worm.head = eaten_cell + Vector2i(-4, 0)
	worm.turns = 0
	worm.step_toward(eaten_cell)
	_check(break_fx.particle_count() > 0, "blocks the worm eats burst into debris too")
	_check(not terrain.shops.has(eaten_shop) and terrain.shop_at(eaten_cell) == -1, "the worm destroys a shop it bites into")
	worm.active = true
	var here := terrain.cell_at(player.global_position)
	# Put the worm far up and to the roomier side so the x and y rules are both visible.
	var side := 1  # the worm starts to the left
	worm.head = here + Vector2i(-10 * side, -8)
	worm.turns = 0
	var before := worm.head
	var path_from := worm.path.size()
	worm.ticks = 0
	worm.add_ticks(Worm.TICKS_PER_TURN - 1, here)
	_check(worm.head == before and worm.ticks == Worm.TICKS_PER_TURN - 1, "the worm waits until %d ticks are spent" % Worm.TICKS_PER_TURN)
	var turned := [0]
	worm.turned.connect(func() -> void: turned[0] += 1)
	worm.add_ticks(1, here)
	_check(worm.head == before + Vector2i(2 * side, 0) and worm.ticks == 0 and turned[0] == 1, "1st turn: the worm goes 2 along x, not along y")
	worm.add_ticks(Worm.TICKS_PER_TURN, here)
	_check(worm.head == before + Vector2i(2 * side, 1), "2nd turn: only 1 row along y, not along x")
	worm.add_ticks(Worm.TICKS_PER_TURN + 3, here)
	_check(worm.head == before + Vector2i(4 * side, 1) and worm.ticks == 3, "3rd turn: 2 along x again, not along y (3 ticks carried over)")
	var straight := true
	for i in worm.path.size() - 1:
		var hop := worm.path[i] - worm.path[i + 1]
		straight = straight and absi(hop.x) + absi(hop.y) <= 1
	_check(straight and path_from > 0, "the worm never moves diagonally (%d path cells)" % worm.path.size())
	var deep_turns := worm.turns
	worm.add_ticks(Worm.TICKS_PER_TURN * 2, Vector2i(here.x, 331))
	worm.head = here + Vector2i(-10 * side, -8)
	_check(worm.turns - deep_turns == 2, "the worm takes 1 turn per %d ticks at any depth" % Worm.TICKS_PER_TURN)
	var game_ticks := worm.turns
	worm.ticks = 0
	game.spend_ticks(Worm.TICKS_PER_TURN)
	_check(worm.turns == game_ticks + 1, "ticks the car spends reach the worm")
	worm.head = here + Vector2i(-side, -6)
	worm.turns = 0
	worm.step_toward(here)
	_check(worm.head.x == here.x, "with an x gap of 1 it moves just 1 along x")
	worm.step_toward(here)
	worm.step_toward(here)
	_check(worm.head.x == here.x, "with no x gap it stays in the player's column")
	_check(not terrain.has_block(worm.head) and not terrain.has_block(worm.head + Vector2i(Worm.HEAD_RADIUS, 0)), "the worm eats a %d-wide hole" % Worm.HEAD_SIZE)
	var steps := 0
	while not worm.has_caught(here) and steps < 500:
		worm.step_toward(here)
		steps += 1
	await _frames(3)
	_check(player.is_dead and Run.is_over, "the worm eats the player")
	_check(Run.end_reason.contains("worm"), "end reason mentions the worm")
	await _frames(2)
	_check(game_over.visible and get_tree().paused, "game over screen shown and game paused")
	_check(Profile.runs == 1 and Profile.best_depth == Run.max_depth, "run recorded (best depth %d m)" % Profile.best_depth)
	_check(not "money" in Profile and not "artifacts" in Profile and not "upgrades" in Profile, "nothing carries over between runs")
	Run.reset()
	_check(Run.upgrades.is_empty(), "shop upgrades reset with the run")

	print("SMOKE TEST %s" % ("PASSED" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().paused = false
	get_tree().quit(1 if _failures else 0)


## Presses the Dev panel cheat with this label.
func _cheat(label: String) -> void:
	for cheat in Dev._cheats:
		if cheat.label == label:
			Dev._run_cheat(cheat)
			return
	_check(false, "cheat '%s' exists" % label)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await get_tree().create_timer(seconds, true, true).timeout
	Input.action_release(action)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
