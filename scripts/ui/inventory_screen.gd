class_name InventoryScreen
extends CanvasLayer
## Cargo hold view: items, counts, sell values; drop stacks to free space.
## Pauses the game while open.

var _player: Player
var _header: Label
var _list: VBoxContainer
var _total: Label


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func bind(player: Player) -> void:
	_player = player
	player.cargo.changed.connect(func() -> void:
		if visible:
			_refresh())


func is_open() -> bool:
	return visible


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	_refresh()
	visible = true
	get_tree().paused = true


func close() -> void:
	if visible:
		visible = false
		get_tree().paused = false


func _refresh() -> void:
	var cargo := _player.cargo
	_header.text = "CARGO  %d / %d" % [cargo.used(), cargo.capacity]
	_total.text = "Total value: $%d" % Items.cargo_value(cargo, _player.stats)
	for child in _list.get_children():
		child.queue_free()
	if cargo.is_empty():
		var empty := Label.new()
		empty.text = "Empty. Dig stone and crystals,\nthen sell them at a Mineral Shop."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override(&"font_size", 28)
		_list.add_child(empty)
		return
	for id: StringName in cargo.ids():
		_list.add_child(_make_row(id))


func _make_row(id: StringName) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)

	var swatch := ColorRect.new()
	swatch.color = Items.color(id)
	swatch.custom_minimum_size = Vector2(44, 44)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)

	var label := Label.new()
	var each := Items.sell_value(id, _player.stats)
	label.text = "%s  x%d\n$%d each  ·  $%d" % [Items.display_name(id), _player.cargo.count(id), each, each * _player.cargo.count(id)]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", 28)
	row.add_child(label)

	var drop := Button.new()
	drop.text = "DROP"
	drop.custom_minimum_size = Vector2(140, 80)
	drop.add_theme_font_size_override(&"font_size", 26)
	drop.pressed.connect(func() -> void: _player.cargo.remove(id, _player.cargo.count(id)))
	_style(drop, Color(0.55, 0.2, 0.15))
	row.add_child(drop)
	return row


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := ScreenAnchor.new()
	anchor.corner = ScreenAnchor.Corner.CENTER
	anchor.margin = Vector2.ZERO
	anchor.size = Vector2(640, 1100)
	add_child(anchor)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 22)
	anchor.add_child(box)

	_header = Label.new()
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header.add_theme_font_size_override(&"font_size", 52)
	_header.add_theme_color_override(&"font_color", Color(1, 0.8, 0.35))
	box.add_child(_header)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 14)
	box.add_child(_list)

	_total = Label.new()
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_total.add_theme_font_size_override(&"font_size", 32)
	box.add_child(_total)

	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.custom_minimum_size = Vector2(360, 100)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.add_theme_font_size_override(&"font_size", 34)
	close_button.pressed.connect(close)
	_style(close_button, Color(0.25, 0.3, 0.4))
	box.add_child(close_button)


func _style(button: Button, color: Color) -> void:
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color.lightened(0.1) if state == &"hover" else color
		style.set_corner_radius_all(18)
		button.add_theme_stylebox_override(state, style)
