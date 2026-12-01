class_name SkillData
extends Resource
## Definition of a skill. Every SkillData in res://data/skills/ is loaded
## automatically. The behaviour lives in `effect`, a script extending Skill
## (basic skills use stat_bonus.gd with `stat_modifiers`).

enum Rarity { COMMON, RARE, EPIC }
## ARTIFACT: economic (income) skills offered when an artifact is dug up. More pools can be added later.
enum Pool { ARTIFACT }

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
## 0 = no limit.
@export var max_level := 1
## Not offered before the run has reached this depth (metres).
@export var min_depth := 0
@export var pool := Pool.ARTIFACT
## For stat_bonus.gd: applied once per level. Each: {"stat": StringName, "add": float, "mult": float}.
@export var stat_modifiers: Array[Dictionary] = []
## Script extending Skill that implements the effect.
@export var effect: Script
@export var tags: PackedStringArray = []
## Machine ids that can get this skill (empty = all machines).
@export var machines: PackedStringArray = []


func is_maxed(level: int) -> bool:
	return max_level > 0 and level >= max_level


func weight() -> float:
	return RARITY_WEIGHT[rarity]
