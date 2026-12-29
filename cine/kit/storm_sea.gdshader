shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"
#include "res://cine/kit/night_air.gdshaderinc"

const float JITTER = 0.55;

uniform float clock = 0.0;
uniform float storm = 1.0;
uniform float swell_size = 1.0;
uniform vec2 heading = vec2(1.0, 0.0);
uniform float rain = 0.0;
uniform float dawn = 0.0;
uniform vec2 eye;
uniform float level = 0.0;
uniform float grid = 1.0;
uniform float reach = 64.0;
uniform float haze_from = 60.0;
uniform float haze_to = 1500.0;
uniform float haze_curve = 0.7;

uniform vec4 fires[4];
uniform vec3 fire_colors[4] : source_color;

uniform vec3 night_deep : source_color = vec3(0.03, 0.12, 0.23);
uniform vec3 night_crest : source_color = vec3(0.12, 0.44, 0.55);
uniform vec3 night_foam : source_color = vec3(0.86, 0.95, 1.0);
uniform vec3 deep_color : source_color = vec3(0.05, 0.3, 0.56);
uniform vec3 crest_color : source_color = vec3(0.45, 0.85, 0.92);
uniform vec3 rim_color : source_color = vec3(0.75, 0.9, 1.0);
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);

varying vec3 world_pos;
varying vec3 tops;

float keep(float len, float far) {
	return 1.0 - smoothstep(max(len * 9.0, 62.0), max(len * 22.0, 150.0), far);
}

float swell(vec2 p, vec2 dir, float len, float spd, float t) {
	return sin(dot(p, normalize(dir)) * 6.2831 / len - t * spd);
}

float peak(vec2 p, vec2 turn, float len, float spd, float sharp, float t) {
	vec2 dir = normalize(vec2(heading.x * turn.x - heading.y * turn.y, heading.y * turn.x + heading.x * turn.y));
	return pow(sin(dot(p, dir) * 6.2831 / len - t * spd) * 0.5 + 0.5, sharp);
}

vec2 sea(vec2 p, float t, float far) {
	float w = swell(p, vec2(1.0, 0.35), 26.0, 1.0, t) * 0.4 * keep(26.0, far);
	w += swell(p, vec2(0.6, 1.0), 17.0, 1.35, t) * 0.27 * keep(17.0, far);
	w += swell(p, vec2(-0.4, 1.0), 11.0, 1.8, t) * 0.18 * keep(11.0, far);
	w += swell(p, vec2(1.0, -0.8), 7.0, 2.3, t) * 0.15 * keep(7.0, far);
	float chop = pow(clamp(w * 0.5 + 0.5, 0.0, 1.0), 1.6);
	if (storm <= 0.0) {
		return vec2(chop * 0.9, chop);
	}
	vec2 q = p + (vec2(noise(p * 0.021), noise(p * 0.021 + vec2(37.0, 11.0))) - 0.5) * 17.0;
	float gust = mix(0.5, 1.2, noise(p * 0.013 - vec2(0.05, 0.03) * t));
	float big = peak(q, vec2(1.0, 0.0), 61.0, 0.95, 1.8, t) * 2.9 * keep(61.0, far);
	big += peak(q, vec2(1.0, 0.55), 41.0, 1.17, 1.7, t) * 1.7 * keep(41.0, far);
	big += peak(q, vec2(1.0, -0.7), 27.0, 1.5, 1.7, t) * 1.0 * keep(27.0, far);
	big *= gust;
	float crest = mix(chop, clamp(big / 4.5 + (chop - 0.4) * 0.3, 0.0, 1.0), storm);
	return vec2(chop * 0.9 * (1.0 + 0.2 * storm) + storm * swell_size * (big - 1.9 * keep(61.0, far)), crest);
}

vec2 spot(ivec2 key, float size) {
	return vec2(key) * grid + (vec2(hash(key), hash(key + ivec2(7919, 104729))) - 0.5) * JITTER * size;
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 flat_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	ivec2 key = ivec2(round(flat_pos / grid));
	ivec2 coarse = key - (key & ivec2(int(round(size / grid))));
	float near = max(abs(flat_pos.x - eye.x), abs(flat_pos.y - eye.y)) / size;
	float blend = clamp((near - reach * 0.68) / (reach * 0.23), 0.0, 1.0);
	vec2 p = mix(spot(key, size), spot(coarse, size * 2.0), blend);
	float far = distance(p, eye);
	vec2 now = sea(p, clock, far);
	tops = vec3(now.y, 0.0, 0.0);
	if (storm > 0.0 && far < 420.0) {
		tops.y = sea(p, clock - 0.9, far).y;
		tops.z = sea(p, clock - 2.1, far).y;
	}
	world_pos = vec3(p.x, level + now.x, p.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz;
}

vec2 cells(vec2 p) {
	ivec2 home = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 best = vec2(8.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 at = home + ivec2(x, y);
			vec2 off = vec2(float(x), float(y)) + vec2(hash(at), hash(at + ivec2(131, 977))) - f;
			float away = dot(off, off);
			best = away < best.x ? vec2(away, best.x) : vec2(best.x, min(best.y, away));
		}
	}
	return sqrt(best);
}

float drops(vec2 p, float t) {
	ivec2 home = ivec2(floor(p));
	float wait = hash(home + ivec2(53, 911));
	float turn = t * 1.7 + wait;
	int beat = int(floor(turn));
	float age = fract(turn);
	vec2 at = vec2(hash(home + ivec2(beat * 17, 3)), hash(home + ivec2(5, beat * 23))) * 0.5 + 0.25;
	float ring = abs(distance(fract(p), at) - age * 0.2);
	float dot_hit = (1.0 - smoothstep(0.03, 0.06, distance(fract(p), at))) * step(age, 0.18) * 2.2;
	return max(dot_hit, (1.0 - smoothstep(0.012, 0.04, ring)) * (1.0 - age) * 0.7) * step(hash(home + ivec2(beat, 71)), rain * 0.8);
}

void fragment() {
	float dist = length(VERTEX);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 facet = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	bool under = CAMERA_POSITION_WORLD.y < world_pos.y && dot(facet, up) < 0.0;
	float foot = length(fwidth(world_pos.xz));
	facet = normalize(mix(facet, under ? -up : up, max(smoothstep(60.0, 380.0, dist) * 0.95, smoothstep(0.4, 5.0, foot) * 0.6)));
	vec3 look = normalize(world_pos - CAMERA_POSITION_WORLD);
	vec3 facet_world = normalize((INV_VIEW_MATRIX * vec4(facet, 0.0)).xyz);
	vec2 p = world_pos.xz;

	float streak = sin(p.x * 0.9 + p.y * 0.55 + clock * 0.8) * sin(p.y * 1.3 - p.x * 0.4 - clock * 0.6);
	float calm_cap = smoothstep(0.66, 0.86, tops.x + streak * 0.1) * 0.8;
	float rough_cap = 0.0;
	if (storm > 0.0) {
		float old = max(tops.y * 0.95, tops.z * 0.84);
		float close = 1.0 - smoothstep(0.5, 3.5, foot);
		vec2 bend = p + (vec2(noise(p * 0.5), noise(p * 0.5 + vec2(19.0, 7.0))) - 0.5) * 1.6 + heading * clock * 0.25;
		float torn = noise(bend * 0.8) * 0.6 + noise(bend * 2.1) * 0.4;
		float cap = smoothstep(0.8 - min(foot * 0.012, 0.08), 0.84 + min(foot * 0.012, 0.08), tops.x + (torn - 0.5) * 0.62 * close);
		float web = 0.0;
		if (old > 0.42 && close > 0.0) {
			vec2 wide = cells(bend * 0.8);
			vec2 fine = cells(bend * 2.1 + 9.0);
			float amount = smoothstep(0.56, 1.0, old + (torn - 0.5) * 0.5 + (noise(p * 0.16 + 5.0) - 0.5) * 0.5);
			float soft = 0.03 + foot * 0.55;
			web = 1.0 - smoothstep(amount * 0.2, amount * 0.2 + soft, wide.y - wide.x);
			web = max(web, (1.0 - smoothstep(amount * 0.15, amount * 0.15 + soft * 1.6, fine.y - fine.x)) * smoothstep(0.62, 0.9, old) * 0.8);
			web *= smoothstep(0.0, 0.25, amount) * close * smoothstep(0.33, 0.45, torn);
		}
		web = max(web, smoothstep(0.62, 1.0, old) * 0.42 * (1.0 - close));
		rough_cap = max(cap * mix(0.72, 1.0, smoothstep(0.42, 0.5, torn)), web * 0.5);
	}
	float foam = mix(calm_cap, rough_cap, smoothstep(0.0, 0.5, storm));
	if (rain > 0.0 && dist < 26.0) {
		float hits = max(drops(p * 3.7, clock), drops(p * 5.3 + 40.0, clock + 9.0));
		foam = max(foam, hits * 0.38 * (1.0 - smoothstep(9.0, 26.0, dist)));
	}

	vec3 deep = mix(night_deep, deep_color * 0.62, dawn);
	vec3 crest = mix(night_crest, crest_color, dawn);
	vec3 color = mix(deep, crest, tops.x * tops.x * mix(0.75, 0.7, dawn));
	float facing = clamp(dot(facet, VIEW), 0.0, 1.0);
	color = mix(color, rim_color, pow(1.0 - facing, 4.0) * 0.25 * dawn);
	float mirror = (0.05 + 0.95 * pow(1.0 - facing, 5.0)) * (1.0 - foam);
	vec3 bounce = reflect(look, facet_world);
	bounce.y = abs(bounce.y);
	vec3 shine = air(normalize(bounce)) * mirror * mix(0.8, 0.75, dawn);
	if (under) {
		color = mix(deep * 0.5, crest, tops.x * 0.6 + pow(facing, 6.0) * 0.4);
		shine = air(vec3(0.0, 1.0, 0.0)) * pow(facing, 3.0);
	}
	for (int i = 0; i < 4; i++) {
		if (fires[i].w > 0.0) {
			vec3 way = fires[i].xyz - world_pos;
			float away = length(way);
			if (away >= 40.0) {
				continue;
			}
			way /= away;
			float pool = pow(1.0 - smoothstep(0.0, 8.5, away), 2.0) * (0.12 + 0.88 * pow(clamp(dot(facet_world, way), 0.0, 1.0), 2.0));
			float ripple = noise(vec2(p.x * 0.8 + p.y * 0.5 + clock * 0.5, p.y * 2.3 - p.x * 1.1 - clock * 0.9)) * 0.6 + noise(p * 3.1 + vec2(clock * 0.8, -clock * 0.6)) * 0.4;
			pool *= 0.4 + 0.75 * smoothstep(0.44, 0.5, ripple) + 1.3 * smoothstep(0.62, 0.66, ripple);
			float glint = pow(max(dot(normalize(reflect(look, facet_world)), way), 0.0), 34.0) * (1.0 - smoothstep(10.0, 40.0, away));
			shine += fire_colors[i] * fires[i].w * (pool * mix(0.34, 0.8, foam) + (smoothstep(0.06, 0.5, glint) * 0.5 + glint * 0.5) * (1.0 - foam));
		}
	}
	vec3 white = mix(night_foam, foam_color, dawn);
	float haze = pow(smoothstep(haze_from, haze_to, dist), haze_curve);
	ALBEDO = mix(color, white, foam) * (1.0 - haze);
	EMISSION = shine * (1.0 - haze) + air(normalize(vec3(look.x, 0.0, look.z))) * haze;
	NORMAL = facet;
	ROUGHNESS = mix(mix(mix(0.36, 0.22, dawn), 0.5, smoothstep(40.0, 300.0, dist)), 0.95, foam);
	SPECULAR = 0.5 * (1.0 - foam) * (1.0 - haze);
}
