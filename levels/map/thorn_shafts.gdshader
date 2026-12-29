shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.86, 1.0, 0.62);
uniform float strength = 0.0;
uniform float seed = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

void fragment() {
	float wide = noise2(vec2(UV.x * 7.0 + seed, TIME * 0.12));
	float thin = noise2(vec2(UV.x * 17.0 + seed + 50.0, TIME * 0.2));
	float beam = smoothstep(0.35, 0.85, wide) * 0.75 + smoothstep(0.5, 0.95, thin) * 0.35;
	float sides = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float ends = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.75, UV.y);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	float soft = clamp((VERTEX.z - behind.z / behind.w) / 1.2, 0.0, 1.0);
	ALBEDO = color * beam * sides * ends * soft * strength;
}
