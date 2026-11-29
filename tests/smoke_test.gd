extends Node
## Gameplay smoke test. Run headless from the project folder:
##   godot --headless res://tests/smoke_test.tscn
## Exits with code 0 on success, 1 on failure.

const GAME := preload("res://scenes/game/game.tscn")

var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Profile.persist = false
	Profile.crystals = 0
	Profile.upgrades.clear()
	var game := GAME.instantiate()
	add_child(game)
	var player: Player = game.get_node("Player")
	var terrain: Terrain = game.get_node("Terrain")
	var collapse: Collapse = game.get_node("Collapse")
	var skills: SkillManager = game.get_node("SkillManager")
	var level_up: LevelUpScreen = game.get_node("LevelUpScreen")
	var game_over: GameOverScreen = game.get_node("GameOverScreen")
	var director: EventDirector = game.get_node("EventDirector")
	var dialog: EventDialog = game.get_node("EventDialog")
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

	# --- Terrain streaming ---
	terrain.ensure_generated(400)
	_check(terrain.biome_at(350).display_name != terrain.biome_at(10).display_name, "deeper rows use deeper biomes")

	# --- Level up & skills ---
	player.stats.set_base(&"xp_gain", 1.0)
	var level_before := Run.level
	Run.add_xp(Run.xp_needed())
	await _frames(2)
	_check(Run.level == level_before + 1, "XP triggers level up")
	_check(level_up.is_open() and get_tree().paused, "level-up screen pauses the game")
	await get_tree().create_timer(LevelUpScreen.INPUT_DELAY + 0.1, true).timeout
	level_up.pick(0)
	await _frames(2)
	_check(not get_tree().paused and skills.owned_skills().size() == 1, "picking a card grants a skill and resumes")

	# Every skill can be acquired and levelled without errors.
	for data in skills.pool:
		for i in data.max_level:
			if skills.level_of(data.id) < data.max_level:
				skills.acquire(data)
	_check(skills.owned_skills().size() == skills.pool.size(), "all skills acquired")
	_check(player.stats.get_value(&"thrust") > 0.0, "thrusters skill enables thrust")
	_check(is_equal_approx(collapse.speed_multiplier, 1.0), "no skill changes the collapse")
	await _frames(10)

	# --- Crystals ---
	var probe := terrain.cell_at(player.global_position) + Vector2i(0, 6)
	var crystals_before := Run.crystals
	terrain.set_block(probe, Terrain.Block.RUBY)
	terrain.remove_block(probe, &"skill")
	_check(Run.crystals > crystals_before, "digging a crystal gives crystals (%d -> %d)" % [crystals_before, Run.crystals])
	_check(player.dig_speed(Vector2i(probe.x, probe.y + 1)) > 0.0, "dig speed per material")
	terrain.set_block(probe, Terrain.Block.STONE)
	var rock_speed := player.dig_speed(probe)
	terrain.set_block(probe, Terrain.Block.DIRT)
	_check(rock_speed > player.dig_speed(probe), "stone splitter speeds up rock only")

	# --- Events ---
	terrain.ensure_generated(terrain.generated_to() + 300)
	var placed := {}
	for e in director.events():
		placed[e.data.id] = true
	_check(director.pool.size() == 7, "event pool loaded (%d)" % director.pool.size())
	_check(placed.size() >= 3, "events placed in terrain: %s" % ", ".join(placed.keys()))
	# Exercise every event type via a fresh room.
	var row := terrain.generated_to() - 8
	for data in director.pool:
		var event := director.spawn_event(data, Rect2i(Vector2i(5, row), data.room_size))
		Run.crystals = 500
		event.interact()
		await _frames(1)
		var opened := dialog.is_open() or level_up.is_open()
		_check(opened, "%s opens a dialog or offer" % data.id)
		if dialog.is_open():
			await get_tree().create_timer(EventDialog.INPUT_DELAY + 0.05, true).timeout
			dialog.choose(0)
			await _frames(1)
		if level_up.is_open():
			await get_tree().create_timer(LevelUpScreen.INPUT_DELAY + 0.05, true).timeout
			level_up.pick(0)
			await _frames(1)
		dialog.close()
		row -= 4
	Run.crystals = 0
	var vault_data: EventData = director.pool.filter(func(d: EventData) -> bool: return d.id == &"vault")[0]
	var vault := director.spawn_event(vault_data, Rect2i(Vector2i(20, row), vault_data.room_size))
	Run.add_key()
	vault.interact()
	await get_tree().create_timer(EventDialog.INPUT_DELAY + 0.05, true).timeout
	dialog.choose(0)
	await _frames(1)
	_check(Run.keys == 0 and Run.crystals > 0 and vault.used, "vault opens with a key and pays crystals")
	if level_up.is_open():
		await get_tree().create_timer(LevelUpScreen.INPUT_DELAY + 0.05, true).timeout
		level_up.pick(0)
	if dialog.is_open():
		await get_tree().create_timer(EventDialog.INPUT_DELAY + 0.05, true).timeout
		dialog.choose(0)
	await _frames(2)
	_check(not get_tree().paused, "game resumes after events")

	# --- Fall damage, last stand, death ---
	var hull_before := player.hull
	player.take_damage(player.hull - 1.0)  # Last Stand should save us
	_check(player.hull >= player.max_hull() * 0.5 - 0.01 and not player.is_dead, "last stand repairs the hull")
	_check(player.hull < hull_before or hull_before <= player.max_hull() * 0.5, "damage applied")

	# --- Collapse ---
	collapse.front_y = player.top_y() + 1.0
	await _frames(3)
	_check(player.is_dead and Run.is_over, "collapse crushes the player")
	_check(Run.end_reason.contains("collapse"), "end reason mentions the collapse")
	await _frames(2)
	_check(game_over.visible and get_tree().paused, "game over screen shown and game paused")
	_check(Profile.crystals == Run.crystals and Profile.runs == 1, "leftover crystals banked to profile")

	# --- Workshop upgrades ---
	Profile.crystals = 1000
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
