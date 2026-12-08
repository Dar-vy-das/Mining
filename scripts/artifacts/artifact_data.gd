class_name ArtifactData
extends RefCounted
## One unique artifact: found at most once per run, its bonus lasts for the
## run. Every artifact has its own drawn look (`form`, see ArtifactIcon).
## The full set is built by Artifacts.all().

enum Rarity { COMMON, RARE, LEGENDARY }
## How the artifact is drawn; each artifact has its own.
enum Form {
	SPARK_PLUG, HOOD_ORNAMENT, GAS_MASK, GOGGLES, STEERING_WHEEL, PISTON, SAW_BLADE, HUBCAP,
	BURNING_SKULL, WIRE_CROWN, FLAIL, LIGHTER, SPIKED_HELMET, TURBO, JUNK_TOTEM, FUEL_CAN, BLOWER,
	TWIN_TANKS, GOLDEN_NOZZLE, GRAVEDIGGER_SHOVEL, ROCK_CRUSHER, LUCKY_DICE, IDOL_SCALE,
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
var form := Form.SPARK_PLUG
## Main colour of the drawing (the item's colour for item artifacts).
var color := Color.WHITE
## Player stat it changes: `mult` adds a percentage (0.5 = +50%), `add` a flat amount.
var stat: StringName
var mult := 0.0
var add := 0.0
## Item whose price it raises, or &"" for ore / crystal / everything.
var item: StringName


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
