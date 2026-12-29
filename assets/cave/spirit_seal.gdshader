shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.15, 0.45, 1.0);
uniform vec3 hot : source_color = vec3(0.7, 0.9, 1.0);
uniform float drawn = 0.0;
uniform float burnt = 0.0;
uniform float seed = 0.0;

const float RUNES = 12.0;

float stroke(float away, float thick) {
	return 1.0 - smoothstep(thick, thick + 0.018, away);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 along = b - a;
	return length(p - a - along * clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0));
}

float rune(vec2 p, float id) {
	float ink = stroke(segment(p, vec2(0.0, -0.085), vec2(0.0, 0.085)), 0.011);
	for (int i = 0; i < 3; i++) {
		float pick = hash2(vec2(id, float(i) + floor(seed)));
		float y = float(i - 1) * 0.06;
		float reach = pick < 0.45 ? -0.065 : 0.065;
		if (pick > 0.15) {
			ink = max(ink, stroke(segment(p, vec2(0.0, y), vec2(reach, y + (pick - 0.5) * 0.09)), 0.011));
		}
	}
	return ink;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.x, -p.y) / 6.2831853 + 0.5;
	float ink = stroke(abs(r - 0.88), 0.016);
	ink = max(ink, stroke(abs(r - 0.6), 0.012));
	float spin = turn + TIME * 0.05;
	float cell = floor(spin * RUNES);
	vec2 in_cell = vec2((fract(spin * RUNES) - 0.5) * 6.2831853 * r / RUNES, r - 0.74);
	ink = max(ink, rune(in_cell, mod(cell, RUNES)));
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 2.0943951 + (i > 2 ? 1.0471976 : 0.0) - TIME * 0.2;
		float b = a + 2.0943951;
		ink = max(ink, stroke(segment(p, vec2(sin(a), cos(a)) * 0.6, vec2(sin(b), cos(b)) * 0.6), 0.009));
	}
	ink = max(ink, stroke(abs(r - 0.16), 0.02));
	float shown = smoothstep(0.0, 0.05, drawn * 1.1 - turn);
	float front = r * 0.7 + layered_noise(p * 5.0 + seed) * 0.55;
	float left = front - burnt * 1.45;
	float alive = smoothstep(0.0, 0.02, left);
	float ember = alive * (1.0 - smoothstep(0.02, 0.2, left)) * step(0.001, burnt) * (1.0 - smoothstep(0.86, 0.94, r));
	float haze = (1.0 - smoothstep(0.2, 1.0, r)) * 0.22 * drawn * alive;
	float tip = (1.0 - smoothstep(0.0, 0.12, abs(drawn * 1.1 - turn))) * step(drawn, 0.999);
	vec3 col = mix(color * 1.6, hot * 1.7, clamp(tip + burnt * 1.5, 0.0, 1.0)) * ink * shown * alive;
	ALBEDO = (col + hot * ember * 1.3 + color * haze) * (1.0 - smoothstep(0.92, 1.0, r));
}
