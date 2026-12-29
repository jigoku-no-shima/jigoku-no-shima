shader_type particles;

#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 room = vec3(20.0, 5.0, 20.0);
uniform float lift = 3.0;
uniform vec2 size = vec2(0.1, 0.17);
uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec3 land = vec3(0.0);
uniform vec4 keep_off = vec4(0.0);
uniform vec3 leaf_a : source_color = vec3(0.74, 0.33, 0.16);
uniform vec3 leaf_b : source_color = vec3(0.84, 0.56, 0.2);
uniform vec3 leaf_c : source_color = vec3(0.42, 0.47, 0.2);

float roll(uint seed) {
	return wind_chance(int(seed & 0x7fffffffu));
}

void start() {
	uint seed = uint(NUMBER) * 7u + RANDOM_SEED;
	if (roll(seed) > AMOUNT_RATIO) {
		ACTIVE = false;
	}
	vec3 spot = vec3(roll(seed + 1u), roll(seed + 2u), roll(seed + 3u)) * 2.0 - 1.0;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3] = vec4(EMISSION_TRANSFORM[3].xyz + spot * room + vec3(0.0, lift, 0.0), 1.0);
	CUSTOM = vec4(0.0, 0.0, 0.0, roll(seed + 5u));
	float kind = roll(seed + 6u);
	COLOR = vec4(kind < 0.45 ? leaf_a : (kind < 0.75 ? leaf_b : leaf_c), 1.0);
	VELOCITY = vec3(0.0);
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	vec2 middle = EMISSION_TRANSFORM[3].xz;
	vec2 off = mod(TRANSFORM[3].xz - middle + room.xz, room.xz * 2.0) - room.xz;
	TRANSFORM[3].xz = middle + off;
	float own = CUSTOM.w;
	float turn = own * TAU;
	float rock = TIME * mix(1.1, 1.9, own) + turn;
	float force = wind_force(TRANSFORM[3].xz, TIME);
	VELOCITY = vec3(WIND_WAY.x, 0.0, WIND_WAY.y) * force * 1.3 + vec3(sin(rock) * 0.75, -0.42 - 0.35 * abs(cos(rock)), cos(rock * 0.8 + turn) * 0.55);
	vec2 rim = abs(off) / room.xz;
	float shown = (1.0 - smoothstep(0.8, 1.0, max(rim.x, rim.y))) * smoothstep(0.0, 0.08, CUSTOM.y) * (1.0 - smoothstep(0.92, 1.0, CUSTOM.y));
	float a = TIME * mix(0.7, 1.6, own) + turn;
	float b = sin(rock) * 0.9 + 0.5;
	if (land.z > 0.0) {
		float ground = textureLod(heights, (TRANSFORM[3].xz - land.xy + 0.5) / land.z, 0.0).r + 0.03;
		if (CUSTOM.x > 0.0 || TRANSFORM[3].y <= ground) {
			CUSTOM.z = CUSTOM.x > 0.0 ? CUSTOM.z : a;
			CUSTOM.x = min(CUSTOM.x + DELTA * 4.0, 1.0);
			TRANSFORM[3].y = ground;
			VELOCITY = vec3(0.0);
			a = CUSTOM.z;
			b *= 1.0 - CUSTOM.x;
		}
	}
	vec3 aside = TRANSFORM[3].xyz - keep_off.xyz;
	if (keep_off.w > 0.0 && length(aside) < keep_off.w) {
		TRANSFORM[3].xyz = keep_off.xyz + normalize(aside + vec3(0.0, 0.0, 0.001)) * keep_off.w;
	}
	mat3 spin = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
	mat3 tip = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(b), sin(b)), vec3(0.0, -sin(b), cos(b)));
	mat3 leaf = spin * tip * max(mix(size.x, size.y, own) * shown, 0.0001);
	TRANSFORM[0].xyz = leaf[0];
	TRANSFORM[1].xyz = leaf[1];
	TRANSFORM[2].xyz = leaf[2];
}
