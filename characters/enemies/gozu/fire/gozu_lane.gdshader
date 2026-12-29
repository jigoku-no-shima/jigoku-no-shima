shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 soot : source_color = vec3(0.09, 0.06, 0.055);
uniform vec3 ember : source_color = vec3(0.85, 0.16, 0.03);
uniform vec3 hot : source_color = vec3(1.0, 0.6, 0.2);
uniform float front = 0.0;
uniform float ages[64];
uniform float wide = 0.66;
uniform float nearer = 0.04;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= max(1.0 - nearer / length(seen), 0.5);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	float at = clamp(UV.y / 0.2 - 0.5, 0.0, 62.999);
	int i = int(at);
	float age = mix(ages[i], ages[i + 1], fract(at));
	float big = noise2(spot.xz * 1.9);
	float mid = noise2(spot.xz * 5.3 + 11.0);
	float small = noise2(spot.xz * 13.0 + 5.0);
	float ragged = (big - 0.5) * 0.3 + (mid - 0.5) * 0.22;
	float ends = max(max(0.45 - UV.y, UV.y - front + 0.35), 0.0);
	float out_there = length(vec2(UV.x, ends * 1.4)) / wide + ragged;
	float burnt = 1.0 - smoothstep(0.78, 1.04, out_there);
	float going = smoothstep(5.0, 9.6, age + (mid - 0.5) * 3.0);
	float cover = burnt * (0.74 + 0.2 * mid) * (1.0 - going);
	float cooling = exp(-max(age - 2.4, 0.0) * 0.75) * smoothstep(0.0, 0.1, age);
	float deep = 1.0 - smoothstep(0.2, 0.95, out_there);
	float coals = big * 0.45 + mid * 0.35 + small * 0.2;
	float left = smoothstep(0.86 - 0.5 * cooling, 1.02 - 0.42 * cooling, coals + 0.22 * deep);
	float breath = 0.85 + 0.15 * sin(TIME * 2.3 + big * 25.0);
	float glow = burnt * left * smoothstep(0.02, 0.5, cooling) * breath * (0.35 + 0.65 * small);
	ALBEDO = soot * cover + mix(ember, hot, smoothstep(0.5, 0.95, glow * cooling)) * glow * 0.85;
	ALPHA = cover;
}
