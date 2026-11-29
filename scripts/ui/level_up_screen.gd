class_name LevelUpScreen
extends CanvasLayer
## Pauses the game and offers 3 skills to choose from. Queues multiple level-ups.

## Ignore taps for this long after opening, so held controls don't pick by accident.
const INPUT_DELAY := 0.4

var skills: SkillManager

var _pending := 0
var _choices: Array = []
var _cards: VBoxContainer
var _title: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func enqueue() -> void:
	_pending += 1
	if not visible:
		_show_next()


func is_open() -> bool:
	return visible


## Picks the card at `index` (also used by tests).
func pick(index: int) -> void:
	if visible and index >= 0 and index < _choices.size():
		_choose(_choices[index])


func close() -> void:
	_pending = 0
	visible = false


func _show_next() -> void:
	if _pending <= 0 or Run.is_over:
		return
	_choices = skills.offer(3)
	if _choices.is_empty():
		_pending = 0
		return
	_pending -= 1
	_title.text = "LEVEL %d" % (Run.level - _pending)
	for child in _cards.get_children():
		child.queue_free()
	for data: SkillData in _choices:
		_cards.add_child(_make_card(data))
	visible = true
	get_tree().paused = true
	_set_cards_enabled(false)
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	_set_cards_enabled(true)


func _choose(data: SkillData) -> void:
	skills.acquire(data)
	visible = false
	get_tree().paused = false
	if _pending > 0:
		_show_next.call_deferred()


func _set_cards_enabled(enabled: bool) -> void:
	for card in _cards.get_children():
		if card is Button:
			card.disabled = not enabled


func _make_card(data: SkillData) -> Button:
	var level := skills.level_of(data.id) + 1
	var tag := "NEW" if level == 1 else "LV %d" % level
	var card := Button.new()
	card.custom_minimum_size = Vector2(640, 240)
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.text = "%s  ·  %s\n%s\n\n%s" % [data.display_name, tag, SkillData.RARITY_NAME[data.rarity], data.description]
	card.add_theme_font_size_override(&"font_size", 30)
	var color: Color = SkillData.RARITY_COLOR[data.rarity]
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color.darkened(0.55) if state != &"hover" else color.darkened(0.4)
		box.border_color = color.lightened(0.2)
		box.set_border_width_all(5)
		box.set_corner_radius_all(22)
		box.set_content_margin_all(20)
		card.add_theme_stylebox_override(state, box)
	card.pressed.connect(_choose.bind(data))
	return card


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1000)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 28)
	anchor.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override(&"font_size", 64)
	_title.add_theme_color_override(&"font_color", Color(1, 0.85, 0.3))
	box.add_child(_title)

	var hint := Label.new()
	hint.text = "Choose a skill"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override(&"font_size", 30)
	box.add_child(hint)

	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override(&"separation", 22)
	box.add_child(_cards)
