shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float strength = 1.0;

varying vec2 spot;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	spot = VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float near = 1.0 - min(length(spot), 1.0);
	float lit = smoothstep(0.5, 0.62, near);
	ALBEDO = (core * lit + flame * near * near * near * 0.9) * strength;
}
