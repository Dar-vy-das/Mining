class_name MinerScreen
extends CanvasLayer
## The old miner's gift: pauses the game and shows Artifacts.miner_offer -
## three artifacts that raise ore / crystal prices, one of them foiled (a
## rainbow card: +25%, or a silver COLD foil card: +50%). The player takes
## one for free; `chosen` hands it to the game.

signal chosen(data: ArtifactData)

## Ignore taps for this long after opening, so held controls don't pick by accident.
const INPUT_DELAY := 0.4
const W := preload("res://scripts/ui/wasteland.gd")
const LINES: Array[String] = [
	"\"Take one, kid. On the house.\"",
	"\"Dug these up before your granddad was born.\"",
	"\"Worm got my rig. You keep going.\"",
	"\"Pick one. Make the old dirt pay.\"",
]

var _offer: Array[ArtifactData] = []
var _line: Label
var _cards: VBoxContainer
var _buttons: Array[Button] = []
## Foiled cards' borders shimmer: [StyleBoxFlat, Foil].
var _foil_styles: Array = []
var _time := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func open(offer: Array[ArtifactData], line := -1) -> void:
	_offer = offer
	_line.text = LINES[line if line >= 0 else randi() % LINES.size()]
	for child in _cards.get_children():
		child.queue_free()
	_buttons.clear()
	_foil_styles.clear()
	for data in offer:
		_cards.add_child(_make_card(data))
	visible = true
	get_tree().paused = true
	for button in _buttons:
		button.disabled = true
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	for button in _buttons:
		button.disabled = false


func is_open() -> bool:
	return visible


func offer() -> Array[ArtifactData]:
	return _offer


## Takes the offer's i-th artifact and closes.
func pick(i: int) -> void:
	if not visible or i < 0 or i >= _offer.size():
		return
	var data := _offer[i]
	close()
	chosen.emit(data)


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for pair: Array in _foil_styles:
		var style: StyleBoxFlat = pair[0]
		if pair[1] == ArtifactData.Foil.COLD:
			style.border_color = W.CHROME.lerp(Color(0.85, 0.95, 1.0), 0.5 + 0.5 * sin(_time * 4.0))
		else:
			style.border_color = Color.from_hsv(fposmod(_time * 0.6, 1.0), 0.65, 1.0)


func _make_card(data: ArtifactData) -> PanelContainer:
	var card := PanelContainer.new()
	var accent := data.rarity_color()
	var style: StyleBoxFlat = W.panel(accent, W.OIL.lightened(0.04))
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	if data.is_foil():
		style.set_border_width_all(6)
		style.bg_color = Color(0.13, 0.14, 0.16) if data.foil == ArtifactData.Foil.COLD else Color(0.14, 0.07, 0.14)
		_foil_styles.append([style, data.foil])
	card.add_theme_stylebox_override(&"panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 12)
	card.add_child(hbox)
	var icon := ArtifactIcon.new(data, 140.0)
	hbox.add_child(icon)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override(&"separation", 2)
	hbox.add_child(info)
	var tag := Label.new()
	tag.text = ("%s · %s" % [data.foil_name(), data.rarity_name()]) if data.is_foil() else data.rarity_name()
	var tag_color := accent
	if data.foil == ArtifactData.Foil.COLD:
		tag_color = Color(0.85, 0.95, 1.0)
	elif data.foil == ArtifactData.Foil.RAINBOW:
		tag_color = W.NEON
	info.add_child(W.text(tag, 20, tag_color))
	var title := Label.new()
	title.text = data.display_name.to_upper()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(W.title(title, 28, data.color.lightened(0.6 if data.color.get_luminance() < 0.25 else 0.25)))
	var desc := Label.new()
	desc.text = data.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 280
	info.add_child(W.text(desc, 20, W.SAND.darkened(0.05)))

	var button := Button.new()
	button.text = "TAKE"
	button.custom_minimum_size = Vector2(120, 80)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	W.button(button, W.NEON.darkened(0.35) if data.is_foil() else W.FIRE.darkened(0.15), 30)
	var index := _buttons.size()
	button.pressed.connect(func() -> void: pick(index))
	hbox.add_child(button)
	_buttons.append(button)
	return card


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
	title.text = "OLD MINER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(title, 64, W.BLAZE))
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_line, 28, W.SAND))
	var hint := Label.new()
	hint.text = "PICK ONE GIFT · RAISES ORE PRICES"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.text(hint, 20, W.SAND.darkened(0.3)))

	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override(&"separation", 14)
	box.add_child(_cards)
