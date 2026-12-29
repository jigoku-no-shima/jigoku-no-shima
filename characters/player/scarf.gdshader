shader_type spatial;

#include "res://assets/wind/wind.gdshaderinc"

const int LINKS = 5;
const float LONGEST = 0.3801;

uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform float reach = 0.2;
uniform float phase = 0.0;
uniform float rush = 0.0;
uniform float loose = 1.0;
uniform vec4 flash : source_color = vec4(0.0);
uniform vec3 joints[6];

vec3 way(int joint) {
	return normalize(joints[min(joint + 1, LINKS)] - joints[max(joint - 1, 0)]);
}

void vertex() {
	float far = clamp(-VERTEX.y / reach, 0.0, 1.0);
	float spot = far * float(LINKS);
	int link = min(int(spot), LINKS - 1);
	float part = spot - float(link);
	vec3 along = normalize(mix(way(link), way(link + 1), part));
	vec3 across = vec3(1.0, 0.0, 0.0) - along * along.x;
	across = normalize(length(across) > 0.2 ? across : vec3(0.0, 1.0, 0.0) - along * along.y);
	vec3 over = cross(across, along);
	float force = wind_force(MODEL_MATRIX[3].xz, TIME);
	float down = far * reach / LONGEST;
	float wave = sin(TIME * 2.6 - (down + phase) * 3.0);
	float ripple = sin(TIME * 5.0 - (down + phase) * 4.0);
	vec3 blown = wind_along(MODEL_MATRIX) * force * (0.05 + 0.02 * wave) + across * (0.018 * force * wave + 0.006 * rush * rush * ripple);
	blown.z = -abs(blown.z) - 0.008 * rush * rush * (1.0 + ripple);
	blown *= loose;
	VERTEX = mix(joints[link], joints[link + 1], part) + across * VERTEX.x + over * VERTEX.z + blown * down * down;
	NORMAL = normalize(across * NORMAL.x + along * -NORMAL.y + over * NORMAL.z);
}

void fragment() {
	vec3 flat_way = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(flat_way, VIEW) < 0.0 ? -flat_way : flat_way;
	ALBEDO = texture(skin, UV).rgb * (1.0 - flash.a);
	EMISSION = flash.rgb * flash.a;
	ROUGHNESS = 1.0;
}
