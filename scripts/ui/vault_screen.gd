class_name VaultScreen
extends CanvasLayer
## Vault Crack, the safecracker's game, once per safecracker: guess the
## vault's code, like Mastermind (or Wordle with digits). The code is
## CODE_LEN different digits from 1 to DIGITS (from the camp's seed). Tap
## digits on the keypad and TRY IT: every digit of the guess lights up
## green (right digit, right spot), amber (in the code, another spot) or
## dark (not in the code), and the keypad keeps what you've learned.
## Crack it within TRIES guesses to win the loot behind the door: one of the
## three dearest items found by that depth (prize_item), PAYS[guess] of it
## (the fewer guesses, the more), times `mult` (the Safecracker's
## Stethoscope relic: 2). Run out of tries and the alarm goes: nothing.
## Walking away before the first guess leaves him there.
## `finished` hands (item, count, tried) to the game (count 0: nothing won;
## tried false: walked away before guessing).

signal finished(item: StringName, count: int, tried: bool)

const INPUT_DELAY := 0.4
const W := preload("res://scripts/ui/wasteland.gd")
const CODE_LEN := 4
const DIGITS := 6
const TRIES := 6
## Prize count by the guess that cracks it (1st, 2nd, ...).
const PAYS: Array[int] = [12, 9, 7, 5, 4, 3]
## Feedback for one digit of a guess.
enum Mark { NONE, ELSEWHERE, RIGHT }
const RIGHT_COLOR := Color(0.25, 0.68, 0.3)
const ELSEWHERE_COLOR := Color(0.9, 0.62, 0.1)
const NONE_COLOR := Color(0.16, 0.14, 0.13)
const STEEL := Color(0.36, 0.37, 0.39)
const SLOT := 62.0
const GAP := 8.0
const FLIP := 0.14
const LINES: Array[String] = [
	"\"Four numbers, kid. I can hear 'em click.\"",
	"\"Green's right. Amber's close. Dark's dead.\"",
	"\"Six tries before the bell. No pressure.\"",
	"\"Every vault sings. You just gotta listen.\"",
]

var code: Array[int] = []
## Guesses tried so far, and their marks (Mark per digit).
var guesses: Array = []
var marks: Array = []
## The guess being typed.
var entry: Array[int] = []
var item := &""
var cracked := false
var failed := false
var _mult := 1
var _time := 0.0
var _ready_at := 0.0
var _tried_at := -10.0
var _ended_at := -10.0
var _board: Control
var _pad: Control
var _prize_icon: ItemIcon
var _prize_label: Label
var _status: Label
var _line: Label
var _title: Label
var _play_row: HBoxContainer
var _leave: Button
var _back: Button
var _try: Button
var _collect: Button
var _done: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## A vault's code: CODE_LEN different digits, 1 to DIGITS.
static func make_code(rng: RandomNumberGenerator) -> Array[int]:
	var pool: Array[int] = []
	for d in range(1, DIGITS + 1):
		pool.append(d)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	return pool.slice(0, CODE_LEN)


## The loot behind the door: one of the three dearest items found by `depth`.
static func prize_item(rng: RandomNumberGenerator, depth: int) -> StringName:
	var pool: Array[StringName] = []
	for id: StringName in Items.DATA:
		if Items.min_depth(id) <= depth:
			pool.append(id)
	pool.sort_custom(func(a: StringName, b: StringName) -> bool: return Items.DATA[a].value > Items.DATA[b].value)
	return pool[rng.randi_range(0, mini(3, pool.size()) - 1)]


## Marks for `guess` against `the_code`: RIGHT, ELSEWHERE or NONE per digit.
static func score(the_code: Array[int], guess: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for i in guess.size():
		if the_code[i] == guess[i]:
			result.append(Mark.RIGHT)
		elif the_code.has(guess[i]):
			result.append(Mark.ELSEWHERE)
		else:
			result.append(Mark.NONE)
	return result


func open(depth: int, vault_seed: int, mult := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = vault_seed
	code = make_code(rng)
	item = prize_item(rng, depth)
	guesses.clear()
	marks.clear()
	entry.clear()
	cracked = false
	failed = false
	_mult = mult
	_line.text = LINES[posmod(vault_seed, LINES.size())]
	_prize_icon.item = item
	_status.text = "CRACK THE %d-DIGIT CODE" % CODE_LEN
	_status.remove_theme_color_override(&"font_color")
	_play_row.visible = true
	_leave.visible = true
	_collect.visible = false
	_done.visible = false
	visible = true
	get_tree().paused = true
	_ready_at = _time + INPUT_DELAY
	_refresh()


func is_open() -> bool:
	return visible


func _playing() -> bool:
	return visible and not cracked and not failed and _time >= _ready_at


## The prize if the code is cracked on guess `n` (1-based), times the multiplier.
func pays_on(n: int) -> int:
	return PAYS[clampi(n, 1, TRIES) - 1] * _mult


## What cracking it now pays (or did pay).
func prize_count() -> int:
	if failed:
		return 0
	return pays_on(guesses.size() if cracked else guesses.size() + 1)


## Types digit `d` into the guess (no repeats, at most CODE_LEN).
func press(d: int) -> void:
	if not _playing() or d < 1 or d > DIGITS or entry.size() >= CODE_LEN or entry.has(d):
		return
	entry.append(d)
	_refresh()


func back() -> void:
	if _playing() and not entry.is_empty():
		entry.pop_back()
		_refresh()


## Tries the typed guess (needs all CODE_LEN digits).
func submit() -> void:
	if not _playing() or entry.size() < CODE_LEN:
		return
	var guess: Array[int] = entry.duplicate()
	guesses.append(guess)
	marks.append(score(code, guess))
	entry.clear()
	_tried_at = _time
	_leave.visible = false
	if guess == code:
		cracked = true
		_ended_at = _time
		_status.text = "CRACKED!  %d × %s" % [prize_count(), Items.display_name(item).to_upper()]
		_status.add_theme_color_override(&"font_color", Color(0.55, 1.0, 0.5))
	elif guesses.size() >= TRIES:
		failed = true
		_ended_at = _time
		_status.text = "ALARM!  THE CODE WAS %s" % " ".join(PackedStringArray(code.map(func(d: int) -> String: return str(d))))
		_status.add_theme_color_override(&"font_color", W.BLOOD.lightened(0.25))
	else:
		_status.text = "%d TR%s LEFT" % [TRIES - guesses.size(), "Y" if TRIES - guesses.size() == 1 else "IES"]
	_refresh()


## Best mark seen for digit `d` so far (-1: not tried).
func known(d: int) -> int:
	var best := -1
	for g in guesses.size():
		var guess: Array[int] = guesses[g]
		var mark: Array[int] = marks[g]
		for i in guess.size():
			if guess[i] == d:
				best = maxi(best, mark[i])
	return best


func collect() -> void:
	if visible and cracked:
		var won := item
		var count := prize_count()
		close()
		finished.emit(won, count, true)


## After the alarm: leave empty-handed (he's done with you).
func give_up() -> void:
	if visible and failed:
		close()
		finished.emit(&"", 0, true)


func leave() -> void:
	if visible and guesses.is_empty() and not cracked:
		close()
		finished.emit(&"", 0, false)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _refresh() -> void:
	var playing := not cracked and not failed
	_play_row.visible = playing
	_collect.visible = cracked
	_done.visible = failed
	_try.disabled = entry.size() < CODE_LEN
	_back.disabled = entry.is_empty()
	if playing:
		_prize_label.text = "×%d IF YOU CRACK IT ON TRY %d" % [prize_count(), guesses.size() + 1]
	elif cracked:
		_prize_label.text = "×%d — YOURS!" % prize_count()
	else:
		_prize_label.text = "LOCKED TIGHT"


func _process(delta: float) -> void:
	_time += delta
	if not visible:
		return
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 2.5) * 0.03
	if failed:
		_title.add_theme_color_override(&"font_color", W.BLOOD if int(_time * 6.0) % 2 == 0 else W.HAZARD)
	elif cracked:
		_title.add_theme_color_override(&"font_color", [Color(0.55, 1.0, 0.5), W.HAZARD, W.BLAZE][int(_time * 5.0) % 3])
	else:
		_title.add_theme_color_override(&"font_color", [W.HAZARD, W.BLAZE, W.CHROME][int(_time * 2.0) % 3])
	_board.queue_redraw()
	_pad.queue_redraw()


## The guesses board: a riveted steel vault face, TRIES rows of CODE_LEN
## tumbler windows; tried rows flip over to their marks one digit at a time.
func _draw_board() -> void:
	var size := _board.size
	var rect := Rect2(Vector2.ZERO, size)
	var shake := Vector2.ZERO
	if failed and _time - _ended_at < 0.8:
		shake = Vector2(sin(_time * 70.0) * 6.0, 0) * (1.0 - (_time - _ended_at) / 0.8)
	_board.draw_set_transform(shake)
	_board.draw_rect(rect, STEEL.darkened(0.55))
	_board.draw_rect(rect.grow(-6), STEEL.darkened(0.35))
	_board.draw_rect(rect.grow(-6), STEEL.lightened(0.05), false, 3.0)
	for p: Vector2 in [Vector2(14, 14), Vector2(size.x - 14, 14), Vector2(14, size.y - 14), size - Vector2(14, 14)]:
		W.rivet(_board, p, 4.0)
	# A big dial on each side, ticking round while you think.
	for side: float in [-1.0, 1.0]:
		var dial := Vector2(size.x / 2.0 + side * (size.x / 2.0 - 52.0), size.y / 2.0)
		_board.draw_circle(dial, 34, Color(0.1, 0.1, 0.1))
		_board.draw_circle(dial, 29, W.CHROME.darkened(0.3))
		var spin := _time * (3.0 if cracked else 0.6) * side + floorf(_time * 2.0) * 0.3
		for k in 10:
			var a := TAU * k / 10.0 + spin
			_board.draw_line(dial + Vector2.from_angle(a) * 22.0, dial + Vector2.from_angle(a) * 27.0, Color(0.1, 0.1, 0.1), 2.0)
		_board.draw_circle(dial, 9, W.CHROME.darkened(0.5))
		_board.draw_line(dial, dial + Vector2.from_angle(spin - PI / 2.0) * 20.0, W.BLOOD, 3.0)
	var font := W.title_font()
	var width := CODE_LEN * SLOT + (CODE_LEN - 1) * GAP
	var left := (size.x - width) / 2.0
	var top := (size.y - (TRIES * SLOT + (TRIES - 1) * GAP)) / 2.0
	for row in TRIES:
		var y := top + row * (SLOT + GAP)
		var tried := row < guesses.size()
		var current := row == guesses.size() and not cracked and not failed
		var pay := Vector2(left + width + 16, y + SLOT / 2.0 + 9)
		if not tried and not current:
			_board.draw_string(font, pay, "×%d" % pays_on(row + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(W.SAND, 0.3))
		elif current:
			_board.draw_string(font, pay, "×%d" % pays_on(row + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, W.HAZARD)
		for col in CODE_LEN:
			var slot := Rect2(left + col * (SLOT + GAP), y, SLOT, SLOT)
			var digit := 0
			var fill := Color(0.08, 0.07, 0.07)
			var flip := 1.0
			if tried:
				var guess: Array[int] = guesses[row]
				var mark: Array[int] = marks[row]
				digit = guess[col]
				var since := _time - _tried_at - col * FLIP if row == guesses.size() - 1 else 99.0
				if since < 0.0:
					fill = Color(0.12, 0.11, 0.1)
				else:
					flip = absf(cos(clampf(since / FLIP, 0.0, 1.0) * PI)) if since < FLIP else 1.0
					fill = [NONE_COLOR, ELSEWHERE_COLOR, RIGHT_COLOR][mark[col]] if since >= FLIP * 0.5 else Color(0.12, 0.11, 0.1)
				if cracked and row == guesses.size() - 1 and since > FLIP:
					fill = fill.lightened(0.15 + 0.15 * sin(_time * 10.0 + col))
			elif current and col < entry.size():
				digit = entry[col]
				fill = Color(0.16, 0.14, 0.12)
			var shown := Rect2(slot.position.x, slot.get_center().y - SLOT * flip / 2.0, SLOT, SLOT * flip)
			_board.draw_rect(shown, fill)
			var edge := Color(0.05, 0.05, 0.05)
			if current:
				edge = W.BLAZE if col == entry.size() and int(_time * 3.0) % 2 == 0 else W.SAND.darkened(0.3)
			_board.draw_rect(shown, edge, false, 3.0 if current else 2.0)
			if digit > 0 and flip > 0.3:
				_board.draw_string(font, Vector2(slot.position.x, slot.get_center().y + 15), str(digit), HORIZONTAL_ALIGNMENT_CENTER, SLOT, 42,
						Color(0.1, 0.08, 0.06) if tried and fill != NONE_COLOR and fill.v > 0.3 else W.SAND)
	_board.draw_set_transform(Vector2.ZERO)
	if failed:
		var flash := clampf(1.0 - (_time - _ended_at) * 1.5, 0.0, 1.0) * 0.4 + (0.12 if int(_time * 4.0) % 2 == 0 else 0.0)
		_board.draw_rect(rect, Color(W.BLOOD, flash))
	elif cracked:
		_board.draw_rect(rect, Color(0.5, 1.0, 0.5, clampf(0.5 - (_time - _ended_at), 0.0, 0.5)))


## The keypad: DIGITS keys, each coloured by what the tries taught you.
func _draw_pad() -> void:
	var font := W.title_font()
	var key_w := (_pad.size.x - (DIGITS - 1) * 10.0) / DIGITS
	for i in DIGITS:
		var d := i + 1
		var key := Rect2(i * (key_w + 10.0), 0, key_w, _pad.size.y)
		var k := known(d)
		var fill := STEEL
		if k == Mark.RIGHT:
			fill = RIGHT_COLOR
		elif k == Mark.ELSEWHERE:
			fill = ELSEWHERE_COLOR
		elif k == Mark.NONE:
			fill = NONE_COLOR
		var used := entry.has(d)
		if used:
			fill = fill.darkened(0.5)
		_pad.draw_rect(key.grow(-2), fill.darkened(0.5))
		_pad.draw_rect(Rect2(key.position, key.size - Vector2(0, 6)), fill)
		_pad.draw_rect(Rect2(key.position, key.size - Vector2(0, 6)), Color(0.05, 0.05, 0.05), false, 2.0)
		W.rivet(_pad, key.position + Vector2(8, 8), 2.5)
		_pad.draw_string(font, Vector2(key.position.x, key.position.y + key.size.y * 0.5 + 14), str(d), HORIZONTAL_ALIGNMENT_CENTER, key_w, 44,
				Color(W.SAND, 0.35) if used or k == Mark.NONE else Color(0.08, 0.06, 0.05) if k > Mark.NONE else W.SAND)


func _pad_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if not tapped:
		return
	var key_w := (_pad.size.x - (DIGITS - 1) * 10.0) / DIGITS
	var at: Vector2 = event.position
	press(clampi(floori(at.x / (key_w + 10.0)), 0, DIGITS - 1) + 1)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.02, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 1080)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 14)
	anchor.add_child(box)

	_title = Label.new()
	_title.text = "VAULT CRACK"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 64, W.HAZARD))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 24, W.SAND))

	var prize := HBoxContainer.new()
	prize.alignment = BoxContainer.ALIGNMENT_CENTER
	prize.add_theme_constant_override(&"separation", 10)
	box.add_child(prize)
	_prize_icon = ItemIcon.new(&"", 56.0)
	prize.add_child(_prize_icon)
	_prize_label = W.title(Label.new(), 26, W.SAND)
	_prize_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prize.add_child(_prize_label)

	_board = Control.new()
	_board.custom_minimum_size = Vector2(640, TRIES * SLOT + (TRIES - 1) * GAP + 36)
	_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_board.draw.connect(_draw_board)
	box.add_child(_board)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.title(_status, 32, W.SAND))

	_pad = Control.new()
	_pad.custom_minimum_size = Vector2(600, 92)
	_pad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pad.draw.connect(_draw_pad)
	_pad.gui_input.connect(_pad_input)
	box.add_child(_pad)

	_play_row = HBoxContainer.new()
	_play_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_play_row.add_theme_constant_override(&"separation", 14)
	box.add_child(_play_row)
	_leave = Button.new()
	_leave.text = "WALK AWAY"
	_leave.custom_minimum_size = Vector2(220, 86)
	W.button(_leave, W.RUST, 26)
	_leave.pressed.connect(leave)
	_play_row.add_child(_leave)
	_back = Button.new()
	_back.text = "⌫"
	_back.custom_minimum_size = Vector2(110, 86)
	W.button(_back, W.SCRAP, 34)
	_back.pressed.connect(back)
	_play_row.add_child(_back)
	_try = Button.new()
	_try.text = "TRY IT"
	_try.custom_minimum_size = Vector2(240, 86)
	W.button(_try, Color(0.2, 0.5, 0.3), 32)
	_try.pressed.connect(submit)
	_play_row.add_child(_try)

	_collect = Button.new()
	_collect.text = "GRAB THE LOOT"
	_collect.custom_minimum_size = Vector2(480, 96)
	_collect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_collect, Color(0.2, 0.5, 0.3), 34)
	_collect.pressed.connect(collect)
	box.add_child(_collect)

	_done = Button.new()
	_done.text = "RUN FOR IT"
	_done.custom_minimum_size = Vector2(400, 96)
	_done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_done, W.BLOOD, 34)
	_done.pressed.connect(give_up)
	box.add_child(_done)
