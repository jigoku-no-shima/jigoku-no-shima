#include "res://ui/travel/spirit_fire.gdshaderinc"

const float PAD = 28.0;

float tongues(float along, float up, float tall) {
	float lean = along + (noise(vec2(along * 0.05, up * 0.14 - TIME * 1.3)) - 0.5) * up * 1.5;
	float tongue = noise(vec2(lean * 0.16, TIME * 1.4)) * 0.6 + noise(vec2(lean * 0.4 + 7.0, TIME * 2.5)) * 0.4;
	float high = tall * smoothstep(0.2, 0.85, tongue);
	return clamp((1.0 - up / max(high, 0.001)) * 1.25, 0.0, 0.95);
}

float cover_of(float distance_out, float pixel) {
	return clamp(0.5 - distance_out / pixel, 0.0, 1.0);
}

vec4 over(vec4 below, vec3 color, float amount) {
	return vec4(color, 1.0) * amount + below * (1.0 - amount);
}

const vec3 STEEL = vec3(0.36, 0.38, 0.41);
const float STRAP = 11.0;
const float STRAPS = 62.0;

vec4 plate(vec4 below, float away, float lit, float pixel) {
	vec4 color = over(below, vec3(0.02, 0.02, 0.025), cover_of(away - 1.6, pixel));
	return over(color, STEEL * lit, cover_of(away, pixel));
}

vec4 strapped(vec4 color, vec2 p, vec2 box, float shut, float pixel) {
	if (shut <= 0.0) {
		return color;
	}
	float tall = box.y * 0.5;
	float high = p.y - tall;
	float inside = step(0.0, p.x) * step(p.x, box.x) * step(abs(high), tall);
	color.rgb *= 1.0 - 0.45 * shut * inside;
	float gap = box.x / max(floor(box.x / STRAPS), 1.0);
	float along = mod(p.x, gap) - gap * 0.5;
	float grain = 0.8 + 0.4 * noise(p * vec2(0.35, 0.9));
	float drop = (1.0 - shut) * (tall + 12.0);
	float rail = max(abs(abs(high) - tall - 0.5 + drop * 0.3) - 2.0, abs(p.x - box.x * 0.5) - box.x * 0.5 - 4.0);
	color = plate(color, rail + (1.0 - shut) * 6.0, grain * (high < 0.0 ? 1.45 : 0.9), pixel);
	float strap = max(max(abs(along + high * 0.35) - STRAP * 0.5, abs(high) - tall - 4.0), abs(p.x - box.x * 0.5) - box.x * 0.5);
	color = plate(color, strap + drop, grain * (1.35 - 0.055 * (along + high * 0.35 + STRAP * 0.5)), pixel);
	float rivet = length(vec2(along + high * 0.35, abs(high) - tall - 0.5)) - 2.3;
	color = plate(color, rivet + drop, high < 0.0 ? 2.1 : 1.7, pixel);
	return color;
}
