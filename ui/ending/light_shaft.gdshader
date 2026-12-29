shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.72, 0.34);
uniform vec3 hot : source_color = vec3(1.0, 0.94, 0.76);
uniform float strength = 0.0;

void vertex() {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float up = 1.0 - UV.y;
	float body = pow(1.0 - across, 2.0);
	float core = pow(1.0 - across, 7.0);
	float streak = noise2(vec2(UV.x * 9.0 + TIME * 0.05, TIME * 0.12)) * 0.6 + noise2(vec2(UV.x * 23.0 - TIME * 0.08, TIME * 0.2 + 30.0)) * 0.4;
	float fade = smoothstep(0.0, 0.012, up) * pow(1.0 - up, 1.4);
	float shape = (body * mix(0.35, 1.0, streak) * 0.55 + core * 0.45) * fade;
	ALBEDO = mix(color, hot, core) * shape * strength;
}
