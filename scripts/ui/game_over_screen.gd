class_name GameOverScreen
extends CanvasLayer
## Shown when the run ends: reason, stats, the artifacts found and a restart button. Wasteland
## styled: a scorched "RIG WRECKED" banner over a scrap panel.

const W := preload("res://scripts/ui/wasteland.gd")

signal restart_requested
signal menu_requested

var _reason: Label
var _stats: Label
var _relics: HFlowContainer
var _restart: Button
var _menu: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


## `total`: ground artifacts the machine could find (ArtifactManager.for_machine).
func show_result(reason: String, artifacts: Array[ArtifactData], total: int) -> void:
	_reason.text = reason
	var minutes := int(Run.elapsed) / 60
	var seconds := int(Run.elapsed) % 60
	_stats.text = "MAX DEPTH  %d m\nARTIFACTS  %d / %d\nTIME  %d:%02d  ·  %d TICKS\nSCRAP CASH  $%d" % [
		Run.max_depth, artifacts.filter(func(data: ArtifactData) -> bool: return not data.gift).size(),
		total, minutes, seconds, Run.ticks, Run.money_earned]
	for child in _relics.get_children():
		child.queue_free()
	for data in artifacts:
		var icon := ArtifactIcon.new(data, 64.0)
		icon.aura = false
		icon.framed = true
		_relics.add_child(icon)
	_relics.visible = not artifacts.is_empty()
	visible = true
	_restart.disabled = true
	_menu.disabled = true
	await get_tree().create_timer(0.6, true).timeout
	_restart.disabled = false
	_menu.disabled = false


func _build() -> void:
	var box := W.modal(self, 1000.0)

	var title := Label.new()
	title.text = "RIG WRECKED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(W.screen_title(title, W.FIRE))

	_reason = Label.new()
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(W.text(_reason, 36, W.BLAZE))

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", W.card())
	box.add_child(panel)
	_stats = Label.new()
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(W.text(_stats, 32))

	_relics = HFlowContainer.new()
	_relics.alignment = FlowContainer.ALIGNMENT_CENTER
	_relics.add_theme_constant_override(&"h_separation", 8)
	_relics.add_theme_constant_override(&"v_separation", 8)
	box.add_child(_relics)

	_restart = Button.new()
	_restart.text = "RIDE AGAIN"
	W.action(_restart, W.Role.PRIMARY)
	_restart.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(_restart)

	_menu = Button.new()
	_menu.text = "MENU"
	W.action(_menu, W.Role.BACK)
	_menu.pressed.connect(func() -> void: menu_requested.emit())
	box.add_child(_menu)
