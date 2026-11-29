extends GameEvent
## Abandoned drilling rig. Pay crystals to repair it and it bores a wide shaft
## straight down, digging (and collecting) everything in its path.

const SHAFT_ROWS := 20
const ROW_TIME := 0.12

var _boring := false
var _row := 0
var _timer := 0.0
var _head_offset := 0.0


func prompt() -> String:
	return "REPAIR"


func interact() -> void:
	var cost := price(8)
	dialog.open("Abandoned Driller", "A rusty drilling rig. With some crystals it could\nbore a shaft %d m straight down.\nYou have %d crystals." % [SHAFT_ROWS, Run.crystals], [
		{"text": "Repair  —  %d" % cost, "enabled": Run.crystals >= cost, "callback": _repair.bind(cost)},
		{"text": "Leave"},
	])


func _repair(cost: int) -> void:
	if not Run.spend_crystals(cost):
		return
	finish()
	modulate = Color.WHITE
	_boring = true
	_row = cell.y + 1


func _physics_process(delta: float) -> void:
	if not _boring:
		return
	_timer += delta
	while _timer >= ROW_TIME and _boring:
		_timer -= ROW_TIME
		terrain.ensure_generated(_row + 4)
		for dx in [-1, 0, 1]:
			var target := Vector2i(cell.x + dx, _row)
			if terrain.is_diggable(target):
				terrain.remove_block(target, &"skill", Vector2i.DOWN)
		_head_offset = (_row - cell.y) * Terrain.BLOCK_SIZE
		queue_redraw()
		_row += 1
		if _row > cell.y + SHAFT_ROWS:
			_boring = false
			_head_offset = 0.0
			modulate = Color(0.5, 0.5, 0.5, 0.8)
			queue_redraw()


func _draw_icon() -> void:
	draw_rect(Rect2(-36, -20, 72, 44), Color(0.55, 0.4, 0.25))
	draw_rect(Rect2(-20, -40, 30, 20), Color(0.4, 0.3, 0.2))
	draw_circle(Vector2(-22, 30), 10, Color(0.15, 0.15, 0.15))
	draw_circle(Vector2(22, 30), 10, Color(0.15, 0.15, 0.15))
	var tip := Vector2(0, 50 + _head_offset)
	if _boring:
		draw_line(Vector2(0, 24), tip - Vector2(0, 20), Color(0.3, 0.3, 0.3), 8.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-14, -22), tip + Vector2(14, -22), tip]), Color(0.7, 0.72, 0.76))
