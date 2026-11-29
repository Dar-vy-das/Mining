class_name Skill
extends Node
## Base class for skill effects. One instance per owned skill, added under the
## SkillManager. Override `_on_level` (called with 1, 2, 3... as it is picked
## again) and subscribe to Events in `_ready` for triggered effects.

var data: SkillData
var level := 0
var player: Player
var terrain: Terrain
var collapse: Collapse


func apply_level(new_level: int) -> void:
	level = new_level
	_on_level(level)


func _on_level(_level: int) -> void:
	pass


## Modifier source unique to this skill, for StatBlock.add_modifier/remove_source.
func source() -> StringName:
	return data.id
