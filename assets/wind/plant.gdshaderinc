#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float still_height = 0.0;
uniform float full_height = 1.0;
uniform float bend = 0.1;
uniform float pace = 2.0;
uniform float flutter = 0.01;

vec3 sway(vec3 spot, mat4 model, float time) {
	float up = max(spot.y - still_height, 0.0) / (full_height - still_height);
	if (up <= 0.0) {
		return spot;
	}
	vec2 root = model[3].xz;
	float force = wind_force(root, time);
	float phase = dot(root, vec2(0.71, 1.13));
	vec3 along = wind_along(model);
	vec3 across = vec3(-along.z, along.y, along.x);
	float rock = 0.55 + 0.35 * sin(time * pace + phase) + 0.2 * force * sin(time * pace * 2.7 + phase * 3.0);
	float drift = 0.22 * sin(time * pace * 0.73 + phase * 1.7);
	vec3 quiver = sin(time * pace * vec3(2.3, 2.9, 1.9) + spot.zxy * 3.0 + phase);
	return spot + force * (up * up * bend * (along * rock + across * drift) + min(up, 1.0) * flutter * quiver);
}
