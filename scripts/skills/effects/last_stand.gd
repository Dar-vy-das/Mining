extends Skill
## Once per run: when hull drops below 25% (even from a fatal hit), repair to
## 50% and dig instantly for 5 seconds.

const THRESHOLD := 0.25
const BUFF_TIME := 5.0

var _used := false


func _ready() -> void:
	Events.subscribe(&"player_damaged", _on_damaged)


func _on_damaged(payload: Dictionary) -> void:
	if _used or payload.hull > payload.max_hull * THRESHOLD:
		return
	_used = true
	player.heal(payload.max_hull * 0.5 - payload.hull)
	var buff := StringName(String(source()) + "_buff")
	player.stats.add_modifier(&"drill_power", 100.0, 0.0, buff)
	Fx.burst(player.get_parent(), player.global_position, 160.0, Color(1, 0.3, 0.3), 0.6)
	await get_tree().create_timer(BUFF_TIME, false).timeout
	player.stats.remove_source(buff)
