shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://assets/wind/plant.gdshaderinc"

void vertex() {
	VERTEX = sway(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = roughness;
}
