class_name Darkness
extends Node2D
## The underground is dark: one full-view rect over the world (under the
## floating texts and the HUD) shaded by SHADER, darker the deeper the car is
## (DARK_SURFACE -> DARK_DEEP over DARK_DEPTH rows; the sky above ground stays
## lit). Light cuts through it: the car's glow and its headlight cone (ahead,
## or down while drilling down), its exhaust fire, every NPC camp and shop in
## its accent colour, All-Seeing Eyes, relic blocks glimmering gold and the
## worm's red maw (at most MAX_LIGHTS, nearest the car first). Over the top,
## a scorched film grade: grain, the odd scratch, a warm tint in the light.

const MAX_LIGHTS := 32
const DARK_SURFACE := 0.45
const DARK_DEEP := 0.88
const DARK_DEPTH := 50.0
const W := preload("res://scripts/ui/wasteland.gd")
const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform float darkness = 0.7;
uniform vec3 shade : source_color = vec3(0.035, 0.018, 0.012);
uniform int light_count = 0;
uniform vec4 lights[32];
uniform vec4 light_colors[32];
uniform vec2 head_pos;
uniform vec2 head_dir = vec2(1.0, 0.0);
uniform float head_len = 460.0;
uniform float time = 0.0;
varying vec2 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world = VERTEX;
}

void fragment() {
	float light = 0.0;
	vec3 tint = vec3(0.0);
	for (int i = 0; i < 32; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float f = clamp(1.0 - distance(world, l.xy) / l.z, 0.0, 1.0);
		f = f * f * l.w;
		light += f;
		tint += light_colors[i].rgb * f;
	}
	// Headlight: a cone from the car, flickering a touch.
	vec2 to = world - head_pos;
	float dist = length(to) + 0.001;
	float cone = smoothstep(0.80, 0.94, dot(to / dist, head_dir)) * clamp(1.0 - dist / head_len, 0.0, 1.0);
	cone *= 0.92 + 0.08 * sin(time * 31.0);
	light += cone;
	tint += vec3(1.0, 0.86, 0.6) * cone;
	light = clamp(light, 0.0, 1.0);
	// The sky above ground stays bright.
	float under = smoothstep(-160.0, 120.0, world.y);
	float a = darkness * (1.0 - light) * under;
	// Film grade: grain everywhere, now and then a pale scratch.
	float grain = hash(floor(world / 4.0) + floor(time * 14.0)) - 0.5;
	float scratch = step(0.9965, hash(vec2(floor(SCREEN_UV.x * 260.0), floor(time * 9.0))));
	vec3 lit = tint / max(light, 0.001);
	vec3 color = mix(shade, lit, light * 0.6);
	float alpha = max(a, light * 0.13 * under) + grain * 0.06;
	color = mix(color, vec3(0.95, 0.85, 0.65), scratch * 0.5);
	alpha = max(alpha, scratch * 0.18);
	COLOR = vec4(color, clamp(alpha, 0.0, 1.0));
}
"""

var _player: Player
var _terrain: Terrain
var _worm: Worm
var _artifacts: ArtifactManager
var _camps: Callable
var _material: ShaderMaterial
var _time := 0.0
## Dust hanging in the air, shown where the car's light catches it (drawn over the dark).
var _motes: Node2D
const MOTES := 70


## `camps` returns the NpcCamps of an NPC kind (Game._camps).
func setup(player: Player, terrain: Terrain, worm: Worm, artifacts: ArtifactManager, camps: Callable) -> void:
	_player = player
	_terrain = terrain
	_worm = worm
	_artifacts = artifacts
	_camps = camps
	z_index = 4
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	material = _material
	_motes = Node2D.new()
	_motes.z_index = 1
	_motes.z_as_relative = true
	_motes.draw.connect(_draw_motes)
	add_child(_motes)


## How dark it is at `row` (0 at the surface .. DARK_DEEP).
static func darkness_at(row: float) -> float:
	return lerpf(DARK_SURFACE, DARK_DEEP, clampf(row / DARK_DEPTH, 0.0, 1.0))


func _process(delta: float) -> void:
	if _player == null:
		return
	_time += delta
	var row := _player.global_position.y / Terrain.BLOCK_SIZE
	_material.set_shader_parameter(&"darkness", darkness_at(row))
	_material.set_shader_parameter(&"time", _time)
	var visual := _player.get_node("Visual") as CarVisual
	var dir := Vector2.DOWN if visual.drill_down else Vector2(visual.facing, 0.12).normalized()
	_material.set_shader_parameter(&"head_pos", _player.global_position + Vector2(visual.facing * 24.0, -4.0) * (0.0 if visual.drill_down else 1.0))
	_material.set_shader_parameter(&"head_dir", dir)
	var found := _lights()
	found.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0].distance_squared_to(_player.global_position) < b[0].distance_squared_to(_player.global_position))
	var positions := PackedVector4Array()
	var colors := PackedVector4Array()
	positions.resize(MAX_LIGHTS)
	colors.resize(MAX_LIGHTS)
	var count := mini(found.size(), MAX_LIGHTS)
	for i in count:
		var l: Array = found[i]
		var c: Color = l[3]
		positions[i] = Vector4(l[0].x, l[0].y, l[1], l[2])
		colors[i] = Vector4(c.r, c.g, c.b, 1.0)
	_material.set_shader_parameter(&"lights", positions)
	_material.set_shader_parameter(&"light_colors", colors)
	_material.set_shader_parameter(&"light_count", count)
	queue_redraw()
	_motes.queue_redraw()


## Specks of dust drifting through the view: lit (warm) near the car and in
## its headlight, invisible in the dark.
func _draw_motes() -> void:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var car := _player.global_position
	var visual := _player.get_node("Visual") as CarVisual
	var ahead := Vector2.DOWN if visual.drill_down else Vector2(visual.facing, 0.12).normalized()
	for i in MOTES:
		var drift := Vector2(_time * (8.0 + (i % 5) * 4.0), sin(_time * 0.6 + i) * 30.0 + _time * (3.0 + i % 3))
		var p := view.position + Vector2(fposmod(i * 173.3 + drift.x, view.size.x), fposmod(i * 97.7 + drift.y, view.size.y))
		var to := p - car
		var dist := to.length()
		var glow := clampf(1.0 - dist / 200.0, 0.0, 1.0)
		var beam := smoothstep(0.8, 0.94, to.normalized().dot(ahead)) * clampf(1.0 - dist / 460.0, 0.0, 1.0)
		var a := maxf(glow, beam)
		if a > 0.02:
			_motes.draw_circle(p, 1.2 + (i % 3) * 0.7, Color(1.0, 0.88, 0.6, a * 0.7))


## Every light near the view: [position, radius, strength, colour].
func _lights() -> Array:
	var result: Array = []
	var flicker := 0.9 + 0.1 * sin(_time * 17.0) * sin(_time * 5.3)
	var car := _player.global_position
	var visual := _player.get_node("Visual") as CarVisual
	result.append([car, 210.0, 1.0, Color(1.0, 0.8, 0.55)])
	result.append([car + Vector2(-visual.facing * 22.0, -44.0), 120.0 * flicker, 0.7, W.FIRE])  # exhaust fire
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var b := float(Terrain.BLOCK_SIZE)
	var area := view.grow(b * 4.0)
	var from := Terrain.chunk_of(_terrain.cell_at(area.position))
	var to := Terrain.chunk_of(_terrain.cell_at(area.end))
	for cy in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			var chunk := Vector2i(cx, cy)
			if not _terrain.is_chunk_generated(chunk):
				continue
			for kind: StringName in Terrain.NPC_KINDS:
				var npc := _terrain.npc_cell(chunk, kind)
				if npc == Terrain.NO_CELL:
					continue
				var camps: NpcCamps = _camps.call(kind)
				if camps.is_gone(npc) or not camps._shown():
					continue
				result.append([_terrain.cell_center(npc) + Vector2(0, -30), 300.0, 0.95 * flicker, camps._accent()])
			var eye := _terrain.eye_cell(chunk)
			if eye != Terrain.NO_CELL:
				result.append([_terrain.cell_center(eye + Vector2i.UP), 230.0, 0.85, Color(1.0, 0.7, 0.25)])
	for rect: Rect2i in _terrain.shops:
		var at := _terrain.cell_center(rect.position)
		if area.has_point(at):
			result.append([at + Vector2(0, -30), 320.0, 1.0, W.NEON.lerp(W.BLAZE, 0.4)])
	for cell: Vector2i in _artifacts.blocks:
		var at := _terrain.cell_center(cell)
		if area.has_point(at):
			result.append([at, 110.0, 0.6 + 0.2 * sin(_time * 3.0 + cell.x), Color(1.0, 0.82, 0.3)])
	if _worm.active:
		var maw := _worm.head_position()
		if area.grow(b * 4.0).has_point(maw):
			result.append([maw, 340.0, 0.9 * flicker, Color(1.0, 0.2, 0.1)])
	return result


func _draw() -> void:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	draw_rect(view.grow(8.0), Color.WHITE)
