shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/plant.gdshaderinc"

varying vec3 paint;

void vertex() {
	paint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	VERTEX = sway(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	ALBEDO = paint * 0.8;
	ROUGHNESS = 1.0;
	EMISSION = gold((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.8;
	SPECULAR = 0.1;
	NORMAL = normalize(NORMAL * 0.75 + (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
