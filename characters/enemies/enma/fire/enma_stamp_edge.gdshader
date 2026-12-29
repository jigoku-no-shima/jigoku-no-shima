shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 hot : source_color = vec3(1.0, 0.66, 0.24);
uniform vec3 warm : source_color = vec3(1.0, 0.2, 0.03);
uniform float strength = 1.0;
uniform vec3 middle = vec3(0.0, 0.0, -0.285);
uniform vec3 half_size = vec3(0.2, 0.2, 0.175);

varying vec3 place;

void vertex() {
	place = VERTEX;
	VERTEX += NORMAL * 0.003;
}

void fragment() {
	vec3 off = abs(half_size - abs(place - middle));
	float edge = max(min(off.x, off.y), min(max(off.x, off.y), off.z));
	float eaten = noise3(place * 16.0 + vec3(0.0, 0.0, TIME * 0.7)) * 0.6 + noise3(place * 37.0 - vec3(0.0, 0.0, TIME * 1.1)) * 0.4;
	float wide = mix(0.02, 0.09, eaten);
	float glow = (1.0 - smoothstep(0.0, wide, edge)) * strength * (1.0 - smoothstep(-0.1, -0.04, place.z));
	ALBEDO = mix(warm, hot, smoothstep(0.45, 1.0, glow)) * glow * 1.5;
}
