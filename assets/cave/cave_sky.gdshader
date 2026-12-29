shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

instance uniform float day : hint_range(0.0, 1.0) = 1.0;

uniform vec3 daylight : source_color = vec3(1.0, 0.93, 0.76);
uniform vec3 clear_sky : source_color = vec3(0.62, 0.82, 0.96);
uniform vec3 night : source_color = vec3(0.1, 0.17, 0.32);
uniform float strength = 1.35;

void fragment() {
	float cloud = noise2(UV * vec2(4.0, 2.4) + vec2(TIME * 0.015, 0.0));
	float middle = smoothstep(0.6, 0.05, length((UV - 0.5) * vec2(1.0, 1.1)));
	vec3 bright = mix(clear_sky, daylight, clamp(middle + cloud * 0.4, 0.0, 1.0)) * strength;
	ALBEDO = mix(night * (0.6 + 0.5 * middle), bright, day);
}
