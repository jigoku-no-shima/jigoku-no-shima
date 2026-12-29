shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float clock = 0.0;
uniform float strength = 1.0;
uniform float thick = 0.017;

void vertex() {
	vec3 to_eye = CAMERA_POSITION_WORLD - VERTEX;
	vec3 side = normalize(cross(NORMAL, to_eye) + vec3(0.00001));
	float wide = min(length(to_eye) * thick, 7.0) * smoothstep(0.0, 0.05, UV.y + 0.02) * pow(1.0 - UV.y, 0.55);
	VERTEX += side * UV.x * wide;
}

void fragment() {
	float age = UV.y;
	float wave = (noise(vec2(UV2.x * 5.0, 3.0)) - 0.5) * 0.7 * age;
	float x = abs(UV.x + wave);
	float torn = noise(vec2(UV2.x * 16.0, UV.x * 2.0 + clock * 1.5)) * 0.6 + noise(vec2(UV2.x * 41.0, UV.x * 4.0 - clock * 2.0)) * 0.4;
	float heat = (1.0 - x * 1.15) * (1.15 - age * 0.85) - (torn - 0.3) * (0.25 + age * 1.1);
	float rim = 1.0 - smoothstep(0.75, 1.0, abs(UV.x));
	float cover = smoothstep(0.04, 0.16, heat) * rim * (1.0 - age * age);
	float veil = (1.0 - UV.x * UV.x) * rim * pow(1.0 - age, 1.5) * 0.35;
	ALBEDO = (spirit_fire(clamp(heat, 0.0, 0.92)) * cover + fringe * veil * (1.0 - cover)) * strength;
	ALPHA = cover * 0.85 * strength;
}
