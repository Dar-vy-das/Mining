extends Node
## Gameplay smoke test. Run headless from the project folder:
##   godot --headless res://tests/smoke_test.tscn
## Exits with code 0 on success, 1 on failure.

const GAME := preload("res://scenes/game/game.tscn")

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
	var skills: SkillManager = game.get_node("SkillManager")
	var skill_pick: SkillPickScreen = game.get_node("SkillPickScreen")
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
	_check(skills.pool.size() >= 10, "skill pool loaded (%d skills)" % skills.pool.size())
	_check(terrain.biomes.size() >= 3, "biomes loaded (%d)" % terrain.biomes.size())

	# Keep the worm still while testing everything else (re-enabled at the end).
	worm.active = false

	# --- Machines ---
	var menu: Node = load("res://scenes/menu/start_screen.tscn").instantiate()
	_check(menu.has_method(&"_machine_card"), "start screen script loads")
	menu.free()
	var machines := MachineData.load_all()
	_check(not machines.is_empty() and machines[0].id == &"basic", "machines loaded, Basic first (%d)" % machines.size())
	_check(player.machine != null and player.machine.id == &"basic" and skills.machine_id == &"basic", "run uses the selected machine (Basic)")
	_check(player.uses_fuel and is_equal_approx(player.max_fuel(), 250.0) and player.fuel > 240.0, "Basic runs on fuel with a 250 tank")
	_check(is_equal_approx(player.stats.get_value(&"value_gold"), 2.0) and is_equal_approx(player.stats.get_value(&"value_iron"), 1.0), "Basic: gold x2, other items x1")

	# --- Movement & digging ---
	var x0 := player.global_position.x
	await _hold(&"move_right", 0.5)
	_check(player.global_position.x > x0 + 50.0, "moves right")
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

	# --- Fuel ---
	var fuel_before := player.fuel
	await _frames(30)
	_check(player.fuel < fuel_before, "fuel drains over time")
	player.add_fuel(1000.0)
	_check(is_equal_approx(player.fuel, player.max_fuel()), "fuel refills up to max")
	# Drilling costs fuel per hit: a 5-health block at 1 damage/hit = 5 hits = 5 fuel.
	var clay_cell := terrain.cell_at(player.global_position) + Vector2i.DOWN
	terrain.set_block(clay_cell, Terrain.Block.CLAY)
	await _frames(5)
	player.add_fuel(1000.0)
	var fuel_start := player.fuel
	Input.action_press(&"dig_down")
	var hits := 0
	while terrain.get_block(clay_cell) == Terrain.Block.CLAY and hits < 600:
		await get_tree().physics_frame
		hits += 1
	Input.action_release(&"dig_down")
	var used := fuel_start - player.fuel
	_check(not terrain.has_block(clay_cell) and absf(used - 5.0) < 0.05, "drilling a 5-health block uses 5 fuel (used %.2f)" % used)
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
	var resume_hits := roundi(fuel_start - player.fuel)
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

	# Fuel guarantee: down every fuel column, each cache pays for digging to the next.
	var spawn_x := terrain.cell_at(terrain.spawn_position()).x
	_check(terrain.is_fuel_column(spawn_x), "the spawn column is a fuel column")
	var columns := 0
	var stray_fuel := 0
	var worst := ""
	var tightest := 1.0e9
	for x in range(strip_x, strip_x + 48):
		if not terrain.is_fuel_column(x):
			for y in range(1, 720):
				if terrain.get_block(Vector2i(x, y)) == Terrain.Block.FUEL:
					stray_fuel += 1
			continue
		columns += 1
		# Start with a full tank from the surface; refuel at each cache.
		var tank := player.max_fuel()
		for y in range(1, 720):
			var cell := Vector2i(x, y)
			var block := terrain.get_block(cell)
			if block == -1:
				if y > 10 and not terrain.is_shop_cell(cell):  # the test's own shaft is near the top
					worst = "x%d y%d is a cave" % [x, y]
					break
				continue
			if not terrain.is_diggable(cell):
				worst = "x%d y%d blocked (%d)" % [x, y, block]
				break
			tank -= terrain.health(cell)
			if tank < 0.0:
				worst = "x%d ran dry at y%d" % [x, y]
				break
			if block == Terrain.Block.FUEL:
				tightest = minf(tightest, tank)
				tank = minf(tank + terrain.fuel_amount(y), player.max_fuel())
	_check(columns >= 5 and worst == "", "digging down any fuel column never runs dry (%d columns, lowest %.0f fuel) %s" % [columns, tightest, worst])
	_check(stray_fuel == 0, "fuel only appears in fuel columns")
	_check(terrain.fuel_amount(10) < terrain.fuel_amount(400) and terrain.fuel_amount(400) <= player.max_fuel(), "caches refill more deeper, never more than the tank (%d / %d)" % [terrain.fuel_amount(10), terrain.fuel_amount(400)])
	var artifacts_ok := true
	var columns_used := {}
	for i in range(1, trail.size()):
		artifacts_ok = artifacts_ok and not terrain.is_fuel_column(trail[i].x) and trail[i].y >= Terrain.ARTIFACT_MIN_ROW
		columns_used[trail[i].x] = true
	_check(artifacts_ok, "artifacts never sit in fuel columns or near the top")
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

	# --- Artifacts & skills ---
	_check(not "level" in Run and not "xp" in Run, "no XP or levels in a run")
	var probe := terrain.cell_at(player.global_position) + Vector2i(0, 6)
	var money_before := Run.money
	terrain.set_block(probe, Terrain.Block.ARTIFACT)
	terrain.remove_block(probe, &"skill")
	await _frames(2)
	_check(Run.artifacts == 1 and Run.money == money_before, "digging an artifact collects it (and pays no money)")
	_check(skill_pick.is_open() and get_tree().paused, "an artifact opens the skill pick and pauses the game")
	var basic_only := true
	for i in 30:
		for data in skills.offer(3):
			basic_only = basic_only and data.pool == SkillData.Pool.ARTIFACT
	_check(basic_only, "artifacts offer only economic skills")
	var econ_only := true
	for data in skills.pool:
		for mod: Dictionary in data.stat_modifiers:
			econ_only = econ_only and (String(mod.stat).begins_with("income_") or String(mod.stat).begins_with("value_"))
	_check(econ_only, "skills only change prices")
	var unlimited := skills.pool.all(func(d: SkillData) -> bool: return d.max_level == 0)
	_check(unlimited, "skills have no level limit")
	var locked_ok := true
	for i in 30:
		for data in skills.offer(5):
			locked_ok = locked_ok and data.min_depth <= Run.max_depth
	var diamond: SkillData = skills.pool.filter(func(d: SkillData) -> bool: return d.id == &"diamond_cutter")[0]
	_check(locked_ok and diamond.min_depth > Run.max_depth, "item skills locked until their depth (diamond: %d m)" % diamond.min_depth)
	_check(skills.offer(3).size() == 3, "three skills offered at the surface")
	await get_tree().create_timer(SkillPickScreen.INPUT_DELAY + 0.1, true).timeout
	skill_pick.pick(0)
	await _frames(2)
	_check(not get_tree().paused and skills.owned_skills().size() == 1, "picking a card grants a skill and resumes")
	# Two artifacts at once give two picks in a row.
	for i in 2:
		terrain.set_block(probe, Terrain.Block.ARTIFACT)
		terrain.remove_block(probe, &"skill")
	await get_tree().create_timer(SkillPickScreen.INPUT_DELAY + 0.1, true).timeout
	skill_pick.pick(0)
	await get_tree().create_timer(SkillPickScreen.INPUT_DELAY + 0.1, true).timeout
	var second_open := skill_pick.is_open()
	skill_pick.pick(0)
	await _frames(2)
	_check(Run.artifacts == 3 and second_open and not skill_pick.is_open() and not get_tree().paused, "two artifacts give two skill picks")
	var picked := 0
	for skill: Skill in skills.owned_skills():
		picked += skill.level
	_check(picked == 3, "one skill level per artifact (%d)" % picked)

	# Every skill can be acquired and levelled without errors.
	for data in skills.pool:
		for i in 2:
			skills.acquire(data)
	_check(skills.owned_skills().size() == skills.pool.size(), "all %d skills acquired" % skills.pool.size())
	# Levels include the random card picked above.
	var coal_lv := skills.level_of(&"coal_broker")
	var ruby_lv := skills.level_of(&"ruby_dealer")
	var ore_mult := 1.0 + 0.2 * skills.level_of(&"ore_appraiser")
	var all_mult := 1.0 + 0.1 * skills.level_of(&"haggler")
	_check(is_equal_approx(player.stats.get_value(&"income_coal"), 5.0 * coal_lv) and is_equal_approx(player.stats.get_value(&"income_ruby"), 50.0 * ruby_lv), "item skills add 50% of base per level")
	_check(is_equal_approx(player.stats.get_value(&"value_ore"), ore_mult) and is_equal_approx(player.stats.get_value(&"value_all"), all_mult), "ore +20% and everything +10% per level")
	await _frames(10)

	# --- Money from mining ---
	terrain.set_block(probe, Terrain.Block.RUBY)
	money_before = Run.money
	terrain.remove_block(probe, &"skill")
	var ruby_pay := Run.money - money_before
	var gem_mult := 1.0 + 0.2 * skills.level_of(&"gem_appraiser")
	var ruby_expected := roundi((100 + 50 * ruby_lv) * gem_mult * all_mult)
	_check(ruby_pay == ruby_expected, "ruby pays (100 + %dx50) x %.1f x %.1f = $%d (got $%d)" % [ruby_lv, gem_mult, all_mult, ruby_expected, ruby_pay])
	money_before = Run.money
	terrain.set_block(probe, Terrain.Block.GOLD)
	terrain.remove_block(probe, &"skill")
	var gold_lv := skills.level_of(&"goldsmith")
	var gold_expected := roundi((50 + 25 * gold_lv) * 2.0 * ore_mult * all_mult)
	_check(Run.money - money_before == gold_expected, "Basic: gold (incl. Goldsmith) pays double = $%d (got $%d)" % [gold_expected, Run.money - money_before])
	_check(skills.pool.all(func(d: SkillData) -> bool: return d.machines == PackedStringArray(["basic"])), "every skill is for the Basic machine")
	skills.machine_id = &"other"
	_check(skills.offer(3).is_empty(), "other machines are offered no Basic skills")
	skills.machine_id = &"basic"
	money_before = Run.money
	for b in [Terrain.Block.DIRT, Terrain.Block.STONE, Terrain.Block.GRANITE, Terrain.Block.CLAY]:
		terrain.set_block(probe, b)
		terrain.remove_block(probe, &"skill")
	_check(Run.money == money_before, "dirt, clay, stone and granite pay nothing")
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
	for rect: Rect2i in in_strip:
		var cx := rect.position.x + Terrain.SHOP_HALF_WIDTH
		shops_ok = shops_ok and terrain.is_fuel_column(cx) and (rect.position.y - Terrain.SHOP_FIRST_ROW) % Terrain.SHOP_SPACING == 0
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				shops_ok = shops_ok and not terrain.has_block(Vector2i(x, y))
		for x in range(rect.position.x, rect.end.x):
			shops_ok = shops_ok and terrain.is_diggable(Vector2i(x, rect.end.y))
	var shallowest := terrain.shops[0]
	for rect in terrain.shops:
		if rect.position.y < shallowest.position.y:
			shallowest = rect
	_check(shallowest.position.y >= 30, "no shop before 30 m (first at %d m)" % shallowest.position.y)
	_check(shops_ok, "a shop cave every %d m in every %d columns, on fuel columns, open inside with a diggable floor (%d in 48 x 720 m)" % [Terrain.SHOP_SPACING, Terrain.SHOP_SEGMENT, in_strip.size()])
	var parts := UpgradeData.load_all().map(func(u: UpgradeData) -> StringName: return u.id)
	_check(parts == [&"drill_power", &"hull", &"fuel_tank", &"fuel_pickup", &"headlights"], "shop sells drill power, hull, fuel tank, fuel pickup and headlights %s" % str(parts))
	var first_shop := shallowest
	player.global_position = terrain.cell_center(Vector2i(first_shop.position.x + Terrain.SHOP_HALF_WIDTH, first_shop.end.y - 1))
	player.velocity = Vector2.ZERO
	await _frames(10)
	_check(shop.is_open() and get_tree().paused, "landing in a shop cave opens the shop and pauses")
	Run.spend_money(Run.money)
	_check(not shop.buy(shop.find(&"drill_power")) and Run.upgrade_level(&"drill_power") == 0, "can't buy parts without money")
	Run.add_money(5000)
	var cash := Run.money
	var power0 := player.stats.get_value(&"drill_power")
	_check(shop.buy(shop.find(&"drill_power")) and is_equal_approx(player.stats.get_value(&"drill_power"), power0 + 3.0) and Run.money == cash - 150, "Drill Bit: +3 drill power for $150")
	_check(not "drill_speed" in player.stats._base, "no drill speed stat (the game is turn-based)")
	shop.buy(shop.find(&"fuel_pickup"))
	player.fuel = 10.0
	var can := terrain.cell_at(player.global_position) + Vector2i(0, 6)
	terrain.set_block(can, Terrain.Block.FUEL)
	terrain.remove_block(can, &"skill")
	_check(is_equal_approx(player.fuel, 10.0 + terrain.fuel_amount(can.y) + 20.0), "Fuel Pump: fuel cans give a fixed +20 more (%.0f + 20)" % terrain.fuel_amount(can.y))
	player.take_damage(30.0)
	var hull0 := player.hull
	shop.buy(shop.find(&"hull"))
	_check(is_equal_approx(player.max_hull(), 140.0) and is_equal_approx(player.hull, hull0 + 40.0), "Armor Plating: +40 max hull, repaired by 40")
	var fuel0 := player.fuel
	shop.buy(shop.find(&"fuel_tank"))
	_check(is_equal_approx(player.max_fuel(), 325.0) and player.fuel > fuel0 + 74.0, "Fuel Tank: +75 tank, filled by 75")
	var tank := shop.find(&"fuel_tank")
	Run.add_money(100000)
	while shop.buy(tank):
		pass
	_check(Run.upgrade_level(&"fuel_tank") == tank.max_level() and tank.cost(Run.upgrade_level(&"fuel_tank")) == -1, "parts stop at max level (%d)" % tank.max_level())
	shop.close()
	await _frames(10)
	_check(not shop.is_open() and not get_tree().paused, "leaving the shop resumes, staying in the cave doesn't reopen it")
	game._check_shop(Vector2i(0, -1000))
	await _frames(3)
	_check(shop.is_open(), "coming back into the cave reopens the shop")
	shop.close()
	var electric_shop := MachineData.new()
	electric_shop.uses_fuel = false
	player.machine = electric_shop
	_check(not shop.upgrades().any(func(u: UpgradeData) -> bool: return u.id == &"fuel_tank"), "no fuel tank for machines without fuel")
	player.machine = MachineData.find(&"basic")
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

	# --- Visibility ---
	var darkness: Darkness = game.get_node("Darkness")
	var eye := player.global_position
	var b := float(Terrain.BLOCK_SIZE)
	_check(darkness.vision() == 5.0, "the car sees 5 blocks (%.0f)" % darkness.vision())
	_check(darkness.enabled and darkness.darkness_at(eye) == 0.0 and darkness.darkness_at(eye + Vector2(0, 3 * b)) == 0.0, "around the car is clear")
	_check(darkness.darkness_at(eye + Vector2(0, 7 * b)) > 0.9, "beyond vision is dark")
	var left_behind := eye + Vector2(0, 2 * b)
	player.global_position += Vector2(0, -8 * b)
	_check(darkness.darkness_at(left_behind) > 0.9, "ground the car moved away from goes dark again (no memory)")
	player.global_position -= Vector2(0, -8 * b)
	var edge_at := eye + Vector2(0, 5 * b)
	var edge_dark := darkness.darkness_at(edge_at)
	Run.add_money(100)
	shop.buy(shop.find(&"headlights"))
	_check(darkness.vision() == 6.0 and darkness.darkness_at(edge_at) < edge_dark, "Headlights: +1 vision (6 blocks), less dark at the old edge")
	_cheat("Darkness")
	_check(not darkness.enabled and not darkness.visible, "darkness cheat lifts the darkness")
	_cheat("Darkness")
	_check(darkness.enabled and darkness.visible, "and back on")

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
	var eaten_cell := eaten_shop.position + Vector2i(Terrain.SHOP_HALF_WIDTH, 0)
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
	worm.on_player_moved(here + Vector2i.UP, here)
	_check(worm.head == before + Vector2i(2 * side, 0), "1st move: the worm goes 2 along x, not along y")
	worm.on_player_moved(here + Vector2i.UP, here)
	_check(worm.head == before + Vector2i(2 * side, 1), "2nd move: only 1 row along y, not along x")
	worm.on_player_moved(here + Vector2i.UP, here)
	_check(worm.head == before + Vector2i(4 * side, 1), "3rd move: 2 along x again, not along y")
	var straight := true
	for i in worm.path.size() - 1:
		var hop := worm.path[i] - worm.path[i + 1]
		straight = straight and absi(hop.x) + absi(hop.y) <= 1
	_check(straight and path_from > 0, "the worm never moves diagonally (%d path cells)" % worm.path.size())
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
