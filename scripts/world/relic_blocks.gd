class_name RelicBlocks
extends Node2D
## Draws each artifact block in the world as the artifact it holds, the same
## art as the reveal and HUD (ArtifactIcon, framed in its rarity colour, with
## its aura). Plain relics (nothing left to find) keep the terrain tile.
## Sits just above the terrain; the terrain's crack overlay draws on top.

var _terrain: Terrain
var _icons: Dictionary = {}  # Vector2i -> ArtifactIcon


func setup(terrain: Terrain, artifacts: ArtifactManager) -> void:
	_terrain = terrain
	artifacts.block_changed.connect(_on_block_changed)
	artifacts.block_removed.connect(_remove)
	for cell: Vector2i in artifacts.blocks:
		_on_block_changed(cell, artifacts.blocks[cell])


func _process(_delta: float) -> void:
	# Only animate blocks near the screen.
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	view = view.grow(Terrain.BLOCK_SIZE)
	for icon: ArtifactIcon in _icons.values():
		icon.visible = view.intersects(Rect2(icon.global_position, icon.size))


## The icon drawn on the artifact block at cell, or null.
func icon_at(cell: Vector2i) -> ArtifactIcon:
	return _icons.get(cell)


func _on_block_changed(cell: Vector2i, data: ArtifactData) -> void:
	_remove(cell)
	if data == null:
		return
	var icon := ArtifactIcon.new(data, Terrain.BLOCK_SIZE)
	icon.framed = true
	icon.size = Vector2.ONE * Terrain.BLOCK_SIZE
	icon.position = to_local(_terrain.cell_center(cell)) - icon.size / 2.0
	add_child(icon)
	_icons[cell] = icon


func _remove(cell: Vector2i) -> void:
	var icon: ArtifactIcon = _icons.get(cell)
	if icon:
		_icons.erase(cell)
		icon.queue_free()
