extends CanvasLayer
## In-game HUD: depth, hull, fuel, XP/level, collapse distance and touch controls.

const COLLAPSE_WARNING_ROWS := 3.0

var _player: Player
var _collapse: Collapse
var _ability_label := "USE"

@onready var _depth_label: Label = %DepthLabel
@onready var _hull_bar: StatBar = %HullBar
@onready var _fuel_bar: StatBar = %FuelBar
@onready var _xp_bar: StatBar = %XPBar
@onready var _collapse_label: Label = %CollapseLabel
@onready var _thrust_anchor: Control = %ThrustAnchor
@onready var _money_label: Label = %MoneyLabel
@onready var _cargo_bar: StatBar = %CargoBar
@onready var _ability_anchor: Control = %AbilityAnchor
@onready var _ability_button: TouchActionButton = %AbilityButton
@onready var _key_label: Label = %KeyLabel
@onready var _interact_anchor: Control = %InteractAnchor
@onready var _interact_button: TouchActionButton = %InteractButton


func bind(player: Player, collapse: Collapse) -> void:
	_player = player
	_collapse = collapse
	player.hull_changed.connect(_on_hull_changed)
	player.fuel_changed.connect(_on_fuel_changed)
	Run.xp_changed.connect(_on_xp_changed)
	Events.subscribe(&"ability_unlocked", _on_ability_unlocked)
	Events.subscribe(&"ability_cooldown", _on_ability_cooldown)
	Run.money_changed.connect(_on_money_changed)
	Run.keys_changed.connect(_on_keys_changed)
	player.cargo.changed.connect(_on_cargo_changed)
	_on_money_changed(Run.money)
	_on_cargo_changed()
	_ability_anchor.visible = false
	_on_keys_changed(Run.keys)
	show_interact(null)
	_on_hull_changed(player.hull, player.max_hull())
	_on_fuel_changed(player.fuel, player.max_fuel())
	_on_xp_changed(Run.xp, Run.xp_needed(), Run.level)
	_thrust_anchor.visible = false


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


## Shows the interact button for an event (null hides it).
func show_interact(event: GameEvent) -> void:
	_interact_anchor.visible = event != null
	if event:
		_interact_button.text = event.prompt()


func _on_money_changed(money: int) -> void:
	_money_label.text = "$%d" % money


func _on_cargo_changed() -> void:
	_cargo_bar.max_value = _player.cargo.capacity
	_cargo_bar.value = _player.cargo.used()
	_cargo_bar.fill_color = Color(0.9, 0.3, 0.2) if _player.cargo.is_full() else Color(0.45, 0.75, 0.45)


func _on_ability_cooldown(payload: Dictionary) -> void:
	if payload.action == &"ability":
		_ability_button.text = _ability_label if payload.remaining <= 0.0 else "%d" % ceili(payload.remaining)


func _on_keys_changed(keys: int) -> void:
	_key_label.visible = keys > 0
	_key_label.text = "KEY x%d" % keys


func _on_ability_unlocked(payload: Dictionary) -> void:
	match payload.action:
		&"thrust":
			_thrust_anchor.visible = true
		&"ability":
			_ability_label = payload.get("label", "USE")
			_ability_button.text = _ability_label
			_ability_anchor.visible = true
