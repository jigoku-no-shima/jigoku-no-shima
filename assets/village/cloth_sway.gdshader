shader_type spatial;

#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 color : source_color = vec3(0.35, 0.06, 0.22);
uniform float drop = 0.57;
uniform float sway = 0.05;
uniform float speed = 1.0;

void vertex() {
	float t = TIME * speed + MODEL_MATRIX[3].x;
	float low = clamp(-VERTEX.y / drop, 0.0, 1.0);
	float gust = min(1.6 * wind_force(MODEL_MATRIX[3].xz, TIME), 1.5);
	float wave = 0.6 * sin(t * 1.5 + VERTEX.x * 1.9) + 0.4 * sin(t * 2.7 + VERTEX.x * 3.7 + VERTEX.y * 4.0);
	VERTEX.z += sway * gust * (wave + 0.35) * low * sqrt(low);
	VERTEX.x += sway * 0.12 * gust * sin(t * 1.1 + 1.0) * low * low;
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.95;
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
}
