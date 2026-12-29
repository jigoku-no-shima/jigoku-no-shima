shader_type spatial;
render_mode cull_disabled;

uniform float dig = 0.0;
uniform float fill = 0.0;
uniform float bulge = 0.0;
uniform float crack = 0.0;
uniform float flat_out = 0.0;
uniform vec2 front = vec2(0.0, 1.0);
uniform float dent = 0.0;
uniform float land[25];
uniform vec3 pale : source_color = vec3(0.54, 0.40, 0.26);
uniform vec3 brown : source_color = vec3(0.41, 0.285, 0.185);
uniform vec3 deep : source_color = vec3(0.17, 0.10, 0.065);
uniform vec3 gold : source_color = vec3(1.0, 0.62, 0.18);

varying vec3 place;
varying float low;

float hash(ivec2 p) {
	uint h = uint(p.x) * 374761393u + uint(p.y) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 65535u) / 65535.0;
}

float soft(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + ivec2(1, 0)), f.x), mix(hash(i + ivec2(0, 1)), hash(i + ivec2(1, 1)), f.x), f.y);
}

float land_at(vec2 p) {
	vec2 at = clamp(p + 2.0, vec2(0.0), vec2(3.999));
	ivec2 i = ivec2(at);
	vec2 f = at - vec2(i);
	int k = i.y * 5 + i.x;
	return mix(mix(land[k], land[k + 1], f.x), mix(land[k + 5], land[k + 6], f.x), f.y);
}

float ground(vec2 p) {
	float r = length(p) * (1.0 + (soft(p * 2.6 + 19.0) - 0.5) * 0.34 + (soft(p * 8.0) - 0.5) * 0.12);
	float lump = soft(p * 7.0 + 31.0) - 0.5;
	float height = mix(0.17, 0.09, flat_out) * (1.0 - smoothstep(0.1, 1.06, r)) + lump * 0.06 * (1.0 - smoothstep(0.75, 1.0, r));
	float wide = mix(0.16, 0.46, sqrt(dig)) * (1.0 + (soft(p * 4.0 + 7.0) - 0.5) * 0.25);
	float bowl = (1.0 - smoothstep(wide * 0.62, wide * 1.12, r)) * smoothstep(0.0, 0.05, dig);
	float rim = exp(-pow((r - wide * 1.42) / 0.15, 2.0)) * 0.13 * min(dig * 2.0, 1.0) * (0.7 + 0.6 * soft(p * 5.0));
	vec2 way = p / max(r, 0.001);
	rim *= 1.0 - 0.85 * smoothstep(0.35, 0.95, dot(way, front));
	height += rim;
	height = mix(height, mix(-0.36 * dig, 0.03, fill) + lump * 0.05, bowl);
	height += bulge * (0.17 * exp(-pow(r / 0.42, 2.0)) + 0.10 * lump * (1.0 - smoothstep(0.4, 0.9, r)));
	float far = max(abs(p.x), abs(p.y));
	float edge = mix(length(p), far, 0.6) + (soft(p * 3.0 + 41.0) - 0.5) * 0.16;
	float under = -dent * max(1.0 - far, 0.0) - 0.08;
	return land_at(p) + mix(height + 0.015, under, smoothstep(0.96, 1.16, edge));
}

void vertex() {
	ivec2 cell = ivec2(round(VERTEX.xz * 50.0));
	VERTEX.xz += (vec2(hash(cell), hash(cell + 71)) - 0.5) * 0.07;
	VERTEX.y = ground(VERTEX.xz);
	place = VERTEX;
	low = VERTEX.y;
}

void fragment() {
	vec3 side = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = side * sign(dot(side, VIEW) + 0.0001);
	float spot = soft(place.xz * 6.0 + 11.0) * 0.6 + soft(place.xz * 15.0) * 0.4;
	vec3 paint = mix(brown, pale, smoothstep(0.56, 0.6, spot) * 0.55);
	paint = mix(paint, brown * 0.74, smoothstep(0.4, 0.36, spot));
	float pebble = soft(place.xz * 24.0 + 3.0);
	paint = mix(paint, brown * 0.6, smoothstep(0.76, 0.8, pebble) * 0.6);
	paint = mix(paint, deep, smoothstep(0.02, -0.26, low - land_at(place.xz)));
	float r = length(place.xz);
	float turn = atan(place.z, place.x);
	float line = 1.0;
	for (int i = 0; i < 8 && crack >= 0.01; i++) {
		float a = float(i) * 0.785 + (hash(ivec2(i, 3)) - 0.5) * 0.6 + (soft(vec2(r * 9.0, float(i) * 5.0)) - 0.5) * 0.7;
		float away = abs(atan(sin(turn - a), cos(turn - a))) * r;
		line = min(line, away / mix(0.012, 0.035, crack));
	}
	float split = (1.0 - smoothstep(0.6, 1.0, line)) * (1.0 - smoothstep(crack * 0.75 - 0.08, crack * 0.75 + 0.02, r)) * step(0.01, crack);
	ALBEDO = mix(paint, deep * 0.6, split);
	EMISSION = gold * split * crack * crack * 2.2 * (1.0 - smoothstep(0.0, 0.62, r));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
