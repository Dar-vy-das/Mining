extends Node2D
## Gameplay scene: wires the terrain, player, camera and HUD together.

@onready var _terrain: Terrain = $Terrain
@onready var _player: Player = $Player
@onready var _camera: Camera2D = $Player/Camera2D
@onready var _depth_label: Label = $HUD/DepthAnchor/DepthLabel


func _ready() -> void:
	_player.terrain = _terrain
	_player.global_position = _terrain.spawn_position()

	var bounds := _terrain.world_bounds()
	_camera.limit_left = int(bounds.position.x)
	_camera.limit_top = int(bounds.position.y)
	_camera.limit_right = int(bounds.end.x)
	_camera.limit_bottom = int(bounds.end.y)
	_camera.reset_smoothing()


func _process(_delta: float) -> void:
	_depth_label.text = "Depth: %d m" % _terrain.depth_at(_player.global_position)
