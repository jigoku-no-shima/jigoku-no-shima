shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.5, 1.0, 0.3);
uniform vec3 hot : source_color = vec3(0.9, 1.0, 0.72);
uniform float shown = 0.0;
uniform float strength = 0.0;

const float RUNES = 12.0;
const float BAND = 0.7;

float stroke(vec2 p, vec2 a, vec2 b) {
	vec2 line = b - a;
	return length(p - a - line * clamp(dot(p - a, line) / dot(line, line), 0.0, 1.0));
}

vec2 grid(float pick) {
	float cell = floor(pick * 8.99);
	return vec2((mod(cell, 3.0) - 1.0) * 0.055, (floor(cell / 3.0) - 1.0) * 0.08);
}

float rune(vec2 p, float id) {
	float gap = stroke(p, vec2(0.0, -0.08), vec2(0.0, 0.08));
	for (int i = 0; i < 3; i++) {
		vec2 from = grid(hash2(vec2(id, float(i) * 2.0 + 3.0)));
		vec2 to = grid(hash2(vec2(id, float(i) * 2.0 + 4.0)));
		if (distance(from, to) > 0.01) {
			gap = min(gap, stroke(p, from, to));
		}
	}
	return gap;
}

float glow_line(float gap, float width) {
	return 1.0 - smoothstep(width * 0.5, width, gap) + 0.3 * exp(-gap * 26.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float turn = atan(p.x, -p.y) / TAU + 0.5;
	float drawn = smoothstep(0.0, 0.06, shown * 1.06 - turn);
	float rings = glow_line(abs(d - 0.88), 0.012) + glow_line(abs(d - 0.53), 0.01) * 0.8;
	float slot = fract(turn + TIME * 0.02) * RUNES;
	float id = floor(slot);
	vec2 local = vec2((fract(slot) - 0.5) * TAU * BAND / RUNES, d - BAND);
	float runes = glow_line(rune(local, id), 0.013) * smoothstep(0.02, 0.05, 0.17 - abs(d - BAND));
	float tick = abs(fract((turn - TIME * 0.05) * 36.0) - 0.5) * TAU * 0.46 / 36.0;
	float ticks = (1.0 - smoothstep(0.004, 0.01, tick)) * (1.0 - smoothstep(0.02, 0.03, abs(d - 0.46)));
	float line = (rings + runes + ticks * 0.7) * drawn;
	float mist = 0.12 * (1.0 - smoothstep(0.0, 0.88, d)) * shown;
	float edge = 1.0 - smoothstep(0.92, 1.0, d);
	ALBEDO = mix(color, hot, clamp(line - 0.3, 0.0, 1.0)) * (line + mist) * edge * strength;
}
