shader_type spatial;

#include "res://assets/wind/wind.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	float phase = dot(root, vec2(0.71, 1.13)) + UV2.x;
	float down = max(UV2.y - VERTEX.y, 0.0);
	float force = wind_force(root, TIME);
	VERTEX.z += down * force * (0.25 + 0.75 * sin(TIME * 2.7 + phase));
	VERTEX.x += down * force * 0.3 * sin(TIME * 1.9 + phase * 1.6);
}

void fragment() {
	ALBEDO = texture(paint, UV).rgb;
	ROUGHNESS = 0.6;
}
