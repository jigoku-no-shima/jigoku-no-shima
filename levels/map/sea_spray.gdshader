shader_type particles;

#include "res://levels/map/sea_waves.gdshaderinc"

uniform float leap = 5.6;
uniform float drop_size = 1.0;
uniform float clock = -1.0;

float draw(uint seed, int pick) {
	return hash(ivec2(int(seed), pick));
}

void start() {
	uint seed = RANDOM_SEED + NUMBER * 7u;
	vec3 home = EMISSION_TRANSFORM[3].xyz;
	float reach = length(EMISSION_TRANSFORM[0].xyz);
	vec4 shore = shore_at(home.xz);
	float at = shore_turn(home.xz, shore.g, clock < 0.0 ? TIME : clock) + travel(shore.g) + 0.015;
	float s = fract(at);
	float strong = wave_size(int(floor(at)), home.xz) * exp(-s * 11.0);
	vec2 inward = normalize(to_shore(home.xz) + vec2(0.0001));
	vec2 way = turned(-inward, (draw(seed, 1) - 0.5) * 3.4);
	float power = strong * (0.45 + 0.75 * draw(seed, 2));
	CUSTOM = vec4(step(0.22, strong) * (0.5 + draw(seed, 3)) * drop_size, 0.0, 0.0, 0.0);
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = home + vec3(way.x, 0.0, way.y) * reach * (0.45 + 0.5 * draw(seed, 4)) + vec3(0.0, 0.2 + 0.5 * draw(seed, 5) * strong, 0.0);
	VELOCITY = vec3(way.x * 0.5 + inward.x * 1.1, 0.0, way.y * 0.5 + inward.y * 1.1) * power + vec3(0.0, leap * power, 0.0);
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	VELOCITY.y -= 8.5 * DELTA;
	float size = CUSTOM.x * smoothstep(1.0, 0.55, CUSTOM.y);
	vec3 long = normalize(VELOCITY + vec3(0.001, 0.0, 0.0));
	vec3 side = normalize(cross(long, vec3(0.31, 0.2, 0.93)));
	TRANSFORM[0].xyz = side * size;
	TRANSFORM[1].xyz = long * size * (1.0 + length(VELOCITY) * 0.35);
	TRANSFORM[2].xyz = cross(side, long) * size;
}
