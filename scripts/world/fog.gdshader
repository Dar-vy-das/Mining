shader_type canvas_item;
// Fog of war (see fog.gd). Per pixel: a smooth circle of vision around the
// car, and outside it dark (never seen) or dimmed (seen before). The seen map
// has Fog.SUB texels per cell, linearly filtered so its edges blend softly.

uniform vec2 eye;                 // car position, world px
uniform float radius;             // vision radius, px
uniform float edge;               // fade width at the vision edge, px
uniform float unseen_dark;        // darkness of ground never seen
uniform float seen_dark;          // darkness of ground seen before
uniform vec3 fog_color : source_color;
uniform sampler2D seen_map : filter_linear;
uniform vec2 map_origin;          // world px of the map's top-left texel corner
uniform vec2 map_texels;          // map size in texels
uniform float texel_size;         // world px per texel

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float outside = smoothstep(radius - edge, radius, distance(world, eye));
	float seen = texture(seen_map, (world - map_origin) / (texel_size * map_texels)).r;
	COLOR = vec4(fog_color, mix(unseen_dark, seen_dark, seen) * outside);
}
