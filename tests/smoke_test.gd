extends Node
## Gameplay smoke test. Run headless from the project folder:
##   godot --headless res://tests/smoke_test.tscn
## Exits with code 0 on success, 1 on failure.

const GAME := preload("res://scenes/game/game.tscn")

var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Profile.persist = false
	Profile.money = 0
	Profile.runs = 0
	Profile.best_depth = 0
	Profile.upgrades.clear()
	var game := GAME.instantiate()
	add_child(game)
	var player: Player = game.get_node("Player")
	var terrain: Terrain = game.get_node("Terrain")
	var collapse: Collapse = game.get_node("Collapse")
	var skills: SkillManager = game.get_node("SkillManager")
	var level_up: LevelUpScreen = game.get_node("LevelUpScreen")
	var game_over: GameOverScreen = game.get_node("GameOverScreen")
	# No natural level-ups while testing movement.
	player.stats.set_base(&"xp_gain", 0.0)

	await _frames(30)
	_check(player.is_on_floor(), "player lands on the surface")
	_check(skills.pool.size() >= 10, "skill pool loaded (%d skills)" % skills.pool.size())
	_check(terrain.biomes.size() >= 3, "biomes loaded (%d)" % terrain.biomes.size())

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

	# --- Terrain streaming & crystal depths ---
	terrain.ensure_generated(720)
	_check(terrain.biome_at(350).display_name != terrain.biome_at(10).display_name, "deeper rows use deeper biomes")
	var found := {}
	var too_shallow := []
	for y in range(terrain.pruned_to(), 720):
		for x in terrain.width:
			var block := terrain.get_block(Vector2i(x, y))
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
	print("      resources in 720 m: ", found)
	var ore_total := 0
	var crystal_total := 0
	for id: StringName in found:
		if Items.DATA[id].material == &"ore":
			ore_total += found[id]
		else:
			crystal_total += found[id]
	var ratio := crystal_total / float(ore_total)
	_check(ratio > 0.35 and ratio < 0.65, "crystals ~half as common as ores (%d vs %d, %.2f)" % [crystal_total, ore_total, ratio])

	# --- Level up & skills ---
	_check(Run.xp_needed(1) >= 30.0 and Run.xp_needed(5) > 150.0, "levelling curve is steep (L1 %d, L5 %d)" % [Run.xp_needed(1), Run.xp_needed(5)])
	player.stats.set_base(&"xp_gain", 1.0)
	var level_before := Run.level
	Run.add_xp(Run.xp_needed())
	await _frames(2)
	_check(Run.level == level_before + 1, "XP triggers level up")
	_check(level_up.is_open() and get_tree().paused, "level-up screen pauses the game")
	var basic_only := true
	for i in 30:
		for data in skills.offer(3):
			basic_only = basic_only and data.pool == SkillData.Pool.LEVEL_UP
	_check(basic_only, "level-up offers only economic skills")
	var econ_only := true
	for data in skills.pool:
		if data.pool == SkillData.Pool.LEVEL_UP:
			for mod: Dictionary in data.stat_modifiers:
				econ_only = econ_only and (String(mod.stat).begins_with("income_") or String(mod.stat).begins_with("value_"))
	_check(econ_only, "level-up skills only change prices")
	var unlimited := skills.pool.all(func(d: SkillData) -> bool: return d.max_level == 0)
	_check(unlimited, "level-up skills have no level limit")
	var locked_ok := true
	for i in 30:
		for data in skills.offer(5):
			locked_ok = locked_ok and data.min_level <= Run.level
	var diamond: SkillData = skills.pool.filter(func(d: SkillData) -> bool: return d.id == &"diamond_cutter")[0]
	_check(locked_ok and diamond.min_level > Run.level, "item skills locked until their level (diamond: Lv %d)" % diamond.min_level)
	await get_tree().create_timer(LevelUpScreen.INPUT_DELAY + 0.1, true).timeout
	level_up.pick(0)
	await _frames(2)
	_check(not get_tree().paused and skills.owned_skills().size() == 1, "picking a card grants a skill and resumes")

	# Every skill can be acquired and levelled without errors.
	for data in skills.pool:
		for i in 2:
			skills.acquire(data)
	_check(skills.owned_skills().size() == skills.pool.size(), "all %d skills acquired" % skills.pool.size())
	_check(is_equal_approx(player.stats.get_value(&"income_coal"), 10.0) and is_equal_approx(player.stats.get_value(&"income_ruby"), 100.0), "item skills add 50% of base per level")
	_check(is_equal_approx(player.stats.get_value(&"value_ore"), 1.4) and is_equal_approx(player.stats.get_value(&"value_all"), 1.2), "ore +20% and everything +10% per level")
	_check(is_equal_approx(collapse.speed_multiplier, 1.0), "no skill changes the collapse")
	await _frames(10)

	# --- Money from mining ---
	var probe := terrain.cell_at(player.global_position) + Vector2i(0, 6)
	terrain.set_block(probe, Terrain.Block.RUBY)
	var money_before := Run.money
	terrain.remove_block(probe, &"skill")
	var ruby_pay := Run.money - money_before
	var ruby_expected := roundi((100 + 100) * 1.4 * 1.2)
	_check(ruby_pay == ruby_expected, "ruby pays (100 + 2x50) x 1.4 x 1.2 = $%d (got $%d)" % [ruby_expected, ruby_pay])
	money_before = Run.money
	terrain.set_block(probe, Terrain.Block.GOLD)
	terrain.remove_block(probe, &"skill")
	_check(Run.money > money_before, "mining gold pays money")
	money_before = Run.money
	for b in [Terrain.Block.DIRT, Terrain.Block.STONE, Terrain.Block.GRANITE, Terrain.Block.CLAY]:
		terrain.set_block(probe, b)
		terrain.remove_block(probe, &"skill")
	_check(Run.money == money_before, "dirt, clay, stone and granite pay nothing")
	terrain.set_block(probe, Terrain.Block.STONE)
	var rock_before := player.dig_speed(probe)
	player.stats.add_modifier(&"dig_rock", 5.0, 0.0, &"test")
	var rock_after := player.dig_speed(probe)
	terrain.set_block(probe, Terrain.Block.DIRT)
	var soil_speed := player.dig_speed(probe)
	player.stats.remove_source(&"test")
	_check(rock_after > rock_before and is_equal_approx(player.dig_speed(probe), soil_speed), "dig speed bonus applies per material")
	terrain.set_block(probe, -1)

	_check(not ClassDB.class_exists(&"GameEvent") and not ResourceLoader.exists("res://scripts/events/game_event.gd"), "no event system")

	# --- Damage ---
	var hull_before := player.hull
	player.take_damage(10.0)
	_check(is_equal_approx(player.hull, hull_before - 10.0) and not player.is_dead, "damage reduces hull")

	# --- Collapse ---
	Run.money = 321
	var bank_expected := Run.money
	collapse.front_y = player.top_y() + 1.0
	await _frames(3)
	_check(player.is_dead and Run.is_over, "collapse crushes the player")
	_check(Run.end_reason.contains("collapse"), "end reason mentions the collapse")
	await _frames(2)
	_check(game_over.visible and get_tree().paused, "game over screen shown and game paused")
	_check(Profile.money == bank_expected and Profile.runs == 1, "leftover money banked ($%d)" % bank_expected)

	# --- Workshop upgrades ---
	Profile.money = 10000
	_check(Profile.buy(&"armor") and Profile.upgrade_level(&"armor") == 1, "workshop upgrade can be bought")
	var fresh := StatBlock.new({&"max_hull": 100.0})
	Profile.apply_upgrades(fresh)
	_check(is_equal_approx(fresh.get_value(&"max_hull"), 110.0), "workshop upgrade applies to machine stats")

	print("SMOKE TEST %s" % ("PASSED" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().paused = false
	get_tree().quit(1 if _failures else 0)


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
