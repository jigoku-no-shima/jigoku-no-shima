shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float age = 0.0;
uniform int seed = 0;

float hash(int cell) {
	uint n = uint(cell + seed * 31 + 4096) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n) / 4294967295.0;
}

float blade(vec2 at, float reach, float width) {
	float along = abs(at.x) / reach;
	return width * max(1.0 - along, 0.0) * max(1.0 - along, 0.0) - abs(at.y);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float open = 1.0 - pow(1.0 - min(age * 2.5, 1.0), 3.0);
	float thin = 1.0 - smoothstep(0.25, 1.0, age);
	float ink = blade(at, 0.95 * open, 0.26 * thin);
	for (int i = 0; i < 5; i++) {
		float turn = (float(i) + 0.3 + 0.5 * hash(i)) * 0.628;
		vec2 spun = vec2(cos(turn) * at.x + sin(turn) * at.y, cos(turn) * at.y - sin(turn) * at.x);
		ink = max(ink, blade(spun, (0.35 + 0.4 * hash(i + 9)) * open, 0.13 * thin));
	}
	float edge = max(fwidth(ink), 0.004);
	float bright = smoothstep(0.035, 0.035 + edge * 2.0, ink);
	ALBEDO = mix(tint.rgb, vec3(1.0), bright) * 1.6;
	ALPHA = smoothstep(0.0, edge, ink) * (1.0 - smoothstep(0.7, 1.0, age));
}
