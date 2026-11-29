extends Node2D
## Entry scene for Mining.

@onready var _safe_area: SafeArea = $HUD/SafeArea
@onready var _orientation_label: Label = $HUD/SafeArea/OrientationLabel


func _ready() -> void:
	_safe_area.orientation_changed.connect(_on_orientation_changed)
	_on_orientation_changed(Device.is_portrait(get_viewport()))
	Events.subscribe(&"game_started", _on_game_started)
	Events.publish(&"game_started")


func _on_orientation_changed(is_portrait: bool) -> void:
	_orientation_label.text = "Portrait" if is_portrait else "Landscape"


func _on_game_started() -> void:
	print("Mining started (%s)" % _orientation_label.text)
