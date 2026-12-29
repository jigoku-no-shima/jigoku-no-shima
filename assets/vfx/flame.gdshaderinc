#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

const int MOST_TONGUES = 9;
const int FAR_TONGUES = 3;
const float FAR_FROM = 18.0;
const float FAR_TO = 26.0;

vec4 paint_tongue(vec2 p, float tall, float thick, float seed, float kin, float t, float back, vec3 smoulder, vec3 body, vec3 heart) {
	float h = p.y;
	float v = clamp(h / tall, 0.0, 1.0);
	float x = p.x;
	x += (noise2(vec2(kin, h * 1.5 - t * 1.2)) - 0.5) * 0.2 * h;
	x += (noise2(vec2(seed, h * 2.8 - t * 1.7)) - 0.5) * 0.28 * h;
	x += (noise2(vec2(x * 9.0 + seed, h * 6.0 - t * 2.7)) - 0.5) * 0.09 * smoothstep(0.03, 0.4, h);
	float n = noise2(vec2(x * 9.0 + seed, h * 2.4 - t * 1.9)) * 0.6 + noise2(vec2(x * 20.0 - seed, h * 3.6 - t * 2.9)) * 0.4;
	float reach = thick * mix(0.35, 1.0, smoothstep(0.0, 0.22, v)) * pow(1.0 - v, 0.95);
	float heat = 1.0 - abs(x) / max(reach, 0.003) + (n - 0.5) * mix(0.7, 1.35, v) - 1.4 * smoothstep(0.6, 1.0, v);
	float fold = abs(noise2(vec2(x * 15.0 + seed * 2.0, h * 3.2 - t * 2.3)) - 0.5) * 2.0;
	float warm = heat * 0.8 + 0.3 * (1.0 - smoothstep(0.0, 0.45, h)) - h * 0.38 - (1.0 - smoothstep(0.0, 0.34, fold)) * 0.26 - back * 0.22;
	warm = clamp(warm, 0.0, 1.0);
	float steps = warm * 5.0;
	warm = mix(warm, (floor(steps) + smoothstep(0.2, 0.8, fract(steps))) / 5.0, 0.5);
	vec3 fire = mix(smoulder, body, smoothstep(0.02, 0.4, warm));
	fire = mix(fire, heart, smoothstep(0.38, 0.85, warm)) * mix(0.95, 1.3, smoothstep(0.7, 1.0, warm));
	float cover = smoothstep(0.0, mix(0.16, 0.5, v), heat) * smoothstep(0.0, 0.09, h);
	return vec4(fire * cover, cover * mix(0.5, 0.88, warm));
}
