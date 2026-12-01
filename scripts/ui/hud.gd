extends CanvasLayer
## In-game HUD: depth, hull, fuel, XP/level, collapse distance and touch controls.

const COLLAPSE_WARNING_ROWS := 3.0

var _player: Player
var _collapse: Collapse

@onready var _depth_label: Label = %DepthLabel
@onready var _hull_bar: StatBar = %HullBar
@onready var _fuel_bar: StatBar = %FuelBar
@onready var _xp_bar: StatBar = %XPBar
@onready var _collapse_label: Label = %CollapseLabel
@onready var _money_label: Label = %MoneyLabel
@onready var _artifact_label: Label = %ArtifactLabel


func bind(player: Player, collapse: Collapse) -> void:
	_player = player
	_collapse = collapse
	player.hull_changed.connect(_on_hull_changed)
	player.fuel_changed.connect(_on_fuel_changed)
	Run.xp_changed.connect(_on_xp_changed)
	Run.money_changed.connect(_on_money_changed)
	Run.artifacts_changed.connect(_on_artifacts_changed)
	_on_money_changed(Run.money)
	_on_artifacts_changed(Run.artifacts)
	_on_hull_changed(player.hull, player.max_hull())
	_on_fuel_changed(player.fuel, player.max_fuel())
	_on_xp_changed(Run.xp, Run.xp_needed(), Run.level)


func _process(_delta: float) -> void:
	if _player == null:
		return
	_depth_label.text = "%d m" % Run.depth
	var rows := _collapse.rows_above(_player.top_y())
	_collapse_label.text = "COLLAPSE\n%d m" % maxi(0, floori(rows))
	if rows < COLLAPSE_WARNING_ROWS:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
		_collapse_label.modulate = Color(1, 0.25 + 0.3 * pulse, 0.2)
	else:
		_collapse_label.modulate = Color(1, 0.85, 0.7)


func _on_hull_changed(hull: float, max_hull: float) -> void:
	_hull_bar.max_value = max_hull
	_hull_bar.value = hull


func _on_fuel_changed(fuel: float, max_fuel: float) -> void:
	_fuel_bar.max_value = max_fuel
	_fuel_bar.value = fuel


func _on_xp_changed(xp: float, needed: float, level: int) -> void:
	_xp_bar.max_value = needed
	_xp_bar.value = xp
	_xp_bar.label = "LV %d" % level


func _on_money_changed(money: int) -> void:
	_money_label.text = "$%d" % money


func _on_artifacts_changed(artifacts: int) -> void:
	_artifact_label.text = "◆ %d" % artifacts
	_artifact_label.visible = artifacts > 0
