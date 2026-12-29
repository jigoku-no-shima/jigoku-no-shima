shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.15, 0.45, 1.0);
uniform vec3 hot : source_color = vec3(0.7, 0.9, 1.0);
uniform float progress = 0.0;
uniform float push = 0.3;
uniform float seed = 0.0;

float around(float turn, float count) {
	float x = turn * count;
	float i = floor(x);
	float f = fract(x);
	float row = floor(seed) + count;
	return mix(hash2(vec2(mod(i, count), row)), hash2(vec2(mod(i + 1.0, count), row)), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 origin = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[2].xyz * push;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(origin, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float turn = atan(p.y, p.x + 0.00001) / 6.2831853 + 0.5;
	float n = around(turn, 13.0) * 0.55 + around(turn, 29.0) * 0.45;
	float open = 1.0 - pow(1.0 - progress, 3.0);
	float reach = mix(0.3, 0.8, open) + (n - 0.5) * 0.36 * open;
	float hole = mix(-0.25, 0.85, pow(progress, 1.4)) + (n - 0.5) * 0.2;
	float band = smoothstep(0.0, 0.04, reach - d) * smoothstep(0.0, 0.05, d - hole);
	float inner = smoothstep(0.12, 0.16, reach - d) * smoothstep(0.02, 0.06, d - hole);
	vec3 col = mix(color, hot * 1.5, inner * (1.0 - progress * 0.6));
	ALBEDO = col * band * (1.0 - progress * progress) * 1.4 * (1.0 - smoothstep(0.93, 1.0, d));
}
