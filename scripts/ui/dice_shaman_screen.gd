class_name DiceShamanScreen
extends CanvasLayer
## The dice shaman's roll (DiceShamans, NPC kind &"shaman"): pauses the game,
## two bone dice tumble and land, and their total (2-12) is an omen from
## EFFECTS: 7 does nothing, every number below it hurts (2 worst), every
## number above it helps (12 best). Game applies it (Game._apply_omen); the
## "until the next shop" ones are stat modifiers from SOURCE, dropped when a
## shop opens. One roll per shaman; walking away before rolling leaves him.
## The dice are rolled from the camp's seed (roll()).

## Closed: the dice total, or 0 when walked away without rolling.
signal finished(total: int)

const INPUT_DELAY := 0.3
const ROLL_TIME := 1.4
const W := preload("res://scripts/ui/wasteland.gd")
## Stat modifier source of the omens that last until the next shop.
const SOURCE := &"dice_omen"
## Omen tuning (Game._apply_omen).
const CURSE_HULL := 0.3
const LEAK_FUEL := 0.25
const LEAK_HULL := 0.2
const PICKPOCKET_ITEMS := 2
const DRILL_POWER := 3.0
const TAX := 0.1
const DOUBLE_CHANCE := 0.3
const BLESS_HULL := 50.0
const FEVER_CHANCE := 0.2
const BAD := Color(1.0, 0.3, 0.2)
const GOOD := Color(0.5, 1.0, 0.45)
## Total -> [name, what it does]. The text matches the tuning above.
const EFFECTS := {
	2: ["CURSED!", "The spirits bite: lose 30% of your hull (never the last point)."],
	3: ["LEAKY TANK", "Lose 25% of your fuel (no tank: 20% of your hull)."],
	4: ["PICKPOCKETED", "2 random things vanish from your cargo."],
	5: ["BLUNT DRILL", "-3 drill power until the next shop."],
	6: ["TAXED", "The shaman takes 10% of your cash."],
	7: ["NOTHING", "The spirits shrug. Nothing happens."],
	8: ["SHARP DRILL", "+3 drill power until the next shop."],
	9: ["LUCKY HANDS", "Every ore and crystal has +30% chance to drop twice until the next shop."],
	10: ["BLESSED", "Tank filled up and +50 hull."],
	11: ["GOLD FEVER", "Every ore you dig has a 20% chance to turn to gold until the next shop."],
	12: ["JACKPOT!!", "The spirits hand you a relic."],
}
const LINES: Array[String] = [
	"\"THE BONES KNOW YOUR FATE! ...THE BONES ARE NOT NICE.\"",
	"\"ROLL! ROLL! THE SPIRITS ARE HUNGRY AND BORED!\"",
	"\"HIGH IS GOOD! LOW IS BAD! SEVEN IS... SEVEN!\"",
	"\"ONE THROW, STRANGER. NO REFUNDS IN THE AFTERLIFE.\"",
]

var _dice: Array[int] = [1, 1]
var _shown: Array[int] = [1, 1]
var _rolling := 0.0
var _rolled := false
var _seed := 0
var _time := 0.0
var _title: Label
var _line: Label
var _board: Control
var _result: Label
var _effect: Label
var _roll: Button
var _leave: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## The two dice a seed throws (1-6 each).
static func roll(roll_seed: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll_seed
	return [rng.randi_range(1, 6), rng.randi_range(1, 6)]


## Whether a total helps (1), hurts (-1) or does nothing (0).
static func mood(total: int) -> int:
	return signi(total - 7)


## Pip spots of a die face, each coordinate in -1..1.
static func pips(face: int) -> Array[Vector2]:
	match face:
		1: return [Vector2.ZERO]
		2: return [Vector2(-1, -1), Vector2(1, 1)]
		3: return [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)]
		4: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		5: return [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]
	return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]


func open(roll_seed: int) -> void:
	_seed = roll_seed
	_dice = roll(roll_seed)
	_shown = [randi_range(1, 6), randi_range(1, 6)]
	_rolled = false
	_rolling = 0.0
	_line.text = LINES[posmod(roll_seed, LINES.size())]
	_result.text = "?"
	_result.add_theme_color_override(&"font_color", W.SAND)
	_effect.text = "2 = worst  ·  7 = nothing  ·  12 = best"
	_roll.text = "ROLL THE BONES"
	_leave.visible = true
	visible = true
	get_tree().paused = true
	_roll.disabled = true
	_leave.disabled = true
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	if visible:
		_roll.disabled = false
		_leave.disabled = false


func is_open() -> bool:
	return visible


func is_rolled() -> bool:
	return _rolled


## The dice total once rolled (0 before).
func total() -> int:
	return _dice[0] + _dice[1] if _rolled else 0


## The ROLL button: throws the dice (they tumble ROLL_TIME, then land), and
## once landed, closes with the omen.
func press() -> void:
	if not visible or _rolling > 0.0:
		return
	if _rolled:
		_close(total())
	else:
		_rolling = ROLL_TIME
		_roll.disabled = true
		_leave.visible = false


## Lands the dice now (the tumble skipped) and shows the omen.
func land() -> void:
	_rolling = 0.0
	_rolled = true
	_shown = _dice.duplicate()
	var sum := total()
	var effect: Array = EFFECTS[sum]
	var color: Color = [BAD, W.SAND, GOOD][mood(sum) + 1]
	_result.text = "%d  ·  %s" % [sum, effect[0]]
	_result.add_theme_color_override(&"font_color", color)
	_effect.text = effect[1]
	_roll.text = "SO BE IT" if mood(sum) >= 0 else "...FINE"
	_roll.disabled = false
	_board.queue_redraw()


func leave() -> void:
	if visible and not _rolled and _rolling <= 0.0:
		_close(0)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _close(sum: int) -> void:
	close()
	finished.emit(sum)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _rolling > 0.0:
		_rolling -= delta
		if int(_time * 18.0) != int((_time - delta) * 18.0):
			_shown = [randi_range(1, 6), randi_range(1, 6)]
		if _rolling <= 0.0:
			land()
	_title.add_theme_color_override(&"font_color", [GOOD, Color(0.8, 1, 0.5), W.BLAZE][int(_time * 4.0) % 3])
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 3.0) * 0.04
	_board.queue_redraw()


func _draw_board() -> void:
	var mid := _board.size / 2.0
	var tumbling := _rolling > 0.0
	for i in 2:
		var at := mid + Vector2(-90 + i * 180, 0)
		var angle := 0.0
		if tumbling:
			var k := 1.0 - _rolling / ROLL_TIME
			angle = _time * (11.0 + i * 3.0)
			at += Vector2(sin(_time * 13.0 + i) * 30.0 * (1.0 - k), -absf(sin(k * PI * 3.0)) * 90.0 * (1.0 - k))
		_board.draw_circle(at, 90, Color(GOOD, 0.08 + 0.04 * sin(_time * 3.0 + i)))
		_board.draw_set_transform(at, angle, Vector2.ONE)
		var face := Rect2(-55, -55, 110, 110)
		_board.draw_rect(face, DiceShamans.BONE)
		_board.draw_rect(face, DiceShamans.BONE.darkened(0.45), false, 5.0)
		for pip: Vector2 in pips(_shown[i]):
			_board.draw_circle(pip * 30.0, 11.0, DiceShamans.PIP)
		_board.draw_set_transform(Vector2.ZERO)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.03, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 1000)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 20)
	anchor.add_child(box)

	_title = Label.new()
	_title.text = "DICE SHAMAN"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 64, GOOD))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 26, W.SAND))
	_board = Control.new()
	_board.custom_minimum_size = Vector2(0, 280)
	_board.draw.connect(_draw_board)
	box.add_child(_board)
	_result = Label.new()
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_result, 52, W.SAND))
	_effect = Label.new()
	_effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect.custom_minimum_size = Vector2(0, 80)
	box.add_child(W.text(_effect, 28, W.SAND))

	_roll = Button.new()
	_roll.custom_minimum_size = Vector2(520, 100)
	_roll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_roll, Color(0.2, 0.45, 0.15), 34)
	_roll.pressed.connect(press)
	box.add_child(_roll)

	_leave = Button.new()
	_leave.text = "NOT TODAY"
	_leave.custom_minimum_size = Vector2(320, 86)
	_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_leave, W.RUST, 32)
	_leave.pressed.connect(leave)
	box.add_child(_leave)
