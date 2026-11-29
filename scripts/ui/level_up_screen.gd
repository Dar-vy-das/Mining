class_name LevelUpScreen
extends CanvasLayer
## Pauses the game and offers skills to choose from. Used for level-ups
## (queued, one screen per level) and for special offers from events.

## Ignore taps for this long after opening, so held controls don't pick by accident.
const INPUT_DELAY := 0.4

var skills: SkillManager

var _queue: Array = []  # Array of {"title": String, "subtitle": String, "choices": Array or null}
var _choices: Array = []
var _cards: VBoxContainer
var _title: Label
var _subtitle: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## Queues a level-up offer (choices are rolled when it is shown).
func enqueue() -> void:
	_queue.append({"title": "", "subtitle": "Choose a skill", "choices": null})
	if not visible:
		_show_next()


## Queues a specific offer, e.g. from an event.
func open_offer(title: String, subtitle: String, choices: Array) -> void:
	if choices.is_empty():
		return
	_queue.append({"title": title, "subtitle": subtitle, "choices": choices})
	if not visible:
		_show_next()


func is_open() -> bool:
	return visible


## Picks the card at `index` (also used by tests).
func pick(index: int) -> void:
	if visible and index >= 0 and index < _choices.size():
		_choose(_choices[index])


func close() -> void:
	_queue.clear()
	visible = false


func _show_next() -> void:
	if Run.is_over:
		_queue.clear()
		return
	while not _queue.is_empty():
		var entry: Dictionary = _queue.pop_front()
		_choices = entry.choices if entry.choices != null else skills.offer(3)
		if _choices.is_empty():
			continue
		var pending_levels := _queue.filter(func(e: Dictionary) -> bool: return e.choices == null).size()
		_title.text = entry.title if entry.title else "LEVEL %d" % (Run.level - pending_levels)
		_subtitle.text = entry.subtitle
		for child in _cards.get_children():
			child.queue_free()
		for data: SkillData in _choices:
			_cards.add_child(_make_card(data))
		visible = true
		get_tree().paused = true
		_set_cards_enabled(false)
		await get_tree().create_timer(INPUT_DELAY, true).timeout
		_set_cards_enabled(true)
		return


func _choose(data: SkillData) -> void:
	skills.acquire(data)
	visible = false
	get_tree().paused = false
	if not _queue.is_empty():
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

	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override(&"font_size", 30)
	box.add_child(_subtitle)

	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override(&"separation", 22)
	box.add_child(_cards)
