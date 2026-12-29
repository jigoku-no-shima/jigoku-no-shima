shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

instance uniform float day : hint_range(0.0, 1.0) = 1.0;

uniform vec3 daylight : source_color = vec3(1.0, 0.93, 0.74);
uniform vec3 moonlight : source_color = vec3(0.45, 0.6, 0.85);
uniform float strength = 0.62;
uniform float near_start = 1.0;
uniform float near_end = 3.5;

void fragment() {
	float across = UV.x + (UV.x - 0.5) * (1.0 - UV.y) * 0.5;
	float edge = smoothstep(0.0, 0.3, across) * smoothstep(1.0, 0.7, across);
	float rays = 0.45 + 0.55 * smoothstep(0.35, 0.7, noise2(vec2(across * 7.0 + TIME * 0.05, TIME * 0.09)));
	float along = smoothstep(0.0, 0.12, UV.y) * pow(1.0 - UV.y, 0.8);
	float away = smoothstep(near_start, near_end, -VERTEX.z);
	ALBEDO = mix(moonlight, daylight, day);
	ALPHA = edge * rays * along * strength * away * mix(0.22, 1.0, day);
}
