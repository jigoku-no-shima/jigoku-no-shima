shader_type particles;

#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 room = vec3(24.0, 0.6, 24.0);
uniform vec2 size = vec2(0.8, 1.8);
uniform vec3 tint = vec3(1.0);
uniform float calm_speed = 0.8;
uniform float gust_speed = 7.0;
uniform float calm_alpha = 0.35;
uniform float gust_alpha = 1.3;
uniform vec2 height = vec2(0.5, 2.4);
uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec4 ground_area = vec4(0.0, 0.0, 1.0, 1.0);

float floor_at(vec2 spot) {
	return textureLod(ground, (spot - ground_area.xy) / ground_area.zw, 0.0).r;
}

float roll(uint seed) {
	return wind_chance(int(seed & 0x7fffffffu));
}

void start() {
	uint seed = uint(NUMBER) * 7u + RANDOM_SEED;
	if (roll(seed) > AMOUNT_RATIO) {
		ACTIVE = false;
	}
	vec3 spot = vec3(roll(seed + 1u), roll(seed + 2u), roll(seed + 3u)) * 2.0 - 1.0;
	TRANSFORM = mat4(mix(size.x, size.y, roll(seed + 4u)));
	TRANSFORM[3] = vec4(EMISSION_TRANSFORM[3].xyz + spot * room, 1.0);
	CUSTOM = vec4(0.0, 0.0, mix(height.x, height.y, spot.y * 0.5 + 0.5), roll(seed + 5u));
	TRANSFORM[3].y = floor_at(TRANSFORM[3].xz) + CUSTOM.z;
	COLOR = vec4(tint, 0.0);
	VELOCITY = vec3(0.0);
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	vec2 middle = EMISSION_TRANSFORM[3].xz;
	vec2 off = mod(TRANSFORM[3].xz - middle + room.xz, room.xz * 2.0) - room.xz;
	TRANSFORM[3].xz = middle + off;
	TRANSFORM[3].y = floor_at(TRANSFORM[3].xz) + CUSTOM.z;
	float gust = wind_gust(TRANSFORM[3].xz, TIME) * WIND_POWER;
	float speed = (calm_speed + gust * gust_speed) * mix(0.7, 1.3, CUSTOM.w);
	float turn = CUSTOM.w * TAU;
	vec3 swirl = vec3(sin(TIME * 0.9 + turn), 0.0, cos(TIME * 1.1 + turn)) * (0.15 + 0.35 * gust);
	VELOCITY = vec3(WIND_WAY.x, 0.0, WIND_WAY.y) * speed + swirl;
	vec2 rim = abs(off) / room.xz;
	float edge = 1.0 - smoothstep(0.75, 1.0, max(rim.x, rim.y));
	float life = smoothstep(0.0, 0.25, CUSTOM.y) * (1.0 - smoothstep(0.75, 1.0, CUSTOM.y));
	COLOR.a = life * edge * min(wind_pass(TRANSFORM[3].xz) * 6.0, 1.0) * mix(calm_alpha, gust_alpha, gust);
}
