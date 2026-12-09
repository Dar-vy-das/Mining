shader_type canvas_item;
// Foil finish of a Miner's gift (ArtifactIcon): 1 = RAINBOW, a hue sheen
// sweeping across; 2 = COLD, everything turned to frosty silver with a bright
// glint. `scale` keeps the stripes the same size on every icon size.
uniform int mode = 1;
uniform float scale = 0.02;

void fragment() {
	vec3 c = COLOR.rgb;
	float d = (FRAGCOORD.x + FRAGCOORD.y) * scale - TIME * 0.6;
	if (mode == 1) {
		vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (d + vec3(0.0, 0.33, 0.67)));
		c = mix(c, c * 0.45 + rainbow * 0.75, 0.5);
	} else {
		float g = dot(c, vec3(0.299, 0.587, 0.114));
		c = vec3(g) * vec3(0.92, 0.98, 1.08) + vec3(0.14, 0.15, 0.17);
	}
	float glint = pow(max(0.0, sin(d * 3.14159)), 24.0);
	COLOR.rgb = c + glint * (mode == 2 ? 0.6 : 0.4);
}
