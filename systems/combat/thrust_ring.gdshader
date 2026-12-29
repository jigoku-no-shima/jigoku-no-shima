shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(0.75, 0.85, 0.95, 0.6);
uniform float glow = 1.0;
uniform float age = 0.0;
uniform int seed = 0;

const float TURN = 6.2831853;

float hash(int cell) {
	uint n = uint(cell + seed * 31 + 4096) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n) / 4294967295.0;
}

float around(float angle, int cells) {
	float at = angle * float(cells);
	int cell = int(floor(at));
	return mix(hash(cell % cells + cells * 7), hash((cell + 1) % cells + cells * 7), smoothstep(0.0, 1.0, fract(at)));
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float angle = atan(at.y, at.x) / TURN + 0.5;
	float rough = around(angle, 7) * 0.6 + around(angle, 19) * 0.4;
	float open = 1.0 - pow(1.0 - age, 3.0);

	float front = 0.3 + 0.5 * open;
	float ring = 0.2 * (1.0 - 0.7 * age) * (rough * 1.5 - 0.3) - abs(far - front + 0.08 * rough);

	float cell = floor(angle * 11.0);
	float off = abs(fract(angle * 11.0) - 0.5) * far;
	float start = front + 0.03;
	float length_out = (0.12 + 0.2 * hash(int(cell) + 40)) * (1.0 - age * 0.5);
	float part = clamp((far - start) / length_out, 0.0, 1.0);
	float streak = 0.08 * (1.0 - age) * (1.0 - part) * step(start, far) * step(0.35, hash(int(cell) + 80)) - off * 0.75;

	float ink = max(ring, streak);
	float edge = max(fwidth(ink), 0.006);
	float bright = smoothstep(0.03, 0.03 + edge * 2.0, ink);
	ALBEDO = mix(tint.rgb, core.rgb, bright) * glow;
	ALPHA = smoothstep(0.0, edge, ink) * mix(tint.a, core.a, bright) * (1.0 - smoothstep(0.35, 1.0, age)) * (1.0 - smoothstep(0.96, 1.0, far));
}
