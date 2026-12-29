shader_type particles;

uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec3 land = vec3(0.0);
uniform vec4 keep_off = vec4(0.0);
uniform float lying = 0.02;
uniform vec3 box = vec3(1.0);
uniform vec2 speed = vec2(0.1, 0.5);
uniform float level : hint_range(0.0, 1.0) = 0.0;
uniform float rising = 0.0;
uniform vec3 push = vec3(0.0);
uniform float pull = 1.7;
uniform float drag = 1.6;
uniform float flutter = 0.6;
uniform vec2 sizes = vec2(0.6, 1.5);
uniform vec4 tone_a : source_color = vec4(1.0);
uniform vec4 tone_b : source_color = vec4(1.0);
uniform float spin = 3.0;
uniform float spin_most = 1000.0;
uniform float grows = 0.03;
uniform float fades = 0.2;

float roll(uint seed) {
	uint h = seed * 1103515245u + 12345u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h ^= h >> 13u;
	return float(h & 0xffffu) / 65535.0;
}

float ground(vec2 at) {
	return textureLod(heights, (at - land.xy + 0.5) / land.z, 0.0).r;
}

void start() {
	uint seed = uint(NUMBER) * 11u + RANDOM_SEED;
	vec3 spot = vec3(roll(seed), roll(seed + 1u), roll(seed + 2u)) * 2.0 - 1.0;
	float turn = roll(seed + 3u) * TAU;
	float up = mix(roll(seed + 4u) * 2.0 - 1.0, 0.0, level);
	vec3 way = vec3(cos(turn) * sqrt(1.0 - up * up), up, sin(turn) * sqrt(1.0 - up * up));
	way = normalize(mix(way, vec3(way.x * 0.6, 1.0, way.z * 0.6), rising));
	TRANSFORM = mat4(1.0);
	TRANSFORM[3] = EMISSION_TRANSFORM * vec4(spot * box, 1.0);
	VELOCITY = way * mix(speed.x, speed.y, roll(seed + 5u)) + push;
	COLOR = mix(tone_a, tone_b, roll(seed + 6u));
	CUSTOM = vec4(0.0, 0.0, roll(seed + 7u), mix(sizes.x, sizes.y, roll(seed + 8u)));
	USERDATA1 = vec4(0.0);
}

void process() {
	USERDATA1.x += DELTA / LIFETIME;
	float own = CUSTOM.z * TAU;
	vec3 place = TRANSFORM[3].xyz;
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (CUSTOM.x <= 0.0) {
		VELOCITY.y -= pull * DELTA;
		VELOCITY *= exp(-drag * DELTA);
		float rock = TIME * mix(1.2, 2.2, CUSTOM.z) + own;
		place += vec3(sin(rock), 0.0, cos(rock * 0.8 + own)) * flutter * DELTA;
		CUSTOM.y = min(CUSTOM.y + spin * mix(0.6, 1.4, CUSTOM.z) * DELTA, spin_most);
	}
	vec3 aside = place - keep_off.xyz;
	if (keep_off.w > 0.0 && length(aside) < keep_off.w) {
		place = keep_off.xyz + normalize(aside + vec3(0.0, 0.0, 0.001)) * keep_off.w;
	}
	if (land.z > 0.0) {
		float floor_height = ground(place.xz) + lying;
		if (CUSTOM.x > 0.0 || (place.y <= floor_height && VELOCITY.y <= 0.0)) {
			VELOCITY = vec3(0.0);
			CUSTOM.x = min(CUSTOM.x + DELTA * 5.0, 1.0);
			place.y = floor_height;
			vec3 slope = normalize(vec3(ground(place.xz - vec2(0.5, 0.0)) - ground(place.xz + vec2(0.5, 0.0)), 1.0, ground(place.xz - vec2(0.0, 0.5)) - ground(place.xz + vec2(0.0, 0.5))));
			up = normalize(mix(up, slope, CUSTOM.x));
		}
	}
	float size = CUSTOM.w * smoothstep(0.0, grows, USERDATA1.x) * (1.0 - smoothstep(1.0 - fades, 1.0, USERDATA1.x));
	float turn = own + min(CUSTOM.y, 6.0) * 0.5;
	vec3 side = normalize(cross(up, vec3(sin(turn), 0.0, cos(turn))));
	size = max(size, 0.0001);
	TRANSFORM = mat4(vec4(side * size, 0.0), vec4(up * size, 0.0), vec4(cross(side, up) * size, 0.0), vec4(place, 1.0));
}
