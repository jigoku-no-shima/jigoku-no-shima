shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.62, 0.14);
uniform vec3 hot : source_color = vec3(1.0, 0.92, 0.66);
uniform float strength = 0.0;
uniform float seed = 0.0;

void vertex() {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float turn = atan(p.x, p.y + 0.35);
	float wide = noise2(vec2(turn * 8.0 + seed + 40.0, TIME * 0.5));
	float thin = noise2(vec2(turn * 19.0 + seed + 90.0, TIME * 0.9));
	float ray = smoothstep(0.42, 0.5, wide) * 0.6 + smoothstep(0.5, 0.58, thin) * 0.4;
	float fade = 1.0 - smoothstep(0.1, 0.95, p.y + (0.5 - wide) * 0.4);
	float cone = 1.0 - smoothstep(0.4, 0.6, abs(turn));
	float near = pow(1.0 - p.y, 5.0);
	float shape = (ray * 0.7 + near * 0.6 + 0.12) * fade * cone * smoothstep(0.0, 0.05, p.y) * smoothstep(1.0, 0.95, p.y);
	ALBEDO = mix(color, hot, near) * shape * strength;
}
