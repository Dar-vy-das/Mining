class_name Darkness
extends Node2D
## Limited visibility: the car sees `vision` blocks around it (player stat;
## Headlights in the shop add more). Everything further away is dark, and
## nothing is remembered: ground you leave goes dark again.
##
## Drawn by darkness.gdshader as one rect over the camera's view; the vision
## circle is computed per pixel and fades out over EDGE blocks.

const SHADER := preload("res://scripts/world/darkness.gdshader")
## Darkness outside vision (0 = clear, 1 = black).
const DARK := 0.95
## Blocks over which vision fades out at its edge.
const EDGE := 1.5
const COLOR := Color(0.03, 0.02, 0.015)

## False lifts the darkness (cheat).
var enabled := true:
	set(value):
		enabled = value
		visible = value

var _player: Player
var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = SHADER
	material = _material
	_material.set_shader_parameter(&"darkness", DARK)
	_material.set_shader_parameter(&"dark_color", COLOR)


func setup(player: Player) -> void:
	_player = player
	refresh()


## Vision radius in blocks.
func vision() -> float:
	return _player.stats.get_value(&"vision") if _player else 0.0


## Darkness (0 = clear, 1 = black) at a world point, as the shader draws it.
func darkness_at(world_pos: Vector2) -> float:
	var dist := world_pos.distance_to(_player.global_position) / Terrain.BLOCK_SIZE
	var r := vision()
	return DARK * smoothstep(r - EDGE, r, dist)


func _process(_delta: float) -> void:
	refresh()


## Follows the car now (called every frame; the game also calls it once when
## the run starts, so the very first frame is already dark).
func refresh() -> void:
	if _player == null or not enabled:
		return
	_material.set_shader_parameter(&"eye", _player.global_position)
	_material.set_shader_parameter(&"radius", vision() * Terrain.BLOCK_SIZE)
	_material.set_shader_parameter(&"edge", EDGE * Terrain.BLOCK_SIZE)
	queue_redraw()


func _draw() -> void:
	if _player == null or not enabled:
		return
	# Cover the camera's view.
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	draw_rect(Rect2(to_local(view.position), view.size).grow(Terrain.BLOCK_SIZE), Color.WHITE)
