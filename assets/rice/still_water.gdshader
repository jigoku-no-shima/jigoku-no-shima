shader_type spatial;
render_mode cull_disabled;

#include "res://assets/rice/sky_mirror.gdshaderinc"
#include "res://assets/rice/water_rings.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.16, 0.2, 0.13);
uniform vec3 scum : source_color = vec3(0.35, 0.42, 0.14);
uniform float scum_amount : hint_range(0.0, 1.0) = 0.0;
uniform float mirror : hint_range(0.0, 1.0) = 0.9;
uniform float ripple = 0.02;
uniform float simmer = 0.0;
uniform int walk_count = 0;
uniform vec3 walk_area = vec3(0.0);
uniform vec4 walk_spots[24];

varying vec3 world;

float grain(ivec2 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float(n >> 8u) / 16777215.0;
}

float blur_grain(vec2 at) {
	ivec2 home = ivec2(floor(at));
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(home), grain(home + ivec2(1, 0)), f.x), mix(grain(home + ivec2(0, 1)), grain(home + ivec2(1, 1)), f.x), f.y);
}

vec2 ring(vec2 at, vec2 from, float age, float wide) {
	vec2 way = at - from;
	float gap = length(way);
	float front = age * wide;
	float band = exp(-pow((gap - front) * 9.0, 2.0)) * (1.0 - age);
	return way / (gap + 0.01) * sin((gap - front) * 26.0) * band;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world.xz;
	vec2 slope = vec2(sin(at.x * 2.1 + TIME * 0.9) + 0.6 * sin(at.y * 3.7 - at.x * 1.3 + TIME * 1.4), sin(at.y * 2.4 - TIME * 0.8) + 0.6 * sin(at.x * 3.3 + at.y * 1.7 - TIME * 1.2)) * ripple;
	if (simmer > 0.0) {
		ivec2 home = ivec2(floor(at * 0.9));
		for (int k = 0; k < 4; k++) {
			ivec2 cell = home + ivec2(k & 1, k >> 1) - ivec2(fract(at * 0.9) .x < 0.5 ? 1 : 0, fract(at * 0.9).y < 0.5 ? 1 : 0);
			float pick = grain(cell);
			float beat = TIME * 0.4 + pick * 7.0;
			vec2 spot = (vec2(cell) + 0.2 + 0.6 * vec2(grain(cell + ivec2(int(floor(beat)), 7)), grain(cell + ivec2(3, int(floor(beat)))))) / 0.9;
			slope += ring(at, spot, fract(beat), 0.75) * simmer;
		}
	}
	if (walk_count > 0 && distance(at, walk_area.xy) < walk_area.z) {
		for (int i = 0; i < walk_count; i++) {
			vec2 way = at - walk_spots[i].xz;
			float gap = length(way);
			slope += way / (gap + 0.05) * sin(gap * 15.0 - TIME * 10.0) * exp(-gap * 2.2) * clamp(walk_spots[i].w, 0.0, 1.0) * 0.12 * step(abs(world.y - walk_spots[i].y), 0.9);
		}
	}
	vec3 rings = rings_at(at, blur_grain(at * 9.0));
	slope += rings.xy;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 back = reflect(-view, up);
	back.y = abs(back.y);
	float grazing = 1.0 - max(dot(view, up), 0.0);
	float shine = mirror * mix(0.3, 1.0, smoothstep(0.35, 0.95, grazing));
	float skin = 0.0;
	if (scum_amount > 0.0) {
		float blot = blur_grain(at * 0.8 + 0.12 * TIME * vec2(0.3, 0.2)) * 0.65 + blur_grain(at * 2.3) * 0.35;
		skin = smoothstep(1.0 - scum_amount, 1.02 - scum_amount * 0.92, blot);
	}
	ALBEDO = mix(mix(deep, scum, skin), vec3(0.78, 0.84, 0.8), rings.z);
	EMISSION = mirrored(back) * shine * (1.0 - skin * 0.85) * (1.0 - rings.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
