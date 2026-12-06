shader_type canvas_item;
// Darkness beyond the car's vision (see darkness.gd): clear inside a circle
// around the car, fading smoothly to dark at its edge. Nothing is remembered.

uniform vec2 eye;                 // car position, world px
uniform float radius;             // vision radius, px
uniform float edge;               // fade width at the vision edge, px
uniform float darkness;           // darkness outside vision (0-1)
uniform vec3 dark_color : source_color;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR = vec4(dark_color, darkness * smoothstep(radius - edge, radius, distance(world, eye)));
}
