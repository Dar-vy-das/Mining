class_name EventData
extends Resource
## Definition of an event room. Every EventData in res://data/events/ can be
## placed by the EventDirector. Behaviour lives in `effect` (extends GameEvent).

@export var id: StringName
@export var display_name := ""
## Script extending GameEvent.
@export var effect: Script
@export var weight := 1.0
## Only placed at or below this depth (metres).
@export var min_depth := 0
## Only placed above this depth (-1 = no limit).
@export var max_depth := -1
## Interior size of the room in blocks.
@export var room_size := Vector2i(5, 2)


func fits_depth(depth: int) -> bool:
	return depth >= min_depth and (max_depth < 0 or depth < max_depth)
