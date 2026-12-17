class_name GamblerScreen
extends CanvasLayer
## The gambler's shell game, once per gambler: pauses the game; he names one
## flat stake that grows with depth (stake_at: STAKE_BASE + STAKE_PER_METRE a
## metre, in steps of STAKE_STEP; not a share of your cash, so he's no money
## machine), you bet it (if you have it), he shows a gold nugget under one of
## three rusty cans, shuffles them and you pick a can.
## He's a hustler: even the first game is quick, and every game played with
## a gambler this run makes the next one harder (LEVELS: Tricky, Hard, Very
## Hard, Brutal, Impossible): more moves, faster, a shorter look at the
## nugget, and more tricks mixed into the swaps - fake-outs (two cans slide
## at each other and back: nothing changes) and rotations (all three cans
## move one slot round). Right: you win PAYOUT x the stake (stake back +
## once more); wrong: the stake is gone. Walking away without
## betting leaves him there. `finished` hands (stake, won) to the game, which
## moves the money.

signal finished(stake: int, won: bool)

enum Phase { STAKE, SHOW, SHUFFLE, PICK, RESULT }

const INPUT_DELAY := 0.4
const W := preload("res://scripts/ui/wasteland.gd")
const STAKE_BASE := 20.0
const STAKE_PER_METRE := 2.0
const STAKE_STEP := 5
const PAYOUT := 2
## Difficulty by games played this run (the 5th and later: the last):
## moves, seconds per move, seconds the nugget is shown, and the chance a
## move is a fake-out (`feint`) or a three-can rotation (`rotate`).
const LEVELS: Array[Dictionary] = [
	{"name": "TRICKY", "swaps": 9, "swap_time": 0.26, "show_time": 0.8, "feint": 0.0, "rotate": 0.0, "color": Color(0.95, 0.85, 0.3)},
	{"name": "HARD", "swaps": 12, "swap_time": 0.2, "show_time": 0.65, "feint": 0.2, "rotate": 0.0, "color": Color(1.0, 0.55, 0.15)},
	{"name": "VERY HARD", "swaps": 15, "swap_time": 0.15, "show_time": 0.5, "feint": 0.2, "rotate": 0.25, "color": Color(1.0, 0.25, 0.2)},
	{"name": "BRUTAL", "swaps": 19, "swap_time": 0.12, "show_time": 0.4, "feint": 0.25, "rotate": 0.3, "color": Color(1.0, 0.2, 0.55)},
	{"name": "IMPOSSIBLE", "swaps": 24, "swap_time": 0.09, "show_time": 0.35, "feint": 0.3, "rotate": 0.35, "color": Color(0.85, 0.3, 1.0)},
]
## Kinds of move in a shuffle.
enum Move { SWAP, FEINT, ROTATE }
const SLOT_GAP := 170.0
const CAN := Color(0.62, 0.33, 0.14)
const LINES: Array[String] = [
	"\"Follow the nugget, friend. Easy money.\"",
	"\"Three cans, one nugget. Feeling lucky?\"",
	"\"Keep your eye on the gold... if you can.\"",
]

var phase := Phase.STAKE
## Games played with gamblers this run (the screen lives as long as the run).
var games_played := 0
var _level := LEVELS[0]
var _level_label: Label
var _xray := false
var _money := 0
var _stake := 0
var _won := false
var _picked := -1
var _rng := RandomNumberGenerator.new()
## Slot (0..2, left to right) each can stands in; the nugget is under _prize_can.
var _slot_of: Array[int] = [0, 1, 2]
var _prize_can := 0
var _swaps: Array = []  # [slot a, slot b, Move] (ROTATE: b is the direction, +1 or -1)
var _swap_i := 0
var _t := 0.0
var _time := 0.0
var _table: Control
var _line: Label
var _cash_label: Label
var _status: Label
var _stake_row: HBoxContainer
var _pick_row: HBoxContainer
var _bet_button: Button
## The stake this gambler names (stake_at his depth).
var _offer := 0
## Winnings multiplier (Encore Horn: 2).
var _mult := 1
var _leave_button: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## The flat stake a gambler at `depth` metres names.
static func stake_at(depth: int) -> int:
	return maxi(STAKE_STEP, roundi((STAKE_BASE + maxi(depth, 0) * STAKE_PER_METRE) / STAKE_STEP) * STAKE_STEP)


## `xray` (X-Ray Goggles relic): the nugget shows through its can.
func open(money: int, depth: int, game_seed: int, xray := false, mult := 1) -> void:
	_money = money
	_mult = mult
	_offer = stake_at(depth)
	_xray = xray
	_rng.seed = game_seed
	_stake = 0
	_won = false
	_picked = -1
	_slot_of = [0, 1, 2]
	_prize_can = _rng.randi_range(0, 2)
	phase = Phase.STAKE
	_line.text = LINES[posmod(game_seed, LINES.size())]
	_level = LEVELS[level()]
	_level_label.text = "DIFFICULTY  %d/%d  ·  %s" % [level() + 1, LEVELS.size(), _level.name]
	_level_label.add_theme_color_override(&"font_color", _level.color)
	_cash_label.text = "YOUR CASH  $%d" % money
	_status.text = ("ONE GAME, ONE STAKE: $%d" % _offer) if can_bet() else ("\"$%d to play, friend. Come back richer.\"" % _offer)
	_bet_button.text = "BET $%d  ·  WIN $%d" % [_offer, win_total()]
	_bet_button.disabled = true
	_stake_row.visible = true
	_pick_row.visible = false
	_leave_button.text = "WALK AWAY"
	_leave_button.visible = true
	visible = true
	get_tree().paused = true
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	_bet_button.disabled = not can_bet()


func is_open() -> bool:
	return visible


## Difficulty of the next game (LEVELS index): one step up per game played.
func level() -> int:
	return mini(games_played, LEVELS.size() - 1)


## Seconds a game at LEVELS[i] takes from the bet to picking.
static func shuffle_time(i: int) -> float:
	return LEVELS[i].show_time + LEVELS[i].swaps * LEVELS[i].swap_time


## The stake he names (stake_at his depth).
func offer() -> int:
	return _offer


## What a win hands back: the stake plus the winnings (x _mult).
func win_total() -> int:
	return _offer + _offer * (PAYOUT - 1) * _mult


## Whether you have the cash for his stake.
func can_bet() -> bool:
	return _money >= _offer


## The slot the nugget is under now.
func prize_slot() -> int:
	return _slot_of[_prize_can]


func stake() -> int:
	return _stake


func won() -> bool:
	return _won


## Bets his stake; he shows the nugget and shuffles (`instant`: straight
## to picking, tests).
func bet(instant := false) -> void:
	if not visible or phase != Phase.STAKE or not can_bet():
		return
	_stake = _offer
	games_played += 1
	_swaps.clear()
	for k in int(_level.swaps):
		var roll := _rng.randf()
		if roll < float(_level.rotate):
			_swaps.append([0, 1 if _rng.randf() < 0.5 else -1, Move.ROTATE])
			continue
		var a := _rng.randi_range(0, 2)
		var b := (a + _rng.randi_range(1, 2)) % 3
		_swaps.append([a, b, Move.FEINT if roll < float(_level.rotate) + float(_level.feint) else Move.SWAP])
	_stake_row.visible = false
	_leave_button.visible = false
	_cash_label.text = "STAKE  $%d  ·  WIN  $%d" % [_stake, win_total()]
	_status.text = "WATCH THE NUGGET..."
	phase = Phase.SHOW
	_t = 0.0
	_swap_i = 0
	if instant:
		while _swap_i < _swaps.size():
			_apply_swap(_swaps[_swap_i])
			_swap_i += 1
		_start_pick()


## Lifts the can in `slot`: the nugget there wins.
func pick(slot: int) -> void:
	if not visible or phase != Phase.PICK or slot < 0 or slot > 2:
		return
	_picked = slot
	_won = slot == prize_slot()
	phase = Phase.RESULT
	_t = 0.0
	_pick_row.visible = false
	_status.text = ("YOU WIN  $%d!" % win_total()) if _won else ("LOST  $%d" % _stake)
	_status.add_theme_color_override(&"font_color", Color(0.5, 1, 0.55) if _won else W.BLOOD.lightened(0.2))
	_leave_button.text = "LEAVE"
	_leave_button.visible = true


## Closes: hands over the stake and result (0 if you never bet).
func leave() -> void:
	if not visible or phase in [Phase.SHOW, Phase.SHUFFLE, Phase.PICK]:
		return
	visible = false
	get_tree().paused = false
	_status.remove_theme_color_override(&"font_color")
	finished.emit(_stake, _won)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _apply_swap(swap: Array) -> void:
	if swap[2] == Move.FEINT:
		return
	if swap[2] == Move.ROTATE:
		for can in 3:
			_slot_of[can] = posmod(_slot_of[can] + int(swap[1]), 3)
		return
	for can in 3:
		if _slot_of[can] == swap[0]:
			_slot_of[can] = swap[1]
		elif _slot_of[can] == swap[1]:
			_slot_of[can] = swap[0]


func _start_pick() -> void:
	phase = Phase.PICK
	_status.text = "WHERE'S THE NUGGET?"
	_pick_row.visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_t += delta
	match phase:
		Phase.SHOW:
			if _t >= _level.show_time:
				phase = Phase.SHUFFLE
				_t = 0.0
		Phase.SHUFFLE:
			if _t >= _level.swap_time:
				_t -= _level.swap_time
				_apply_swap(_swaps[_swap_i])
				_swap_i += 1
				if _swap_i >= _swaps.size():
					_start_pick()
	_table.queue_redraw()


## Where a can is drawn: its slot, or moving along an arc mid-swap.
func _can_pos(can: int, base: Vector2) -> Vector2:
	var slot := _slot_of[can]
	var pos := base + Vector2((slot - 1) * SLOT_GAP, 0)
	if phase == Phase.SHUFFLE and _swap_i < _swaps.size():
		var swap: Array = _swaps[_swap_i]
		var k := smoothstep(0.0, 1.0, _t / _level.swap_time)
		if swap[2] == Move.ROTATE:
			# Every can one slot round; the one wrapping round swings out front.
			var to := posmod(slot + int(swap[1]), 3)
			var x := lerpf((slot - 1) * SLOT_GAP, (to - 1) * SLOT_GAP, k)
			var wraps := absi(to - slot) == 2
			return base + Vector2(x, sin(k * PI) * (34.0 if wraps else -14.0))
		if swap[2] == Move.FEINT and (slot == swap[0] or slot == swap[1]):
			# Slide most of the way at each other, then back: nothing changes.
			var other_f: int = swap[1] if slot == swap[0] else swap[0]
			var reach := sin(k * PI) * 0.7
			var arc_f := sin(k * PI) * 40.0 * (1.0 if slot == swap[0] else -1.0)
			return base + Vector2(lerpf((slot - 1) * SLOT_GAP, (other_f - 1) * SLOT_GAP, reach), arc_f * 0.5)
		if slot == swap[0] or slot == swap[1]:
			var other: int = swap[1] if slot == swap[0] else swap[0]
			var x := lerpf((slot - 1) * SLOT_GAP, (other - 1) * SLOT_GAP, k)
			var arc := sin(k * PI) * 40.0 * (1.0 if slot == swap[0] else -1.0)
			pos = base + Vector2(x, arc * 0.5)
	return pos


func _draw_table() -> void:
	var size := _table.size
	var base := Vector2(size.x / 2.0, size.y - 70.0)
	# Crate table top.
	_table.draw_rect(Rect2(Vector2(20, base.y), Vector2(size.x - 40, 40)), Color(0.45, 0.3, 0.16))
	_table.draw_rect(Rect2(Vector2(20, base.y), Vector2(size.x - 40, 40)), Color(0.2, 0.12, 0.06), false, 3.0)
	for can in 3:
		var at := _can_pos(can, base)
		var lift := 0.0
		var slot := _slot_of[can]
		if phase == Phase.SHOW and can == _prize_can:
			lift = sin(minf(_t / _level.show_time, 1.0) * PI) * 90.0
		elif phase == Phase.RESULT and (slot == _picked or (_t > 0.6 and can == _prize_can)):
			lift = minf(_t * 4.0, 1.0) * 90.0
		if can == _prize_can and (lift > 0.0):
			_table.draw_circle(at + Vector2(0, -16), 18, Color(0.55, 0.4, 0.1))
			_table.draw_circle(at + Vector2(0, -16), 15, Items.color(&"gold"))
			_table.draw_circle(at + Vector2(-5, -21), 4, Color(1, 1, 0.85))
		_draw_can(at + Vector2(0, -lift))
		if _xray and can == _prize_can and lift <= 0.0 and phase in [Phase.SHUFFLE, Phase.PICK]:
			# X-Ray Goggles: the nugget glows green through the can.
			var glow := 0.6 + 0.4 * sin(_time * 8.0)
			_table.draw_circle(at + Vector2(0, -16), 26, Color(0.3, 1.0, 0.35, 0.25 * glow))
			_table.draw_circle(at + Vector2(0, -16), 15, Color(0.45, 1.0, 0.45, 0.75 * glow))
			_table.draw_arc(at + Vector2(0, -16), 19, 0.0, TAU, 20, Color(0.7, 1.0, 0.7, glow), 2.0)
	if phase == Phase.PICK:
		var pulse := 0.5 + 0.5 * sin(_time * 6.0)
		for slot in 3:
			_table.draw_string(W.title_font(), base + Vector2((slot - 1) * SLOT_GAP - 10, -150 - pulse * 6.0), "?",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 40, W.HAZARD)


func _draw_can(base: Vector2) -> void:
	var w := 50.0
	var h := 100.0
	_table.draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(w, 0), base + Vector2(w * 0.8, -h),
			base + Vector2(-w * 0.8, -h)]), CAN)
	for k in 3:
		var y := -h * (0.25 + k * 0.25)
		_table.draw_line(base + Vector2(-w * (0.95 - k * 0.05), y), base + Vector2(w * (0.95 - k * 0.05), y), CAN.darkened(0.35), 4.0)
	_table.draw_line(base + Vector2(-w * 0.8, -h), base + Vector2(w * 0.8, -h), CAN.lightened(0.25), 5.0)
	_table.draw_circle(base + Vector2(-w * 0.4, -h * 0.6), 6, Color(0.36, 0.15, 0.06, 0.8))  # rust spot


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.05, 0.9)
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
	title.text = "THE GAMBLER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(title, 64, Color(0.3, 0.9, 0.45)))
	_level_label = Label.new()
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_level_label, 30, W.SAND))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 28, W.SAND))
	_cash_label = Label.new()
	_cash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_cash_label, 32, W.BLAZE))

	_table = Control.new()
	_table.custom_minimum_size = Vector2(620, 340)
	_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table.draw.connect(_draw_table)
	box.add_child(_table)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.title(_status, 34, W.SAND))

	_pick_row = HBoxContainer.new()
	_pick_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pick_row.add_theme_constant_override(&"separation", 22)
	box.add_child(_pick_row)
	for slot in 3:
		var button := Button.new()
		button.text = "PICK"
		button.custom_minimum_size = Vector2(150, 90)
		W.button(button, W.HAZARD.darkened(0.35), 30)
		button.pressed.connect(func() -> void: pick(slot))
		_pick_row.add_child(button)

	_stake_row = HBoxContainer.new()
	_stake_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stake_row.add_theme_constant_override(&"separation", 12)
	box.add_child(_stake_row)
	_bet_button = Button.new()
	_bet_button.custom_minimum_size = Vector2(480, 100)
	W.button(_bet_button, Color(0.2, 0.5, 0.3), 34)
	_bet_button.pressed.connect(func() -> void: bet())
	_stake_row.add_child(_bet_button)

	_leave_button = Button.new()
	_leave_button.custom_minimum_size = Vector2(320, 90)
	_leave_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_leave_button, W.RUST, 34)
	_leave_button.pressed.connect(leave)
	box.add_child(_leave_button)
