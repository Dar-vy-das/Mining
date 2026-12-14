class_name HudPopup
extends CanvasLayer
## A card over the game, opened from the HUD (game paused while it's up):
## the cargo's load (show_cargo: every item carried with its picture, count
## and worth, and the total), or one artifact (show_relic: its drawing,
## rarity, name and what it does). Tap anywhere to close.

## Ignore taps for this long after opening, so the opening tap doesn't close it.
const INPUT_DELAY := 0.25
const W := preload("res://scripts/ui/wasteland.gd")

var _card: PanelContainer
var _box: VBoxContainer
var _opened_at := 0.0


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_tap)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override(&"panel", W.panel(W.RUST, W.OIL))
	_card.custom_minimum_size = Vector2(560, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.gui_input.connect(_on_tap)
	center.add_child(_card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override(&"separation", 12)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_box)


func is_open() -> bool:
	return visible


## The cargo: one row per item carried (picture, name, count, worth).
func show_cargo(player: Player) -> void:
	if not _can_open():
		return
	_clear()
	var hold := int(player.stats.get_value(&"cargo"))
	_title("CARGO  %d/%d" % [player.cargo_load(), hold], W.HAZARD)
	var ids: Array = Run.inventory.keys().filter(func(id: StringName) -> bool: return Run.inventory[id] > 0)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return Items.value_of(a, player.stats) > Items.value_of(b, player.stats))
	if ids.is_empty():
		_line("Empty. Go dig something shiny.", W.SAND)
	var total := 0
	for id: StringName in ids:
		var count: int = Run.inventory[id]
		var each := Items.value_of(id, player.stats)
		total += each * count
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ItemIcon.new(id, 52.0))
		var title := W.title(Label.new(), 28, Items.color(id).lightened(0.25))
		title.text = Items.display_name(id).to_upper()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(title)
		var amount := W.title(Label.new(), 28, W.SAND)
		amount.text = "×%d" % count
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(amount)
		var worth := W.text(Label.new(), 22, Color(0.6, 1, 0.5))
		worth.text = "$%d" % (each * count) + ("" if player.takes_cargo(id) else "  FREE")
		worth.custom_minimum_size = Vector2(120, 0)
		worth.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		worth.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(worth)
		_box.add_child(row)
	if total > 0:
		_line("WORTH  $%d  AT THE SHOP" % total, Color(0.6, 1, 0.5), 30)
	_footer()


## One artifact: its drawing (animated), rarity, name and effect.
func show_relic(data: ArtifactData) -> void:
	if data == null or not _can_open():
		return
	_clear()
	var icon := ArtifactIcon.new(data, 200.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(icon)
	var color := data.rarity_color()
	_line(data.rarity_name() + ("  ·  " + data.foil_name() if data.is_foil() else ""), color, 24)
	_title(data.display_name.to_upper(), color.lightened(0.2))
	_line(data.description, W.SAND, 26)
	_footer()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false


func _can_open() -> bool:
	return not (visible or Run.is_over or get_tree().paused)


func _clear() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()


func _title(text: String, color: Color) -> void:
	var label := W.title(Label.new(), 40, color)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(label)


func _line(text: String, color: Color, font_size := 26) -> void:
	var label := W.text(Label.new(), font_size, color)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 0)
	_box.add_child(label)


func _footer() -> void:
	_line("TAP TO CLOSE", Color(W.SAND, 0.5), 18)
	visible = true
	get_tree().paused = true
	_opened_at = Time.get_ticks_msec() / 1000.0


func _on_tap(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tapped and Time.get_ticks_msec() / 1000.0 - _opened_at >= INPUT_DELAY:
		close()
