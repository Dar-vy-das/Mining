class_name Fx
extends RefCounted
## Tiny placeholder visual effects drawn in code.


## Text that floats up and fades out at a world position.
static func float_text(parent: Node, at: Vector2, text: String, color := Color.WHITE, size := 30) -> void:
	var label := Label.new()
	label.text = text
	label.z_index = 6
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 8)
	parent.add_child(label)
	label.global_position = at - Vector2(120, 40)
	label.size = Vector2(240, 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position:y", label.global_position.y - 70.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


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
