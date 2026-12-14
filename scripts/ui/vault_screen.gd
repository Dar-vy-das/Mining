class_name VaultScreen
extends CanvasLayer
## Vault Crack, the vault rat's game, once per rat: pauses the game and shows
## a wall of COLS x ROWS rusty safe doors. Behind them: PER_TYPE each of
## three items found by that depth (ores and crystals, deal). Tap doors open
## one by one until MATCH of one item show: you win that item, PRIZES[rank]
## of it by how dear it is (the cheapest pays most), times `mult` (the
## Safecracker's Stethoscope relic: 2). It always pays out: at worst the
## 7th door. Walking away before the first door leaves him there.
## `finished` hands (item, count) to the game (count 0: walked away).

signal finished(item: StringName, count: int)

const INPUT_DELAY := 0.4
const W := preload("res://scripts/ui/wasteland.gd")
const COLS := 4
const ROWS := 3
const PER_TYPE := 4
const MATCH := 3
## Prize counts for the three items, cheapest first.
const PRIZES: Array[int] = [6, 4, 3]
const DOOR := Color(0.42, 0.36, 0.33)
const LINES: Array[String] = [
	"\"Three of a kind and the loot's yours, pal.\"",
	"\"Pick a door. Any door. Heh heh.\"",
	"\"Crack the vault before the worm cracks you.\"",
]

## The three items behind the doors, cheapest first.
var types: Array[StringName] = []
## What's behind each door (COLS x ROWS, row by row).
var doors: Array[StringName] = []
var opened: Array[bool] = []
## The item won (&"" until three match).
var won := &""
var _mult := 1
var _time := 0.0
var _opened_at: Array[float] = []
var _tiles: Array[Control] = []
var _prize_row: HBoxContainer
var _prize_labels: Array[Label] = []
var _prize_icons: Array[ItemIcon] = []
var _status: Label
var _line: Label
var _title: Label
var _collect: Button
var _leave: Button
var _ready_at := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## The doors of a vault at `depth`: three different items found by then
## (ores and crystals with min_depth <= depth), PER_TYPE of each, shuffled.
## Returns {"types": cheapest first, "doors": COLS x ROWS items}.
static func deal(rng: RandomNumberGenerator, depth: int) -> Dictionary:
	var pool: Array[StringName] = []
	for id: StringName in Items.DATA:
		if Items.min_depth(id) <= depth:
			pool.append(id)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	var picked: Array[StringName] = pool.slice(0, 3)
	picked.sort_custom(func(a: StringName, b: StringName) -> bool: return Items.DATA[a].value < Items.DATA[b].value)
	var cells: Array[StringName] = []
	for id in picked:
		for k in PER_TYPE:
			cells.append(id)
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := cells[i]
		cells[i] = cells[j]
		cells[j] = swap
	return {"types": picked, "doors": cells}


func open(depth: int, vault_seed: int, mult := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = vault_seed
	var dealt := deal(rng, depth)
	types.assign(dealt.types)
	doors.assign(dealt.doors)
	opened.clear()
	_opened_at.clear()
	for i in doors.size():
		opened.append(false)
		_opened_at.append(0.0)
	won = &""
	_mult = mult
	_line.text = LINES[posmod(vault_seed, LINES.size())]
	_status.text = "OPEN DOORS TILL THREE MATCH"
	_status.remove_theme_color_override(&"font_color")
	for i in types.size():
		_prize_icons[i].item = types[i]
	_collect.visible = false
	_leave.visible = true
	visible = true
	get_tree().paused = true
	_ready_at = _time + INPUT_DELAY


func is_open() -> bool:
	return visible


## Prize for `item` (by its rank among the three, times the multiplier).
func prize_of(item: StringName) -> int:
	return PRIZES[types.find(item)] * _mult


## Doors of `item` opened so far.
func found(item: StringName) -> int:
	var count := 0
	for i in doors.size():
		if opened[i] and doors[i] == item:
			count += 1
	return count


## Opens door `i`; the MATCH-th of an item wins it.
func pick(i: int) -> void:
	if not visible or won != &"" or i < 0 or i >= doors.size() or opened[i] or _time < _ready_at:
		return
	opened[i] = true
	_opened_at[i] = _time
	_leave.visible = false
	if found(doors[i]) >= MATCH:
		won = doors[i]
		_status.text = "CRACKED!  %d × %s" % [prize_of(won), Items.display_name(won).to_upper()]
		_status.add_theme_color_override(&"font_color", Items.color(won).lightened(0.3))
		_collect.visible = true


func collect() -> void:
	if visible and won != &"":
		var item := won
		close()
		finished.emit(item, prize_of(item))


func leave() -> void:
	if visible and won == &"" and not opened.has(true):
		close()
		finished.emit(&"", 0)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _process(delta: float) -> void:
	_time += delta
	if not visible:
		return
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 2.5) * 0.03
	_title.add_theme_color_override(&"font_color", [W.HAZARD, W.BLAZE, Color(0.6, 1, 0.5)][int(_time * 3.0) % 3])
	for i in types.size():
		var pips := ""
		for k in MATCH:
			pips += "●" if k < found(types[i]) else "○"
		_prize_labels[i].text = "×%d\n%s" % [prize_of(types[i]), pips]
	for tile in _tiles:
		tile.queue_redraw()


func _draw_tile(tile: Control, i: int) -> void:
	var rect := Rect2(Vector2.ZERO, tile.size)
	var shut := not opened[i]
	var item := doors[i]
	tile.draw_rect(rect, Color(0.06, 0.05, 0.04))
	if shut:
		# A riveted safe door with a dial; the rest shake once the vault is won.
		var shake := Vector2(sin(_time * 40.0 + i) * 1.5, 0) if won != &"" else Vector2.ZERO
		var door := rect.grow(-6)
		door.position += shake
		tile.draw_rect(door, DOOR.darkened(0.15 if won != &"" else 0.0))
		tile.draw_rect(door.grow(-6), DOOR.lightened(0.08), false, 3.0)
		var dial := door.get_center()
		tile.draw_circle(dial, 22, Color(0.15, 0.14, 0.13))
		tile.draw_circle(dial, 18, W.CHROME.darkened(0.25))
		var a := _time * 0.8 + i
		tile.draw_line(dial, dial + Vector2.from_angle(a) * 14.0, W.BLOOD, 3.0)
		tile.draw_rect(Rect2(door.end.x - 16, dial.y - 16, 6, 32), W.CHROME.darkened(0.4))
		for p: Vector2 in [door.position + Vector2(8, 8), Vector2(door.end.x - 8, door.position.y + 8),
				Vector2(door.position.x + 8, door.end.y - 8), door.end - Vector2(8, 8)]:
			W.rivet(tile, p, 3.0)
		return
	# Open: the loot inside, popping in; matched items glow.
	var pop := clampf((_time - _opened_at[i]) * 6.0, 0.0, 1.0)
	var lit := won == item
	if lit:
		tile.draw_rect(rect.grow(-3), Color(Items.color(item), 0.25 + 0.15 * sin(_time * 8.0)))
	tile.draw_rect(rect.grow(-6), Color(0.12, 0.1, 0.09))
	ItemIcon.draw_item(tile, rect.get_center(), minf(rect.size.x, rect.size.y) * 0.7 * (0.6 + 0.4 * pop + (0.06 * sin(_time * 9.0) if lit else 0.0)), item)
	tile.draw_rect(rect.grow(-6), Items.color(item).darkened(0.2) if lit else Color(0.25, 0.2, 0.15), false, 3.0)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.02, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(660, 1060)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 16)
	anchor.add_child(box)

	_title = Label.new()
	_title.text = "VAULT CRACK"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 64, W.HAZARD))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 24, W.SAND))

	# The three prizes: what three of each pays, and how many are showing.
	_prize_row = HBoxContainer.new()
	_prize_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_prize_row.add_theme_constant_override(&"separation", 26)
	box.add_child(_prize_row)
	for i in 3:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override(&"separation", 6)
		var icon := ItemIcon.new(&"", 56.0)
		cell.add_child(icon)
		_prize_icons.append(icon)
		var label := W.title(Label.new(), 24, W.SAND)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(label)
		_prize_labels.append(label)
		_prize_row.add_child(cell)

	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for i in COLS * ROWS:
		var tile := Control.new()
		tile.custom_minimum_size = Vector2(140, 140)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.draw.connect(func() -> void: _draw_tile(tile, i))
		tile.gui_input.connect(func(event: InputEvent) -> void:
			var tapped: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
			if tapped:
				pick(i))
		grid.add_child(tile)
		_tiles.append(tile)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.title(_status, 34, W.SAND))

	_collect = Button.new()
	_collect.text = "GRAB THE LOOT"
	_collect.custom_minimum_size = Vector2(480, 96)
	_collect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_collect, Color(0.2, 0.5, 0.3), 34)
	_collect.pressed.connect(collect)
	box.add_child(_collect)

	_leave = Button.new()
	_leave.text = "WALK AWAY"
	_leave.custom_minimum_size = Vector2(320, 86)
	_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_leave, W.RUST, 32)
	_leave.pressed.connect(leave)
	box.add_child(_leave)
