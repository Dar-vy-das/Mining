class_name LuckyWheelScreen
extends CanvasLayer
## The lucky wheel's free spin: pauses the game and shows a prize wheel of
## SEGMENTS wedges, each some ores or crystals (prizes()). SPIN turns it
## and it slows down onto a random wedge (all wedges equally likely); COLLECT
## closes and `finished` hands the prize to the game, which pops it out of
## the wheel as pickups.

signal finished(item: StringName, count: int)

const INPUT_DELAY := 0.4
const SPIN_TIME := 3.2
const W := preload("res://scripts/ui/wasteland.gd")
## Each wedge's share of the depth's prize budget (the last is the jackpot:
## the best item found by then). Wedges are shuffled around the wheel.
const SEGMENTS: Array[float] = [0.5, 0.5, 0.75, 0.75, 1.0, 1.0, 1.5, 3.0]
const BUDGET_BASE := 60.0
const BUDGET_PER_METRE := 1.5
## Items found down to this many metres below the wheel can be prizes.
const LOOKAHEAD := 20
const MAX_COUNT := 8
const LINES: Array[String] = [
	"\"Step up, step up! Everybody wins something!\"",
	"\"One spin, free, on the house of rust!\"",
	"\"Round and round the old tyre goes!\"",
]

var _prizes: Array[Dictionary] = []
var _rigged := false
var _rng := RandomNumberGenerator.new()
var _result := -1
var _angle := 0.0
var _from := 0.0
var _to := 0.0
var _spin_t := -1.0
var _time := 0.0
var _wheel: Control
var _line: Label
var _prize_label: Label
var _spin_button: Button
var _collect_button: Button


## The wheel's wedges at `depth`: [{item, count}] in wheel order.
static func prizes(rng: RandomNumberGenerator, depth: int) -> Array[Dictionary]:
	var items: Array[StringName] = []
	for item: StringName in Items.CRYSTALS + Items.ORES:
		if Items.min_depth(item) <= depth + LOOKAHEAD:
			items.append(item)
	items.sort_custom(func(a: StringName, b: StringName) -> bool: return Items.DATA[a].value < Items.DATA[b].value)
	var budget := BUDGET_BASE + depth * BUDGET_PER_METRE
	var result: Array[Dictionary] = []
	for share in SEGMENTS:
		var cash := budget * share
		var item: StringName
		if share == SEGMENTS.max():
			item = items.back()
		else:
			var affordable := items.filter(func(id: StringName) -> bool: return Items.DATA[id].value <= cash)
			item = affordable[rng.randi_range(0, affordable.size() - 1)] if not affordable.is_empty() else items[0]
		var count := clampi(floori(cash / Items.DATA[item].value), 1, MAX_COUNT)
		result.append({"item": item, "count": count, "jackpot": share == SEGMENTS.max()})
	for i in range(result.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := result[i]
		result[i] = result[j]
		result[j] = swap
	return result


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## `rigged` (Rigged Wheel relic): the spin lands on the jackpot wedge.
func open(wheel_prizes: Array[Dictionary], spin_seed: int, rigged := false) -> void:
	_prizes = wheel_prizes
	_rigged = rigged
	_rng.seed = spin_seed
	_result = -1
	_spin_t = -1.0
	_angle = 0.0
	_line.text = LINES[spin_seed % LINES.size()] if spin_seed >= 0 else LINES[0]
	_prize_label.text = "ONE FREE SPIN"
	_spin_button.visible = true
	_collect_button.visible = false
	visible = true
	get_tree().paused = true
	_spin_button.disabled = true
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	_spin_button.disabled = false


func is_open() -> bool:
	return visible


func wheel_prizes() -> Array[Dictionary]:
	return _prizes


## The wedge the spin landed on (-1 before spinning).
func result() -> int:
	return _result


## Spins onto a random wedge; `instant` skips the animation (tests).
func spin(instant := false) -> void:
	if not visible or _result != -1:
		return
	_result = _rng.randi_range(0, _prizes.size() - 1)
	if _rigged:
		for i in _prizes.size():
			if _prizes[i].get("jackpot", false):
				_result = i
	var wedge := TAU / _prizes.size()
	# The pointer is at the top: turn so the result's centre ends up there.
	var target := -PI / 2.0 - (_result + 0.5) * wedge + _rng.randf_range(-0.35, 0.35) * wedge
	_from = fposmod(_angle, TAU)
	_to = _from - TAU * 5.0 - fposmod(_from - target, TAU)  # 5+ turns, ending on target
	_spin_button.visible = false
	_spin_t = 0.0
	if instant:
		_spin_t = SPIN_TIME
		_land()


## Takes the prize and closes.
func collect() -> void:
	if not visible or _result == -1:
		return
	var prize := _prizes[_result]
	close()
	finished.emit(prize.item, prize.count)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _spin_t >= 0.0 and _spin_t < SPIN_TIME:
		_spin_t = minf(_spin_t + delta, SPIN_TIME)
		var k := 1.0 - pow(1.0 - _spin_t / SPIN_TIME, 3.0)
		_angle = lerpf(_from, _to, k)
		if _spin_t >= SPIN_TIME:
			_land()
	_wheel.queue_redraw()


func _land() -> void:
	_angle = _to
	var prize := _prizes[_result]
	_prize_label.text = "YOU WIN  %d × %s" % [prize.count, Items.display_name(prize.item).to_upper()]
	_collect_button.visible = true


func _draw_wheel() -> void:
	var size := _wheel.size
	var hub := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 24.0
	_wheel.draw_circle(hub, r + 14, Color(0.12, 0.1, 0.09))
	var n := _prizes.size()
	if n == 0:
		return
	var wedge := TAU / n
	for i in n:
		var prize: Dictionary = _prizes[i]
		var a0 := _angle + i * wedge
		var color := Items.color(prize.item)
		var fill := color.darkened(0.35) if i % 2 == 0 else color.darkened(0.55)
		if _result == i and _spin_t >= SPIN_TIME:
			fill = fill.lerp(Color.WHITE, 0.25 + 0.15 * sin(_time * 8.0))
		var pts := PackedVector2Array([hub])
		for k in 11:
			pts.append(hub + Vector2.from_angle(a0 + wedge * k / 10.0) * r)
		_wheel.draw_colored_polygon(pts, fill)
		_wheel.draw_line(hub, hub + Vector2.from_angle(a0) * r, Color(0.12, 0.1, 0.09), 3.0)
		# A nugget / gem and the count, out near the rim.
		var mid := a0 + wedge / 2.0
		var at := hub + Vector2.from_angle(mid) * r * 0.72
		_wheel.draw_circle(at, 17, color.darkened(0.6))
		_wheel.draw_circle(at, 14, color)
		var label := "×%d" % prize.count
		_wheel.draw_string(W.title_font(), hub + Vector2.from_angle(mid) * r * 0.42 + Vector2(-16, 10), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
	for i in 24:
		var on := int(_time * 8.0 + i) % 2 == 0
		_wheel.draw_circle(hub + Vector2.from_angle(TAU * i / 24.0) * (r + 7), 4.0, Color(1, 0.9, 0.5) if on else Color(0.4, 0.3, 0.2))
	_wheel.draw_circle(hub, 24, W.CHROME.darkened(0.2))
	_wheel.draw_circle(hub, 10, W.RUST)
	# Pointer at the top.
	_wheel.draw_colored_polygon(PackedVector2Array([hub + Vector2(-18, -r - 26), hub + Vector2(18, -r - 26), hub + Vector2(0, -r + 12)]), W.HAZARD)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.02, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 1200)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 18)
	anchor.add_child(box)

	var title := Label.new()
	title.text = "LUCKY WHEEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(title, 64, W.HAZARD))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 28, W.SAND))

	_wheel = Control.new()
	_wheel.custom_minimum_size = Vector2(560, 560)
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wheel.draw.connect(_draw_wheel)
	box.add_child(_wheel)

	_prize_label = Label.new()
	_prize_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_prize_label, 36, W.BLAZE))

	_spin_button = Button.new()
	_spin_button.text = "SPIN!"
	_spin_button.custom_minimum_size = Vector2(320, 96)
	_spin_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_spin_button, W.FIRE.darkened(0.1), 40)
	_spin_button.pressed.connect(func() -> void: spin())
	box.add_child(_spin_button)

	_collect_button = Button.new()
	_collect_button.text = "COLLECT"
	_collect_button.custom_minimum_size = Vector2(320, 96)
	_collect_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_collect_button, Color(0.3, 0.6, 0.25), 40)
	_collect_button.pressed.connect(collect)
	box.add_child(_collect_button)
