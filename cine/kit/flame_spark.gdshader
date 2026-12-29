shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://cine/kit/flame_fire.gdshaderinc"

uniform float strength = 1.0;
uniform float red = 0.0;
uniform vec3 heart = vec3(0.0);

varying vec2 spot;

void vertex() {
	float near = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz) / max(distance(CAMERA_POSITION_WORLD, heart), 0.001);
	float size = length(MODEL_MATRIX[0].xyz) * min(near, 1.0) * smoothstep(0.12, 0.4, near);
	spot = VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float near = 1.0 - min(length(spot), 1.0);
	float lit = smoothstep(0.5, 0.62, near);
	ALBEDO = turning_fire(mix(0.6, 1.0, lit), red) * max(lit, near * near * near * 0.9) * strength;
}
