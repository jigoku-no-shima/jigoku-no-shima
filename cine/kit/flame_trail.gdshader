shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float clock = 0.0;
uniform float strength = 1.0;

varying float run;

void vertex() {
	vec3 at = VERTEX;
	vec3 side = normalize(cross(NORMAL, CAMERA_POSITION_WORLD - at) + vec3(0.00001));
	run = UV2.y;
	VERTEX = at + side * UV.x * UV2.x;
}

void fragment() {
	float age = UV.y;
	float n = noise(vec2(run * 0.8 + clock * 0.6, UV.x * 2.4 + clock * 1.3)) * 0.6 + noise(vec2(run * 2.2 - clock * 0.9, UV.x * 5.0 - clock * 2.0)) * 0.4;
	float bend = (noise(vec2(run * 0.9, clock * 1.1)) - 0.5) * 0.7 * age;
	float f = 1.0 - abs(UV.x + bend) * mix(1.15, 1.9, age) - age * 0.95 + (n - 0.5) * mix(1.1, 3.2, age);
	float outer = smoothstep(0.02, 0.12, f);
	float middle = smoothstep(0.5, 0.58, f);
	float rim = 1.0 - smoothstep(0.7, 1.0, abs(UV.x));
	vec3 glow = fringe * rim * pow(1.0 - age, 2.0) * (1.0 - UV.x * UV.x) * 0.5;
	float seen = rim * strength * smoothstep(0.0, 0.06, age);
	float cover = outer * pow(1.0 - age, 1.4) * 0.8;
	ALBEDO = (spirit_fire(outer * 0.36 + middle * 0.3) * cover + glow * (1.0 - cover)) * seen;
	ALPHA = cover * seen;
}
