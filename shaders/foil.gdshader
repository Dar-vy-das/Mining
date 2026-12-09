shader_type canvas_item;
// Rainbow foil finish of a Miner's gift (ArtifactIcon): a hue sheen sweeping
// across with a bright glint. `scale` keeps the stripes the same size on
// every icon size.
uniform float scale = 0.02;

void fragment() {
	vec3 c = COLOR.rgb;
	float d = (FRAGCOORD.x + FRAGCOORD.y) * scale - TIME * 0.6;
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (d + vec3(0.0, 0.33, 0.67)));
	c = mix(c, c * 0.45 + rainbow * 0.75, 0.5);
	float glint = pow(max(0.0, sin(d * 3.14159)), 24.0);
	COLOR.rgb = c + glint * 0.4;
}
