class_name BiomeData
extends Resource
## A depth layer of the mine. Terrain loads every BiomeData in res://data/biomes/
## and uses the one with the greatest start_depth <= current depth.

@export var display_name := ""
## First row (metres below the surface) of this layer.
@export var start_depth := 0
## Terrain.Block value -> relative weight for solid cells.
@export var block_weights: Dictionary = {}
## Cells where cave noise exceeds this are left empty (1.0 = no caves).
@export_range(0.0, 1.0) var cave_threshold := 1.0
@export var background_color := Color(0.16, 0.11, 0.08)
