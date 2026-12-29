shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://cine/kit/flame_fire.gdshaderinc"

uniform float clock = 0.0;
uniform float strength = 1.0;
uniform float red = 0.0;

varying vec2 spot;

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	spot = VERTEX.xy / 1.5;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float halo = max(1.0 - dot(spot, spot), 0.0);
	halo = halo * halo * halo * (0.34 + 0.03 * sin(clock * 7.0));
	ALBEDO = turning_fire(mix(0.3, 0.6, halo * 2.0), red) * halo * smoothstep(0.0, 0.3, strength);
}
