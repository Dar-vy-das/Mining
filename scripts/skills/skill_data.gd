class_name SkillData
extends Resource
## Definition of a level-up skill. Every SkillData in res://data/skills/ is in
## the pool automatically. The behaviour lives in `effect`, a script extending Skill.

enum Rarity { COMMON, RARE, EPIC }

const RARITY_WEIGHT := {Rarity.COMMON: 10.0, Rarity.RARE: 5.0, Rarity.EPIC: 2.0}
const RARITY_NAME := {Rarity.COMMON: "Common", Rarity.RARE: "Rare", Rarity.EPIC: "Epic"}
const RARITY_COLOR := {
	Rarity.COMMON: Color(0.35, 0.45, 0.55),
	Rarity.RARE: Color(0.2, 0.45, 0.9),
	Rarity.EPIC: Color(0.6, 0.25, 0.85),
}

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var rarity := Rarity.COMMON
@export var max_level := 1
## Script extending Skill that implements the effect.
@export var effect: Script
@export var tags: PackedStringArray = []
## Machine ids that can get this skill (empty = all machines).
@export var machines: PackedStringArray = []


func weight() -> float:
	return RARITY_WEIGHT[rarity]
