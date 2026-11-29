extends Node2D
## Gameplay scene: runs one dive. Wires terrain, collapse, player, skills,
## events and UI, awards XP/crystals, and ends the run on death.

## Rows generated ahead of the player.
const GENERATE_AHEAD := 40
const WORKSHOP_SCENE := "res://scenes/menu/workshop.tscn"
## Share of the unsold cargo value banked when the run ends.
const UNSOLD_CARGO_SHARE := 0.5

## 0 = random seed each run.
@export var run_seed := 0

@onready var _terrain: Terrain = $Terrain
@onready var _collapse: Collapse = $Collapse
@onready var _player: Player = $Player
@onready var _camera: Camera2D = $Player/Camera2D
@onready var _skills: SkillManager = $SkillManager
@onready var _events: EventDirector = $EventDirector
@onready var _hud = $HUD
@onready var _level_up: LevelUpScreen = $LevelUpScreen
@onready var _dialog: EventDialog = $EventDialog
@onready var _inventory: InventoryScreen = $InventoryScreen
@onready var _game_over: GameOverScreen = $GameOverScreen


func _ready() -> void:
	get_tree().paused = false
	Run.reset(run_seed)
	Profile.apply_upgrades(_player.stats)
	_player.hull = _player.max_hull()
	_player.fuel = _player.max_fuel()
	_terrain.setup(Run.seed)

	_player.terrain = _terrain
	_player.global_position = _terrain.spawn_position()
	_collapse.start(_terrain, _player)
	_skills.setup(_player, _terrain, _collapse, Run.seed)
	_level_up.skills = _skills
	_events.setup(_player, _terrain, _skills, _dialog, _level_up, _collapse, Run.seed)
	_events.interact_target_changed.connect(_hud.show_interact)
	_hud.bind(_player, _collapse)
	_inventory.bind(_player)

	_camera.limit_left = int(_terrain.global_position.x)
	_camera.limit_right = int(_terrain.global_position.x + _terrain.world_width())
	_camera.limit_top = int(_terrain.cell_center(Vector2i(0, -_terrain.wall_height)).y)
	_camera.reset_smoothing()

	Events.subscribe(&"block_dug", _on_block_dug)
	Run.leveled_up.connect(_on_leveled_up)
	Run.ended.connect(_on_run_ended)
	_player.died.connect(Run.end)
	_game_over.restart_requested.connect(_restart)
	_game_over.workshop_requested.connect(_to_workshop)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"inventory") and not Run.is_over:
		if _inventory.is_open():
			_inventory.close()
		elif not get_tree().paused:
			_inventory.open()


func _physics_process(_delta: float) -> void:
	if Run.is_over:
		return
	var row := _terrain.cell_at(_player.global_position).y
	_terrain.ensure_generated(row + GENERATE_AHEAD)
	var new_metres := Run.update_depth(_terrain.depth_at(_player.global_position))
	Run.add_xp(new_metres * _player.stats.get_value(&"xp_gain"))
	if _player.top_y() < _collapse.front_y:
		_player.die("Crushed by the collapse")


func _on_block_dug(payload: Dictionary) -> void:
	var data: Dictionary = Terrain.BLOCK_DATA[payload.block]
	var stats := _player.stats
	var material: StringName = data.material
	var at := _terrain.cell_center(payload.cell)
	Run.add_xp(data.xp * stats.get_value(&"xp_gain") * stats.get_value(StringName("xp_" + material)))
	var fuel: float = data.get("fuel", 0.0) + stats.get_value(StringName("fuel_per_" + material))
	if fuel > 0.0:
		_player.add_fuel(fuel)
	if payload.block == Terrain.Block.FUEL:
		Fx.burst(self, at, 50.0, Color(1, 0.75, 0.2))
	elif data.has("ore") and payload.source == &"drill":
		Fx.burst(self, at, 30.0, data.ore)
	if data.has("item"):
		if _player.cargo.add(data.item) > 0:
			if data.has("gem"):
				Fx.burst(self, at, 40.0, data.gem)
		elif payload.source == &"drill":
			Fx.float_text(self, at, "CARGO FULL", Color(1, 0.4, 0.3))
	if data.has("key"):
		Run.add_key()
		Fx.burst(self, at, 60.0, Color(1, 0.85, 0.3))


func _on_leveled_up(_level: int) -> void:
	_level_up.enqueue()


func _on_run_ended(reason: String) -> void:
	_level_up.close()
	_dialog.close()
	_inventory.close()
	get_tree().paused = true
	var salvage := roundi(Items.cargo_value(_player.cargo, _player.stats) * UNSOLD_CARGO_SHARE)
	var banked := Run.money + salvage
	Profile.bank_run(banked, Run.max_depth)
	_game_over.show_result(reason, _skills.owned_skills().size(), banked)


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_workshop() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(WORKSHOP_SCENE)
