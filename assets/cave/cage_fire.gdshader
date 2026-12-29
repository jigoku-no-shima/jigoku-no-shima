shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.15, 0.45, 1.0);
uniform vec3 hot : source_color = vec3(0.7, 0.9, 1.0);
uniform vec3 source = vec3(0.0);
uniform float power = 0.0;
uniform float reach = 0.0;
uniform float glowing = 1.0;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = distance(spot, source);
	float n = noise3(spot * vec3(9.0, 3.5, 9.0) - vec3(0.0, TIME * 6.0, 0.0)) * 0.65 + noise3(spot * vec3(19.0, 8.0, 19.0) - vec3(0.0, TIME * 11.0, 0.0)) * 0.35;
	float beat = 0.5 + 0.5 * sin(away * 5.0 - TIME * 16.0);
	float lit = smoothstep(0.0, 0.35, reach - away - n * 0.3);
	float fire = power * (lit * (0.12 + 0.5 * beat * beat * beat) + (n - 0.5) * 1.3);
	vec3 col = color * smoothstep(0.06, 0.26, fire) * 0.55;
	col += mix(color, hot, 0.5) * smoothstep(0.34, 0.58, fire) * 0.45;
	col += hot * smoothstep(0.62, 0.86, fire) * 0.7;
	ALBEDO = col * lit * glowing;
}
