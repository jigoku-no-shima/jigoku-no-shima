const float WIND_POWER = 1.0;
const vec2 WIND_WAY = vec2(0.981, 0.196);
const float GUST_SPEED = 16.0;
const float GUST_EVERY = 9.0;
const vec4 PASS_AREA = vec4(212.0, 212.0, 455.0, 348.0);
const float PASS_EDGE = 36.0;

float wind_chance(int n) {
	uint h = uint(n) * 1103515245u + 12345u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h ^= h >> 13u;
	return float(h & 0xffffu) / 65535.0;
}

float wind_gust(vec2 spot, float time) {
	float side = dot(spot, vec2(-WIND_WAY.y, WIND_WAY.x));
	float beat = (time - dot(spot, WIND_WAY) / GUST_SPEED + 0.5 * sin(side * 0.13)) / GUST_EVERY + 100.0;
	float since = fract(beat) * GUST_EVERY;
	float strength = mix(0.65, 1.0, wind_chance(int(floor(beat))));
	return strength * smoothstep(0.0, 1.4, since) * (1.0 - smoothstep(3.6, 6.2, since));
}

float wind_pass(vec2 spot) {
	vec2 inside = min(spot - PASS_AREA.xy, PASS_AREA.zw - spot);
	return smoothstep(0.0, PASS_EDGE, min(inside.x, inside.y));
}

float wind_force(vec2 spot, float time) {
	float along = dot(spot, WIND_WAY);
	float breeze = 0.36 + 0.2 * sin(time * 0.52 - along * 0.11) + 0.1 * sin(time * 0.87 - along * 0.2 + spot.y * 0.09);
	float pass = wind_pass(spot);
	float gust = pass > 0.0 ? 0.12 + 1.1 * wind_gust(spot, time) : 0.0;
	return WIND_POWER * mix(breeze, gust, pass);
}

vec3 wind_along(mat4 model) {
	return normalize(vec3(WIND_WAY.x, 0.0, WIND_WAY.y) * mat3(model));
}
