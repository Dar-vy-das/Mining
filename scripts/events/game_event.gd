class_name GameEvent
extends Area2D
## Base class for interactable event objects placed in event rooms.
## Override prompt(), interact() and _draw_icon(). Call finish() once used up.

signal player_entered(event: GameEvent)
signal player_exited(event: GameEvent)

const SIZE := Vector2(80, 80)

var data: EventData
var cell: Vector2i
var used := false
# Context, set by the EventDirector before adding to the tree.
var player: Player
var terrain: Terrain
var skills: SkillManager
var dialog: EventDialog
var choices: LevelUpScreen


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE
	shape.shape = rect
	add_child(shape)
	body_entered.connect(func(body: Node) -> void:
		if body is Player:
			player_entered.emit(self))
	body_exited.connect(func(body: Node) -> void:
		if body is Player:
			player_exited.emit(self))


## Text on the interact button.
func prompt() -> String:
	return "USE"


func can_interact() -> bool:
	return not used


func interact() -> void:
	pass


## Marks the event as used up (greys it out, hides the prompt).
func finish() -> void:
	used = true
	modulate = Color(0.5, 0.5, 0.5, 0.8)
	player_exited.emit(self)


## Offers interactive (event-pool) skills. If the machine can't learn any more,
## pays money instead.
func offer_skills(title: String, subtitle: String, min_rarity := SkillData.Rarity.COMMON) -> void:
	var offer := skills.offer(3, SkillData.Pool.EVENT, min_rarity)
	if offer.is_empty():
		offer = skills.offer(3, SkillData.Pool.EVENT)
	if offer.is_empty():
		var bonus := price(200)
		Run.add_money(bonus)
		dialog.open(title.capitalize(), "Your machine can't learn anything more.\n+$%d instead." % bonus, [{"text": "OK"}])
		return
	choices.open_offer(title, subtitle, offer)


## Price helper: a flat base plus 10 for every 100 m of depth.
func price(base: float) -> int:
	return roundi(base) + 10 * int(Run.depth / 100.0)


func _draw() -> void:
	_draw_icon()
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(-120, -52), data.display_name if data else "", HORIZONTAL_ALIGNMENT_CENTER, 240, 22, 6, Color.BLACK)
	draw_string(font, Vector2(-120, -52), data.display_name if data else "", HORIZONTAL_ALIGNMENT_CENTER, 240, 22, Color(1, 0.95, 0.8))


## Placeholder art, centred on the origin (bottom at y = 40).
func _draw_icon() -> void:
	draw_rect(Rect2(-30, -30, 60, 70), Color(0.6, 0.6, 0.6))
