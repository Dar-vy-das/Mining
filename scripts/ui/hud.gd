extends CanvasLayer
## In-game HUD: depth, money, artifacts, hull, fuel and distance to the worm.
## Wasteland styled, over a dusty, scorched vignette.

const WORM_WARNING_CELLS := 4
const W := preload("res://scripts/ui/wasteland.gd")

var _player: Player
var _worm: Worm

@onready var _depth_label: Label = %DepthLabel
@onready var _hull_bar: StatBar = %HullBar
@onready var _fuel_bar: StatBar = %FuelBar
@onready var _worm_label: Label = %WormLabel
@onready var _money_label: Label = %MoneyLabel
@onready var _artifact_label: Label = %ArtifactLabel


func _ready() -> void:
	_add_vignette()
	W.title(_depth_label, 48, W.SAND)
	W.title(_money_label, 34, Color(0.6, 1, 0.45))
	W.title(_artifact_label, 34, W.BLAZE)
	W.title(_worm_label, 34, W.SAND)
	for bar: StatBar in [_hull_bar, _fuel_bar]:
		bar.background_color = Color(W.OIL, 0.8)
		bar.text_color = W.SAND.lightened(0.3)
	_hull_bar.fill_color = W.BLOOD.lightened(0.1)
	_fuel_bar.fill_color = W.FIRE


## Dusty orange haze darkening the screen edges, under the HUD.
func _add_vignette() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.4, 0.2, 0.05, 0.0))
	gradient.set_color(1, Color(0.22, 0.08, 0.02, 0.6))
	gradient.add_point(0.55, Color(0.4, 0.2, 0.05, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.05, 0.5)
	texture.width = 128
	texture.height = 256
	var vignette := TextureRect.new()
	vignette.texture = texture
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)
	move_child(vignette, 0)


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
		_worm_label.modulate = Color.WHITE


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
