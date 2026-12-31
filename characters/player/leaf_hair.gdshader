shader_type spatial;

#include "res://assets/wind/wind.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform vec3 drag = vec3(0.0);
uniform float mask : hint_range(0.0, 1.0) = 0.0;
uniform float halo : hint_range(0.0, 1.0) = 0.0;
uniform float still : hint_range(0.0, 1.0) = 0.0;
uniform vec3 middle = vec3(0.0, 0.13, 0.0);

void vertex() {
	VERTEX.y -= halo * 0.5 * max(VERTEX.y - 0.16, 0.0);
	VERTEX += mask * smoothstep(0.03, 0.09, VERTEX.z) * vec3(0.0, 0.05, -0.05);
	float far = smoothstep(0.11, 0.27, length(VERTEX - middle)) * (1.0 - still);
	float force = wind_force(MODEL_MATRIX[3].xz, TIME);
	float phase = VERTEX.x * 31.0 + VERTEX.y * 17.0;
	float shake = sin(TIME * 6.0 + phase);
	VERTEX += far * (wind_along(MODEL_MATRIX) * force * (0.012 + 0.012 * shake) + vec3(0.0, 0.008 * force * shake, 0.0) + drag * (1.0 + 0.12 * sin(TIME * 9.0 + phase)));
}

void fragment() {
	ALBEDO = texture(skin, UV).rgb;
	ROUGHNESS = 0.9;
}
