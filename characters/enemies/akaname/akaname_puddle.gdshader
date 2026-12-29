shader_type spatial;
render_mode depth_draw_opaque, cull_back;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

const vec3 SHINE_FROM = vec3(-0.42, 0.78, 0.46);

uniform vec2 half_way = vec2(0.5, 0.0);
uniform float grown : hint_range(0.0, 1.0) = 1.0;
uniform float dry : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float wide = 0.56;
uniform float thick = 0.05;
uniform vec4 deep : source_color = vec4(0.17, 0.18, 0.045, 1.0);
uniform vec4 body : source_color = vec4(0.33, 0.38, 0.09, 1.0);
uniform vec4 light : source_color = vec4(0.50, 0.55, 0.17, 1.0);
uniform vec4 rim : source_color = vec4(0.72, 0.72, 0.30, 1.0);
uniform vec4 wet : source_color = vec4(0.84, 0.86, 0.56, 1.0);

varying vec2 spot;
varying float there;

float field(vec2 p) {
	float h = clamp(dot(p + half_way, half_way * 2.0) / max(dot(half_way, half_way) * 4.0, 0.0001), 0.0, 1.0);
	float d = length(p + half_way - half_way * 2.0 * h) - wide * grown;
	d += ((noise2(p * 2.6 + seed) - 0.5) * 0.34 + (noise2(p * 6.5 + seed + 40.0) - 0.5) * 0.07) * (0.4 + 0.6 * grown);
	float holes = noise2(p * 4.2 + seed + 9.0) * 0.65 + noise2(p * 9.0 + seed) * 0.35;
	return max(d + dry * 0.35, (dry * 1.25 - holes) * 0.22);
}

float dome(float away) {
	float inside = clamp(-away / 0.2, 0.0, 1.0);
	return sqrt(inside * (2.0 - inside));
}

vec4 bubble(vec2 at, float size, float pace) {
	vec4 sum = vec4(0.0);
	vec2 grid = at / size;
	vec2 home = floor(grid - 0.5);
	for (int k = 0; k < 4; k++) {
		vec2 cell = home + vec2(float(k & 1), float(k >> 1)) + 300.0;
		float beat = TIME * pace * (0.6 + 0.8 * hash2(cell)) + hash2(cell) * 9.0;
		float turn = mod(floor(beat), 64.0);
		float age = fract(beat);
		if (hash2(cell + vec2(turn, 53.0)) > 0.5) {
			continue;
		}
		vec2 middle = cell - 300.0 + 0.3 + 0.4 * vec2(hash2(cell + vec2(turn, 7.0)), hash2(cell + vec2(3.0, turn)));
		vec2 way = (grid - middle) * size;
		float gap = length(way);
		float full = size * (0.16 + 0.14 * hash2(cell + vec2(turn, 29.0)));
		if (age < 0.75) {
			float big = full * smoothstep(0.0, 0.65, age);
			float inside = step(gap, big);
			sum.xy += way / max(big, 0.001) * inside;
			sum.z = max(sum.z, inside);
			sum.w = max(sum.w, inside * smoothstep(big * 0.7, big * 0.9, gap));
		} else {
			float since = (age - 0.75) / 0.25;
			sum.w = max(sum.w, smoothstep(0.016, 0.006, abs(gap - full * (1.0 + since * 0.7))) * (1.0 - since));
		}
	}
	return sum;
}

void vertex() {
	spot = UV;
	there = COLOR.r;
	VERTEX.y += dome(field(spot)) * thick * (1.0 - 0.8 * dry);
}

void fragment() {
	float away = field(spot);
	if (away > 0.0 || there < 0.5) {
		discard;
	}
	float high = dome(away);
	float gap = 0.03;
	vec2 slope = vec2(dome(field(spot + vec2(gap, 0.0))) - high, dome(field(spot + vec2(0.0, gap))) - high) / gap * thick;
	vec2 there_ = spot * 2.6 + seed;
	float lazy = noise2(there_ * 0.7 + vec2(TIME * 0.09, -TIME * 0.07));
	float fold = noise2(there_ * 1.25 + lazy * 2.4 + vec2(-TIME * 0.08, TIME * 0.06));
	vec2 lump = vec2(layered_noise(there_ * 1.5 + lazy * 1.8 + fold + 31.0), layered_noise(there_.yx * 1.5 - lazy * 1.8 + fold + 73.0)) - 0.5;
	vec4 pop = (bubble(spot + seed, 0.42, 0.75) + bubble(spot + seed + 31.7, 0.24, 1.0)) * (1.0 - smoothstep(0.0, 0.25, dry)) * step(0.7, high);
	pop.zw = min(pop.zw, vec2(1.0));
	vec3 flat_up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 up = normalize(flat_up + vec3(-slope.x * 1.6 - lump.x * 0.7 + pop.x * 0.8, 0.0, -slope.y * 1.6 - lump.y * 0.7 + pop.y * 0.8));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);

	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float glint = dot(up, normalize(normalize(SHINE_FROM) + vec3(view.x, max(view.y, 0.25), view.z)));
	float gloss = smoothstep(0.991, 0.996, glint) * (1.0 - dry);
	vec3 paint = mix(body.rgb, deep.rgb, smoothstep(0.44, 0.52, fold) * 0.75);
	paint = mix(paint, light.rgb, smoothstep(0.62, 0.66, fold) * 0.6);
	paint = mix(paint, light.rgb, pop.z * 0.55);
	paint = mix(paint, rim.rgb, pop.w * 0.75);
	paint = mix(paint, deep.rgb * 0.7, 1.0 - smoothstep(0.008, 0.03, -away));
	paint = mix(paint, wet.rgb, gloss * 0.8);
	ALBEDO = mix(paint, deep.rgb, dry * 0.5);
	ROUGHNESS = mix(0.6, 0.9, dry);
	SPECULAR = mix(0.2, 0.05, dry);
}
