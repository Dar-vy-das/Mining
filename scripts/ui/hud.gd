extends CanvasLayer
## In-game HUD: depth, money, artifacts, hull, fuel and distance to the worm.

const WORM_WARNING_CELLS := 4

var _player: Player
var _worm: Worm

@onready var _depth_label: Label = %DepthLabel
@onready var _hull_bar: StatBar = %HullBar
@onready var _fuel_bar: StatBar = %FuelBar
@onready var _worm_label: Label = %WormLabel
@onready var _money_label: Label = %MoneyLabel
@onready var _artifact_label: Label = %ArtifactLabel


func bind(player: Player, worm: Worm) -> void:
	_player = player
	_worm = worm
	player.hull_changed.connect(_on_hull_changed)
	player.fuel_changed.connect(_on_fuel_changed)
	Run.money_changed.connect(_on_money_changed)
	Run.artifacts_changed.connect(_on_artifacts_changed)
	_on_money_changed(Run.money)
	_on_artifacts_changed(Run.artifacts)
	_on_hull_changed(player.hull, player.max_hull())
	_on_fuel_changed(player.fuel, player.max_fuel())
	_fuel_bar.visible = player.uses_fuel
	_process(0.0)  # fill depth and worm distance before the first frame


func _process(_delta: float) -> void:
	if _player == null:
		return
	_depth_label.text = "%d m" % Run.depth
	var gap := _worm.gap_to(_worm_target())
	_worm_label.text = "WORM\n%d m" % gap
	if gap < WORM_WARNING_CELLS:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
		_worm_label.modulate = Color(1, 0.25 + 0.3 * pulse, 0.2)
	else:
		_worm_label.modulate = Color(1, 0.85, 0.7)


func _worm_target() -> Vector2i:
	return _player.terrain.cell_at(_player.global_position)


func _on_hull_changed(hull: float, max_hull: float) -> void:
	_hull_bar.max_value = max_hull
	_hull_bar.value = hull


func _on_fuel_changed(fuel: float, max_fuel: float) -> void:
	_fuel_bar.max_value = max_fuel
	_fuel_bar.value = fuel


func _on_money_changed(money: int) -> void:
	_money_label.text = "$%d" % money


func _on_artifacts_changed(artifacts: int) -> void:
	_artifact_label.text = "◆ %d" % artifacts
	_artifact_label.visible = artifacts > 0
