#include "res://assets/wind/wind.gdshaderinc"
#include "res://assets/wind/cloth_push.gdshaderinc"

uniform vec3 top = vec3(1.0, 0.0, 0.0);
uniform float drop = 0.5;
uniform float flap = 0.1;
uniform float rope_half = 0.0;
uniform float rope_swing = 0.0;

vec3 blow(vec3 spot, mat4 model, float time) {
	vec2 root = model[3].xz;
	float force = wind_force(root, time);
	float phase = dot(root, vec2(0.71, 1.13));
	float side = spot.x;
	float down = max(top.x + top.y * side + top.z * side * side - spot.y, 0.0) / drop;
	float slack = 0.0;
	if (rope_half > 0.0) {
		slack = max(1.0 - side * side / (rope_half * rope_half), 0.0);
		down *= min(slack * 2.0, 1.0);
	}
	vec3 aside = shoved(spot, model, down * drop, 1.0);
	vec3 along = wind_along(model);
	float face = along.z < 0.0 ? -1.0 : 1.0;
	float wave = sin(time * 6.4 - down * 2.6 + side * 4.0 + phase);
	float blown = down * flap * (0.6 + 0.3 * sin(time * 2.3 + phase + side * 2.0) + 0.45 * wave * min(down, 1.0));
	float swing = slack * rope_swing * (0.5 + 0.5 * sin(time * 2.9 + phase));
	float push = force * (blown + swing);
	spot += along * push * 0.45 + vec3(0.0, 0.0, face * push);
	spot.y += push * push / (2.0 * drop) * min(down, 1.0);
	return spot + aside;
}
