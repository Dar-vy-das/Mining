class_name ArtifactScreen
extends CanvasLayer
## Pauses the game to reveal a freshly dug artifact: its drawing, rarity,
## name and bonus. Several found at once are shown one after another.

## Ignore taps for this long after opening, so held controls don't skip it by accident.
const INPUT_DELAY := 0.4
const W := preload("res://scripts/ui/wasteland.gd")

var _queue: Array[ArtifactData] = []
var _icon: ArtifactIcon
var _rarity: Label
var _name: Label
var _description: Label
var _claim: Button
var _time := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func enqueue(data: ArtifactData) -> void:
	_queue.append(data)
	if not visible:
		_show_next()


func is_open() -> bool:
	return visible


## The artifact on screen, or null.
func current() -> ArtifactData:
	return _icon.data if visible else null


## Closes the reveal (shows the next queued one, if any).
func claim() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	if not _queue.is_empty():
		_show_next.call_deferred()


func close() -> void:
	_queue.clear()
	visible = false


func _show_next() -> void:
	if Run.is_over or _queue.is_empty():
		_queue.clear()
		return
	var data: ArtifactData = _queue.pop_front()
	var color := data.rarity_color()
	_icon.data = data
	_rarity.text = data.rarity_name() + (" · %d MORE" % _queue.size() if not _queue.is_empty() else "")
	_rarity.add_theme_color_override(&"font_color", color)
	_name.text = data.display_name.to_upper()
	_name.add_theme_font_size_override(&"font_size", 56 if _name.text.length() <= 16 else 44)
	_name.add_theme_color_override(&"font_color", color.lightened(0.2))
	_description.text = data.description
	visible = true
	get_tree().paused = true
	_claim.disabled = true
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	_claim.disabled = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# The relic floats and sways.
	_icon.pivot_offset = _icon.size / 2.0
	_icon.rotation = sin(_time * 1.6) * 0.06
	_icon.position.y = sin(_time * 2.2) * 8.0


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.02, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1050)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 22)
	anchor.add_child(box)

	var title := Label.new()
	title.text = "RELIC FOUND!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.title(title, 68, W.BLAZE))

	# The icon sits in a fixed holder so its bobbing doesn't shift the layout.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 340)
	box.add_child(holder)
	_icon = ArtifactIcon.new(null, 320.0)
	_icon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_icon.offset_left = -160
	_icon.offset_right = 160
	_icon.offset_bottom = 320
	holder.add_child(_icon)

	_rarity = Label.new()
	_rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rarity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rarity.custom_minimum_size = Vector2(600, 0)
	box.add_child(W.title(_rarity, 34))

	# Long names wrap (and shrink, see _show_next) instead of pushing the
	# column wider than the screen, which threw the whole card off centre.
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.custom_minimum_size = Vector2(600, 0)
	box.add_child(W.title(_name, 56))

	_description = Label.new()
	_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size = Vector2(600, 0)
	box.add_child(W.text(_description, 34, W.SAND))

	_claim = Button.new()
	_claim.text = "BOLT IT ON"
	_claim.custom_minimum_size = Vector2(440, 120)
	_claim.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	W.button(_claim, W.FIRE.darkened(0.15), 42)
	_claim.pressed.connect(claim)
	box.add_child(_claim)
