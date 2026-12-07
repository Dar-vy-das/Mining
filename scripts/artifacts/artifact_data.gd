class_name ArtifactData
extends RefCounted
## One unique artifact: found at most once per run, its bonus lasts for the
## run. Every artifact has its own drawn look (`form`, see ArtifactIcon).
## The full set is built by Artifacts.all().

enum Rarity { COMMON, RARE, LEGENDARY }
## How the artifact is drawn; each artifact has its own.
enum Form {
	RING, AMULET, CHALICE, EYE, CROWN, SCEPTER, MASK, ORB,
	IDOL, COIN, KEY, HORN, SKULL, GEAR, TOTEM, PRISM, HEART,
}

## Chance weight of each rarity when an artifact is dug up.
const RARITY_WEIGHT := {Rarity.COMMON: 10.0, Rarity.RARE: 3.0, Rarity.LEGENDARY: 1.0}
const RARITY_NAME := {Rarity.COMMON: "COMMON", Rarity.RARE: "RARE", Rarity.LEGENDARY: "LEGENDARY"}
const RARITY_COLOR := {
	Rarity.COMMON: Color(0.85, 0.72, 0.52),
	Rarity.RARE: Color(0.3, 0.85, 1.0),
	Rarity.LEGENDARY: Color(1.0, 0.72, 0.15),
}

var id: StringName
var display_name := ""
var description := ""
var rarity := Rarity.COMMON
var form := Form.RING
## Main colour of the drawing (the item's colour for item artifacts).
var color := Color.WHITE
## Price stat it raises (see Items.value_of) and by how much (0.5 = +50%).
var stat: StringName
var mult := 0.0
## Item whose price it raises, or &"" for ore / crystal / everything.
var item: StringName
## Not dug up before the run has reached this depth (metres).
var min_depth := 0


func _init(p_id: StringName, p_name: String, p_description: String, p_rarity: Rarity, p_form: Form,
		p_color: Color, p_stat: StringName, p_mult: float) -> void:
	id = p_id
	display_name = p_name
	description = p_description
	rarity = p_rarity
	form = p_form
	color = p_color
	stat = p_stat
	mult = p_mult


func rarity_name() -> String:
	return RARITY_NAME[rarity]


func rarity_color() -> Color:
	return RARITY_COLOR[rarity]


## Modifier source of this artifact's bonus in the player's StatBlock.
func source() -> StringName:
	return StringName("artifact_" + id)
