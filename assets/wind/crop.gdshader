shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/plant.gdshaderinc"

uniform sampler2D leaves : source_color, filter_linear_mipmap;

varying float shade;

void vertex() {
	shade = COLOR.r;
	VERTEX = sway(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	vec4 leaf = texture(leaves, UV);
	ALBEDO = leaf.rgb * mix(0.35, 1.05, shade);
	ALPHA = leaf.a * (1.0 + 0.1 * min(textureQueryLod(leaves, UV).x, 2.0));
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = leaf.rgb * 0.12;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
