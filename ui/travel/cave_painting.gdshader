shader_type canvas_item;

#include "res://ui/travel/spirit_fire.gdshaderinc"
#include "res://ui/travel/burn_open.gdshaderinc"

uniform vec2 size = vec2(580.0, 410.0);
uniform vec2 here;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float dim = 0.92;
uniform sampler2D spots : filter_linear;
uniform float seen[24];
uniform float known[24];
uniform vec3 spirit : source_color = vec3(0.41, 0.82, 0.92);
uniform vec3 dark : source_color = vec3(0.04, 0.055, 0.072);
uniform vec3 mist : source_color = vec3(0.1, 0.13, 0.155);

const float FAR = 420.0;
const vec2 SHEETS = vec2(4.0, 2.0);

varying float fade;

void vertex() {
	fade = COLOR.a;
}

float wisps(vec2 p, float drift) {
	vec2 at = p * vec2(0.013, 0.024) + vec2(drift, 20.0);
	float sum = 0.0;
	float share = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += share * noise(at);
		at = vec2(at.x * 0.8 - at.y * 0.6, at.x * 0.6 + at.y * 0.8) * 2.03 + vec2(drift * 0.6 + 20.0, 9.0);
		share *= 0.5;
	}
	return sum / 0.9375;
}

float inked(float share, float rough) {
	return smoothstep(0.12, 0.88, share + rough * 4.0 * share * (1.0 - share));
}

void fragment() {
	vec2 p = UV * size;
	vec4 paint = texture(TEXTURE, UV);
	float old_share = 0.0;
	float share = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 part = texture(spots, (UV + vec2(float(i % 4), float(i / 4))) / SHEETS).rgb;
		old_share += dot(part, vec3(seen[i * 3], seen[i * 3 + 1], seen[i * 3 + 2]));
		share += dot(part, vec3(known[i * 3], known[i * 3 + 1], known[i * 3 + 2]));
	}
	float rough = (noise(p * vec2(0.09, 0.13)) - 0.5) * 0.7 + (noise(p * vec2(0.5, 0.32) + 30.0) - 0.5) * 0.12;
	float old_part = inked(old_share, rough);
	float fresh = inked(share, rough);
	float burnt = burn * 1.25 - distance(p, here) / FAR - noise(p * 0.08) * 0.12;
	float new_part = clamp(fresh - old_part, 0.0, 1.0);
	float shown = old_part + new_part * smoothstep(-0.015, 0.015, burnt) * step(0.0001, burn);
	float heat = new_part * (1.0 - smoothstep(0.0, 0.07, abs(burnt))) * step(0.0001, burn);
	float near = clamp(1.0 - distance(p, here) / 80.0, 0.0, 1.0);
	near *= near * (3.0 - 2.0 * near);
	vec3 color = paint.rgb * (dim + near * 0.22) + paint.rgb * spirit * near * 0.3;
	float wisp = wisps(p, TIME * 0.03);
	vec3 cover = mix(dark, mist, smoothstep(0.36, 0.74, wisp));
	color = mix(cover, color, shown * paint.a);
	color += spirit_fire(heat * paint.a * (0.55 + 0.45 * noise(p * vec2(0.09, 0.06) + vec2(0.0, TIME * 3.0))));
	vec2 rim = min(p, size - p);
	float border = min(rim.x, rim.y) - noise(p * 0.05) * 16.0 - noise(p * 0.2) * 7.0;
	float edge;
	float unrolled = opened(p, size * 0.5, size, edge);
	COLOR = vec4(color + spirit_fire(edge), max(smoothstep(0.0, 14.0, border) * unrolled, smoothstep(0.0, 0.5, edge) * smoothstep(0.0, 14.0, border)) * fade);
}
