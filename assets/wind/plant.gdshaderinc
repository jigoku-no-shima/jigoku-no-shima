#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float still_height = 0.0;
uniform float full_height = 1.0;
uniform float bend = 0.1;
uniform float pace = 2.0;
uniform float flutter = 0.01;
uniform int walk_count = 0;
uniform vec3 walk_area = vec3(0.0);
uniform vec4 walk_spots[24];
uniform vec4 gold_rings[3];

const float WALK_REACH = 1.35;

vec3 gold(vec3 place) {
	float most = 0.0;
	for (int i = 0; i < 3; i++) {
		if (gold_rings[i].w > 0.0) {
			float gap = gold_rings[i].z - distance(place.xz, gold_rings[i].xy);
			most = max(most, gold_rings[i].w * smoothstep(-0.7, 0.3, gap) * exp(-max(gap, 0.0) * 0.5));
		}
	}
	return vec3(1.0, 0.56, 0.12) * most;
}

vec3 part(vec3 spot, mat4 model) {
	vec3 root = model[3].xyz;
	if (walk_count == 0 || distance(root.xz, walk_area.xy) > walk_area.z) {
		return vec3(0.0);
	}
	vec2 here = (model * vec4(spot, 1.0)).xz;
	vec2 push = vec2(0.0);
	for (int i = 0; i < walk_count; i++) {
		vec3 away = root - walk_spots[i].xyz;
		float gap = length(away.xz);
		if (gap >= WALK_REACH || abs(away.y) >= 1.9) {
			continue;
		}
		vec2 leaf = here - walk_spots[i].xz;
		vec2 way = away.xz / (gap + 0.2) + 0.5 * max(walk_spots[i].w, 0.0) * leaf / (length(leaf) + 0.2);
		push += way * walk_spots[i].w * (1.0 - smoothstep(0.35, WALK_REACH, gap)) * (1.0 - smoothstep(1.2, 1.9, abs(away.y)));
	}
	float size = length(push);
	push /= max(size, 1.0);
	float up = clamp((spot.y - still_height) / (full_height - still_height), 0.0, 1.0);
	vec3 moved = vec3(push.x, -0.4 * min(size, 1.0), push.y) * up * min(full_height * 0.65, 0.45);
	return moved * mat3(model) / dot(model[0].xyz, model[0].xyz);
}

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
	return spot + part(spot, model) + force * (up * up * bend * (along * rock + across * drift) + min(up, 1.0) * flutter * quiver);
}
