shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform float age : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float along = 1.0 - UV.y;
	float across = abs(UV.x - 0.5) * 2.0;
	float thin = mix(0.95, 0.12, pow(along, 1.6)) * smoothstep(0.0, 0.25, along);
	float lick = noise2(vec2(UV.x * 5.0, along * 9.0 - age * 14.0));
	float body = 1.0 - smoothstep(thin * 0.25, thin, across + (lick - 0.5) * 0.5 * thin);
	float seen = body * smoothstep(0.0, 0.12, along) * (1.0 - smoothstep(0.93, 1.0, along)) * (1.0 - smoothstep(0.35, 1.0, age + (1.0 - along) * 0.35));
	ALBEDO = mix(vec3(1.0, 0.22, 0.03), vec3(1.0, 0.8, 0.42), body * body * seen) * 1.4;
	ALPHA = clamp(seen, 0.0, 1.0);
}
