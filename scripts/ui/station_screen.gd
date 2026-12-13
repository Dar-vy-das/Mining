class_name StationScreen
extends CanvasLayer
## The gas station's pump: pauses the game and offers a fill-up to a full
## tank, priced per unit of fuel by depth (FuelPump). Stations stay: every
## time you land at the pump it opens again.

## The tank was filled with `amount` fuel for `cost` money (0, 0: left without).
signal finished(amount: float, cost: int)

const INPUT_DELAY := 0.3
const W := preload("res://scripts/ui/wasteland.gd")
const LINES: Array[String] = [
	"\"Fill 'er up? Cash only, no credit, no questions.\"",
	"\"Last pump for miles. Prices are what they are.\"",
	"\"Best juice in the deep. Mostly not water.\"",
]

var _player: Player
var _depth := 0
var _line: Label
var _tank: Label
var _price: Label
var _fill: Button
var _leave: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func open(player: Player, depth: int, line_seed: int) -> void:
	_player = player
	_depth = depth
	_line.text = LINES[posmod(line_seed, LINES.size())]
	_refresh()
	visible = true
	get_tree().paused = true
	_fill.disabled = true
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	if visible:
		_refresh()


func is_open() -> bool:
	return visible


## The fill-up on offer now: {amount, cost} (FuelPump.quote).
func deal() -> Dictionary:
	return FuelPump.quote(_player, _depth, Run.money)


## Buys the fill-up and closes.
func fill() -> void:
	if not visible:
		return
	var cost := Run.money
	var amount := FuelPump.fill(_player, _depth)
	cost -= Run.money
	_close(amount, cost)


func leave() -> void:
	if visible:
		_close(0.0, 0)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _close(amount: float, cost: int) -> void:
	visible = false
	get_tree().paused = false
	finished.emit(amount, cost)


func _refresh() -> void:
	var offer := deal()
	_tank.text = "TANK  %d / %d" % [roundi(_player.fuel), roundi(_player.max_fuel())]
	_price.text = "$%.2f A LITRE  ·  YOUR CASH $%d" % [FuelPump.price_per_fuel(_depth), Run.money]
	var full: bool = offer.amount >= _player.max_fuel() - _player.fuel - 0.01
	if _player.fuel >= _player.max_fuel() - 0.01:
		_fill.text = "TANK IS FULL"
	elif offer.amount <= 0.0:
		_fill.text = "NO CASH, NO GAS"
	else:
		_fill.text = ("FILL UP  +%d  ·  $%d" if full else "ALL YOUR CASH  +%d  ·  $%d") % [roundi(offer.amount), offer.cost]
	_fill.disabled = offer.amount <= 0.0


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 900)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 22)
	anchor.add_child(box)

	var title := Label.new()
	title.text = "GAS STATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(title, 64, W.FIRE))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 28, W.SAND))
	_tank = Label.new()
	_tank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_tank, 40, W.BLAZE))
	_price = Label.new()
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_price, 28, Color(0.6, 1, 0.45)))

	_fill = Button.new()
	_fill.custom_minimum_size = Vector2(520, 110)
	_fill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_fill, W.FIRE.darkened(0.3), 34)
	_fill.pressed.connect(fill)
	box.add_child(_fill)

	_leave = Button.new()
	_leave.text = "DRIVE ON"
	_leave.custom_minimum_size = Vector2(320, 90)
	_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_leave, W.RUST, 34)
	_leave.pressed.connect(leave)
	box.add_child(_leave)
