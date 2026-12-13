class_name StationScreen
extends CanvasLayer
## The gas station's pump: pauses the game and offers a fill-up to a full
## tank, priced per unit of fuel by depth (FuelPump). Stations stay: every
## time you land at the pump it opens again. Loud on purpose: a flashing, wobbling title between
## hazard stripes and an attendant yelling at you.
## RepairScreen is the same screen for the mechanic (hull for cash).

## The deal was bought: `amount` (fuel / hull) for `cost` money (0, 0: left without).
signal finished(amount: float, cost: int)

const INPUT_DELAY := 0.3
const W := preload("res://scripts/ui/wasteland.gd")
const LINES: Array[String] = [
	"\"FILL 'ER UP! CASH ONLY! NO CREDIT! NO QUESTIONS!\"",
	"\"LAST PUMP FOR MILES!! PRICES ARE WHAT THEY ARE!!\"",
	"\"BEST JUICE IN THE DEEP! MOSTLY NOT WATER! MOSTLY!\"",
	"\"HIGH OCTANE! HIGHER PRICES! HIGHEST VIBES!\"",
	"\"I SNIFF IT SO YOU DON'T HAVE TO! FILL UP!\"",
]

var _player: Player
var _depth := 0
var _time := 0.0
var _title: Label
var _line: Label
var _tank: Label
var _price: Label
var _fill: Button
var _leave: Button
var _strips: Array[Control] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func open(player: Player, depth: int, line_seed: int) -> void:
	_player = player
	_depth = depth
	var lines := _lines()
	_line.text = lines[posmod(line_seed, lines.size())]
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


## Buys the deal and closes.
func fill() -> void:
	if not visible:
		return
	var cost := Run.money
	var amount := _buy()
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


# --- What the screen sells (RepairScreen overrides these) ---

func _buy() -> float:
	return FuelPump.fill(_player, _depth)


func _lines() -> Array[String]:
	return LINES


func _title_text() -> String:
	return "GAS! GAS! GAS!"


func _title_colors() -> Array[Color]:
	return [W.FIRE, W.BLAZE, W.NEON, Color(1, 0.95, 0.3)]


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
		_fill.text = "FILL UP  +%d  ·  FREE!" % roundi(offer.amount) if offer.cost == 0 \
				else ("FILL UP  +%d  ·  $%d" if full else "ALL YOUR CASH  +%d  ·  $%d") % [roundi(offer.amount), offer.cost]
	_fill.disabled = offer.amount <= 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# The title flashes through its colours, wobbles and throbs.
	var colors := _title_colors()
	_title.add_theme_color_override(&"font_color", colors[int(_time * 6.0) % colors.size()])
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 7.0) * 0.05
	_title.scale = Vector2.ONE * (1.0 + 0.06 * absf(sin(_time * 5.0)))
	for strip in _strips:
		strip.queue_redraw()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 960)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 22)
	anchor.add_child(box)

	box.add_child(_stripes(24))
	_title = Label.new()
	_title.text = _title_text()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 64, _title_colors()[0]))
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
	W.button(_fill, _title_colors()[0].darkened(0.3), 34)
	_fill.pressed.connect(fill)
	box.add_child(_fill)

	_leave = Button.new()
	_leave.text = "DRIVE ON"
	_leave.custom_minimum_size = Vector2(320, 90)
	_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_leave, W.RUST, 34)
	_leave.pressed.connect(leave)
	box.add_child(_leave)
	box.add_child(_stripes(24))


## A strip of moving hazard stripes.
func _stripes(height: float) -> Control:
	var strip := Control.new()
	strip.custom_minimum_size = Vector2(0, height)
	strip.draw.connect(func() -> void: W.hazard_stripes(strip, Rect2(Vector2.ZERO, strip.size), 20.0, _time * 60.0))
	_strips.append(strip)
	return strip
