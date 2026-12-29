shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;

#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 edge : source_color = vec3(0.75, 0.2, 0.04);
uniform vec3 tip : source_color = vec3(1.0, 0.45, 0.12);
uniform vec3 heart : source_color = vec3(1.0, 0.82, 0.42);
uniform float strength = 1.7;

varying float up;

void vertex() {
	vec2 spot = MODEL_MATRIX[3].xz;
	float phase = dot(spot, vec2(7.1, 11.3));
	vec3 along = wind_along(MODEL_MATRIX);
	up = COLOR.a;
	VERTEX += along * up * (0.02 * sin(TIME * 7.3 + phase) + 0.03 * wind_force(spot, TIME));
	VERTEX.y += up * (0.014 * sin(TIME * 11.0 + phase * 1.7) + 0.012 * sin(TIME * 5.3 + phase));
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float inside = smoothstep(0.05, 0.75, facing);
	vec3 fire = mix(edge, mix(heart, tip, up * up), smoothstep(0.15, 0.7, facing)) * mix(0.9, strength, inside * (1.0 - up * 0.5));
	float cover = smoothstep(0.0, 0.32, facing) * mix(1.0, 0.8, up);
	ALBEDO = fire * cover;
	ALPHA = cover;
}
