extends Node2D
## Gameplay scene: runs one dive. Wires terrain, collapse, player, skills and
## UI, awards money, offers a skill for every artifact and ends the run on death.

## Rows generated ahead of the player.
const GENERATE_AHEAD := 40
const MENU_SCENE := "res://scenes/menu/start_screen.tscn"

## 0 = random seed each run.
@export var run_seed := 0

@onready var _terrain: Terrain = $Terrain
@onready var _collapse: Collapse = $Collapse
@onready var _player: Player = $Player
@onready var _camera: Camera2D = $Player/Camera2D
@onready var _skills: SkillManager = $SkillManager
@onready var _hud = $HUD
@onready var _skill_pick: SkillPickScreen = $SkillPickScreen
@onready var _game_over: GameOverScreen = $GameOverScreen


func _ready() -> void:
	get_tree().paused = false
	Run.reset(run_seed)
	_player.apply_machine(Profile.selected_machine())
	_skills.machine_id = _player.machine.id
	_terrain.setup(Run.seed)

	_player.terrain = _terrain
	_player.global_position = _terrain.spawn_position()
	_collapse.start(_terrain, _player)
	_skills.setup(_player, _terrain, _collapse, Run.seed)
	_skill_pick.skills = _skills
	_hud.bind(_player, _collapse)

	_camera.limit_left = int(_terrain.global_position.x)
	_camera.limit_right = int(_terrain.global_position.x + _terrain.world_width())
	_camera.limit_top = int(_terrain.cell_center(Vector2i(0, -_terrain.wall_height)).y)
	_camera.reset_smoothing()

	Events.subscribe(&"block_dug", _on_block_dug)
	Run.ended.connect(_on_run_ended)
	_player.died.connect(Run.end)
	_game_over.restart_requested.connect(_restart)
	_game_over.menu_requested.connect(_to_menu)


func _physics_process(_delta: float) -> void:
	if Run.is_over:
		return
	var row := _terrain.cell_at(_player.global_position).y
	_terrain.ensure_generated(row + GENERATE_AHEAD)
	Run.update_depth(_terrain.depth_at(_player.global_position))
	if _player.top_y() < _collapse.front_y:
		_player.die("Crushed by the collapse")


func _on_block_dug(payload: Dictionary) -> void:
	var data: Dictionary = Terrain.BLOCK_DATA[payload.block]
	var stats := _player.stats
	var at := _terrain.cell_center(payload.cell)
	var fuel: float = stats.get_value(StringName("fuel_per_" + data.material))
	if payload.block == Terrain.Block.FUEL:
		fuel += _terrain.fuel_amount(payload.cell.y)
	if fuel > 0.0:
		_player.add_fuel(fuel)
	if payload.block == Terrain.Block.FUEL and _player.uses_fuel:
		Fx.burst(self, at, 50.0, Color(1, 0.75, 0.2))
		Fx.float_text(self, at, "+%d fuel" % int(fuel), Color(1, 0.75, 0.2))
	elif data.has("ore"):
		Fx.burst(self, at, 30.0, data.ore)
	if data.has("artifact"):
		Run.add_artifact()
		Fx.burst(self, at, 60.0, Color(1, 0.8, 0.3), 0.5)
		Fx.float_text(self, at, "+1 Artifact", Color(1, 0.8, 0.3), 34)
		_skill_pick.enqueue()
	if data.has("item"):
		var value := Items.value_of(data.item, stats)
		Run.add_money(value)
		Fx.float_text(self, at, "+$%d" % value, Color(0.5, 1, 0.55))
		if data.has("gem"):
			Fx.burst(self, at, 40.0, data.gem)


func _on_run_ended(reason: String) -> void:
	_skill_pick.close()
	get_tree().paused = true
	Profile.record_run(Run.max_depth)
	_game_over.show_result(reason, _skills.owned_skills().size())


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
