class_name SmithScreen
extends CanvasLayer
## The blacksmith's forge (Blacksmiths, NPC kind &"smith"): pauses the game
## and lists every ore in the cargo that makes a bar (Items.BARS, not coal).
## SMELT turns that ore into bars, Items.BAR_ORES ores a bar, as many as the
## cargo holds (leftovers stay ore). A bar takes one cargo slot and sells at
## the next shop for its ores' price plus Items.BAR_BONUS. Smelting is free.
## He stays: every visit opens it again.

## Left the forge: `bars` made this visit.
signal finished(bars: int)

const INPUT_DELAY := 0.3
const W := preload("res://scripts/ui/wasteland.gd")
const LINES: Array[String] = [
	"\"FIVE LUMPS OF ROCK IN, ONE SHINY BAR OUT! THAT'S SCIENCE!\"",
	"\"STOP HAULING GRAVEL! LET ME BOIL IT DOWN FOR YOU!\"",
	"\"HOTTEST FORGE IN THE DEEP! DON'T TOUCH ANYTHING!\"",
	"\"BARS STACK! ORE ROLLS AROUND! YOUR CHOICE, GENIUS!\"",
]

var _player: Player
var _time := 0.0
var _bars := 0
var _title: Label
var _line: Label
var _cargo: Label
var _rows: VBoxContainer
var _all: Button
var _leave: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## Ores in the cargo that make a bar, cheapest first.
static func smeltable() -> Array[StringName]:
	var result: Array[StringName] = []
	for ore in Items.ORES:
		if Items.bar_of(ore) != &"" and Run.inventory.get(ore, 0) > 0:
			result.append(ore)
	return result


## Bars `count` of `ore` makes.
static func bars_from(count: int) -> int:
	return floori(count / float(Items.BAR_ORES))


## Smelts all of `ore` in the cargo that makes bars: returns the bars made.
static func smelt(ore: StringName) -> int:
	var bar := Items.bar_of(ore)
	var bars := bars_from(Run.inventory.get(ore, 0))
	if bar == &"" or bars <= 0:
		return 0
	Run.remove_item(ore, bars * Items.BAR_ORES)
	Run.add_item(bar, bars)
	return bars


func open(player: Player, line_seed: int) -> void:
	_player = player
	_bars = 0
	_line.text = LINES[posmod(line_seed, LINES.size())]
	_refresh()
	visible = true
	get_tree().paused = true
	_set_enabled(false)
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	if visible:
		_refresh()


func is_open() -> bool:
	return visible


## Smelts one ore (a row's button).
func smelt_ore(ore: StringName) -> void:
	if visible:
		_bars += smelt(ore)
		_refresh()


func smelt_all() -> void:
	if not visible:
		return
	for ore in smeltable():
		_bars += smelt(ore)
	_refresh()


func leave() -> void:
	if visible:
		close()
		finished.emit(_bars)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _refresh() -> void:
	_cargo.text = "CARGO  %d / %d" % [_player.cargo_load(), roundi(_player.stats.get_value(&"cargo"))]
	for child in _rows.get_children():
		child.queue_free()
	var any := false
	for ore in smeltable():
		var bars := bars_from(Run.inventory[ore])
		any = any or bars > 0
		_rows.add_child(_row(ore, bars))
	if smeltable().is_empty():
		var empty := Label.new()
		empty.text = "NO ORE?! THEN WHY ARE YOU HERE?!"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(W.title(empty, 30, W.SAND))
	_all.disabled = not any
	_all.text = "SMELT EVERYTHING" if any else "NEED %d OF AN ORE" % Items.BAR_ORES


func _set_enabled(on: bool) -> void:
	_all.disabled = not on
	for row in _rows.get_children():
		if row.has_meta(&"smelt"):
			(row.get_meta(&"smelt") as Button).disabled = not on or not row.get_meta(&"ok")


## One ore: swatch, name x count, and SMELT (n bars, what they sell for).
func _row(ore: StringName, bars: int) -> Control:
	var row := PanelContainer.new()
	var style: StyleBoxFlat = W.panel(Items.color(ore).darkened(0.3), W.OIL.lightened(0.04))
	style.content_margin_top = 4
	style.content_margin_bottom = 6
	row.add_theme_stylebox_override(&"panel", style)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 14)
	row.add_child(hbox)
	var swatch := ColorRect.new()
	swatch.color = Items.color(ore)
	swatch.custom_minimum_size = Vector2(24, 24)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(swatch)
	var name_label := Label.new()
	name_label.text = "%s  x%d" % [Items.display_name(ore).to_upper(), Run.inventory[ore]]
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(W.text(name_label, 24, W.SAND))
	var button := Button.new()
	button.custom_minimum_size = Vector2(250, 60)
	if bars > 0:
		var worth := bars * Items.value_of(Items.bar_of(ore), _player.stats)
		button.text = "%d BAR%s  $%d" % [bars, "" if bars == 1 else "S", worth]
	else:
		button.text = "NEED %d" % Items.BAR_ORES
	W.button(button, Color(0.55, 0.3, 0.1), 24)
	button.disabled = bars <= 0
	button.pressed.connect(smelt_ore.bind(ore))
	hbox.add_child(button)
	row.set_meta(&"smelt", button)
	row.set_meta(&"ok", bars > 0)
	return row


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var colors: Array[Color] = [W.FIRE, W.BLAZE, Color(1, 0.6, 0.2)]
	_title.add_theme_color_override(&"font_color", colors[int(_time * 5.0) % colors.size()])
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 6.0) * 0.04
	_title.scale = Vector2.ONE * (1.0 + 0.05 * absf(sin(_time * 4.0)))


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.03, 0.01, 0.9)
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
	box.add_theme_constant_override(&"separation", 18)
	anchor.add_child(box)

	_title = Label.new()
	_title.text = "THE FORGE"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_title, 64, W.FIRE))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 26, W.SAND))
	var rule := Label.new()
	rule.text = "%d ORES → 1 BAR  ·  +%d%% VALUE  ·  1 CARGO SLOT" % [Items.BAR_ORES, roundi(Items.BAR_BONUS * 100.0)]
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(rule, 26, W.BLAZE))
	_cargo = Label.new()
	_cargo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(_cargo, 32, Color(0.6, 1, 0.45)))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 8)
	box.add_child(_rows)

	_all = Button.new()
	_all.custom_minimum_size = Vector2(520, 96)
	_all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_all, Color(0.65, 0.3, 0.08), 32)
	_all.pressed.connect(smelt_all)
	box.add_child(_all)

	_leave = Button.new()
	_leave.text = "DRIVE ON"
	_leave.custom_minimum_size = Vector2(320, 86)
	_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_leave, W.RUST, 32)
	_leave.pressed.connect(leave)
	box.add_child(_leave)
