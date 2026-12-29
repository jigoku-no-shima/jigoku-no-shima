shader_type spatial;
render_mode cull_back, shadows_disabled, skip_vertex_transform;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float age = 0.0;
uniform float life = 1.6;
uniform float power = 7.0;
uniform float spread = 0.6;
uniform float breadth = 1.0;
uniform float size = 0.09;
uniform int seed = 1;
uniform vec3 tint : source_color = vec3(0.8, 0.92, 1.0);

void vertex() {
	ivec2 key = ivec2(INSTANCE_ID, seed * 97);
	float a = hash(key);
	float b = hash(key + ivec2(0, 11));
	float c = hash(key + ivec2(0, 23));
	float d = hash(key + ivec2(0, 37));
	float late = a * a * 0.22 * life;
	float time = max(age - late, 0.0);
	float mine = life * mix(0.55, 1.0, b);
	float part = clamp(time / mine, 0.0, 1.0);
	float turn = c * TAU;
	vec3 way = normalize(vec3(cos(turn) * spread * sqrt(d), 1.0, sin(turn) * spread * sqrt(d))) * power * mix(0.45, 1.1, b);
	vec3 start = vec3((a - 0.5) * breadth, 0.0, (d - 0.5) * 0.25);
	float slow = (1.0 - exp(-time * 0.9)) / 0.9;
	mat3 turned = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 world = NODE_POSITION_WORLD + turned * (start + way * slow) + vec3(0.0, -4.9 * time * time, 0.0);
	vec3 pace = turned * way * exp(-time * 0.9) + vec3(0.0, -9.8 * time, 0.0);
	vec3 up = normalize(pace + vec3(0.0001, 0.0, 0.0));
	vec3 side = normalize(cross(up, vec3(0.31, 0.2, 0.93)));
	float grow = size * mix(0.45, 1.5, c * c) * smoothstep(0.0, 0.08, part) * (1.0 - smoothstep(0.55, 1.0, part)) * step(0.0001, time);
	float pull = 1.0 + length(pace) * 0.09;
	world += (side * VERTEX.x + up * VERTEX.y * pull + cross(side, up) * VERTEX.z) * grow;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	ALBEDO = tint;
	EMISSION = tint * 0.16;
	ROUGHNESS = 0.4;
}
