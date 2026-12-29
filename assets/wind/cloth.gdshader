shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform vec3 top = vec3(1.0, 0.0, 0.0);
uniform float drop = 0.5;
uniform float flap = 0.1;
uniform float rope_half = 0.0;
uniform float rope_swing = 0.0;

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	float force = wind_force(root, TIME);
	float phase = dot(root, vec2(0.71, 1.13));
	float side = VERTEX.x;
	float down = max(top.x + top.y * side + top.z * side * side - VERTEX.y, 0.0) / drop;
	float slack = 0.0;
	if (rope_half > 0.0) {
		slack = max(1.0 - side * side / (rope_half * rope_half), 0.0);
		down *= min(slack * 2.0, 1.0);
	}
	vec3 along = wind_along(MODEL_MATRIX);
	float face = along.z < 0.0 ? -1.0 : 1.0;
	float wave = sin(TIME * 6.4 - down * 2.6 + side * 4.0 + phase);
	float blown = down * flap * (0.6 + 0.3 * sin(TIME * 2.3 + phase + side * 2.0) + 0.45 * wave * min(down, 1.0));
	float swing = slack * rope_swing * (0.5 + 0.5 * sin(TIME * 2.9 + phase));
	float push = force * (blown + swing);
	VERTEX += along * push * 0.45 + vec3(0.0, 0.0, face * push);
	VERTEX.y += push * push / (2.0 * drop) * min(down, 1.0);
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = roughness;
}
