class_name Fx
extends RefCounted
## Tiny placeholder visual effects drawn in code.


## Expanding, fading ring at a world position.
static func burst(parent: Node, at: Vector2, radius: float, color: Color, duration := 0.35) -> void:
	var node := Node2D.new()
	node.z_index = 5
	node.draw.connect(func() -> void:
		node.draw_circle(Vector2.ZERO, radius, Color(color, 0.35))
		node.draw_arc(Vector2.ZERO, radius, 0, TAU, 32, color, 6.0))
	parent.add_child(node)
	node.global_position = at
	node.scale = Vector2.ONE * 0.3
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2.ONE, duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate:a", 0.0, duration)
	tween.chain().tween_callback(node.queue_free)
