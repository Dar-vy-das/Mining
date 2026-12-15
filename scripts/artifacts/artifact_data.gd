class_name ArtifactData
extends RefCounted
## One unique artifact: found at most once per run, its bonus lasts for the
## run. Every artifact has its own drawn look (`form`, see ArtifactIcon).
## The full set is built by Artifacts.all().

enum Rarity { COMMON, RARE, LEGENDARY }
## How the artifact is drawn; each artifact has its own.
enum Form {
	SPARK_PLUG, HOOD_ORNAMENT, GAS_MASK, GOGGLES, STEERING_WHEEL, PISTON, SAW_BLADE, HUBCAP,
	BURNING_SKULL, WIRE_CROWN, FLAIL, LIGHTER, SPIKED_HELMET, TURBO, JUNK_TOTEM, CRYSTAL_JAR, BLOWER,
	TWIN_TANKS, GOLDEN_NOZZLE, GRAVEDIGGER_SHOVEL, ROCK_CRUSHER, LUCKY_DICE, IDOL_SCALE,
	MINERS_LAMP, CUTTERS_LOUPE, LODE_MAP, CANARY_CAGE, GAS_CARD, WARRANTY, MINERS_BELL, LOYALTY_CARD,
	HAGGLERS_HORN, CARGO_COMPACTOR, EMERGENCY_KIT, WELDING_TORCH, SCRAP_SATCHEL, CRASH_HELMET,
	RAFFLE_TICKET, RESTOCK_TOKEN, TIP_JAR, RIGGED_WHEEL, XRAY_GOGGLES, MINERS_PICK, ALL_SEEING_EYE,
	PHOENIX_FEATHER, TWIN_GIFT, GOLD_PAN, COAL_STOKER, TWIN_NUGGET, GOLD_HOPPER, GOLD_RESERVE,
	MIDAS_TOUCH, CARBURETOR, ENCORE_HORN, ECHO_IDOL, STETHOSCOPE, LOOT_SACK,
}
## Foil finish of a Miner's gift (Artifacts.miner_offer): RAINBOW makes the
## bonus +25%.
enum Foil { NONE, RAINBOW }
const FOIL_BONUS := {Foil.NONE: 0.0, Foil.RAINBOW: 0.25}
const FOIL_NAME := {Foil.NONE: "", Foil.RAINBOW: "RAINBOW FOIL"}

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
## A Miner's gift: never in the ground, can be owned any number of times
## (each copy has its own `serial`), and may be foiled.
var gift := false
var serial := 0
var foil := Foil.NONE
## A shop part that must be fitted before this artifact can turn up (&"": none).
var requires: StringName
## Only turns up while driving this machine (MachineData.id); &"": any machine.
var machine: StringName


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
	return StringName("artifact_%s_%d" % [id, serial]) if gift else StringName("artifact_" + id)


func is_foil() -> bool:
	return foil != Foil.NONE


func foil_name() -> String:
	return FOIL_NAME[foil]
