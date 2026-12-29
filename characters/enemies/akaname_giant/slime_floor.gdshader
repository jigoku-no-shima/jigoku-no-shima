shader_type spatial;
render_mode depth_draw_opaque, cull_back;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

const int MOST = 14;
const float WOBBLES = 0.36;
const vec3 SHINE_FROM = vec3(-0.42, 0.78, 0.46);

uniform vec4 ends[MOST];
uniform vec2 sizes[MOST];
uniform float dryness[MOST];
uniform int count = 0;
uniform vec4 deep : source_color = vec4(0.17, 0.18, 0.045, 1.0);
uniform vec4 body : source_color = vec4(0.30, 0.32, 0.075, 1.0);
uniform vec4 light : source_color = vec4(0.47, 0.47, 0.13, 1.0);
uniform vec4 rim : source_color = vec4(0.72, 0.72, 0.30, 1.0);
uniform vec4 wet : source_color = vec4(0.84, 0.86, 0.56, 1.0);
uniform vec4 crust : source_color = vec4(0.44, 0.41, 0.24, 1.0);
uniform float thick = 0.15;
uniform float melt = 0.7;
uniform float shoulder = 0.55;

varying vec2 spot;

vec2 field(vec2 p) {
	float near = 99.0;
	float dry = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 along = ends[i].zw - ends[i].xy;
		float h = clamp(dot(p - ends[i].xy, along) / max(dot(along, along), 0.0001), 0.0, 1.0);
		float d = length(p - ends[i].xy - along * h) - mix(sizes[i].x, sizes[i].y, h);
		float k = clamp(0.5 + 0.5 * (near - d) / melt, 0.0, 1.0);
		near = mix(near, d, k) - melt * k * (1.0 - k);
		dry = mix(dry, dryness[i], k);
	}
	return vec2(near, dry);
}

float wobble(vec2 p) {
	return (noise2(p * 1.1 + 40.0) - 0.5) * 0.5 + (noise2(p * 2.6 + 90.0) - 0.5) * 0.18;
}

float dome(float away) {
	float inside = clamp(-away / shoulder, 0.0, 1.0);
	return sqrt(inside * (2.0 - inside));
}

vec4 bubble(vec2 at, float size, float pace, float seed) {
	vec4 sum = vec4(0.0);
	vec2 grid = at / size;
	vec2 home = floor(grid - 0.5);
	for (int k = 0; k < 4; k++) {
		vec2 cell = home + vec2(float(k & 1), float(k >> 1)) + 300.0;
		float beat = TIME * pace * (0.6 + 0.8 * hash2(cell + seed)) + hash2(cell) * 9.0;
		float turn = mod(floor(beat), 64.0);
		float age = fract(beat);
		if (hash2(cell + vec2(turn, seed)) > 0.55) {
			continue;
		}
		vec2 middle = cell - 300.0 + 0.3 + 0.4 * vec2(hash2(cell + vec2(turn, 7.0)), hash2(cell + vec2(3.0, turn)));
		vec2 way = (grid - middle) * size;
		float gap = length(way);
		float wide = size * (0.16 + 0.12 * hash2(cell + vec2(turn, 29.0)));
		if (age < 0.72) {
			float grown = wide * smoothstep(0.0, 0.6, age);
			float inside = step(gap, grown);
			sum.xy += way / max(grown, 0.001) * inside;
			sum.z = max(sum.z, inside);
			sum.w = max(sum.w, inside * smoothstep(grown * 0.74, grown * 0.9, gap));
		} else {
			float since = (age - 0.72) / 0.28;
			float off = abs(gap - wide * (1.0 + since * 0.7));
			sum.w = max(sum.w, smoothstep(0.035, 0.015, off) * (1.0 - since));
		}
	}
	return sum;
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec2 here = field(spot);
	VERTEX.y += dome(here.x + wobble(spot)) * thick * (1.0 - 0.75 * here.y);
}

void fragment() {
	vec2 here = field(spot);
	if (here.x > WOBBLES) {
		discard;
	}
	float bend = wobble(spot);
	float away = here.x + bend;
	float dry = here.y;
	float cracks = abs(noise2(spot * 2.4 + 17.0) - 0.5) + 0.35 * abs(noise2(spot * 5.5 + 3.0) - 0.5);
	float holes = smoothstep(0.55, 1.0, dry) * 0.42;
	if (away > 0.0 || cracks < holes * 0.5 || noise2(spot * 1.9 + 60.0) < holes) {
		discard;
	}
	float high = dome(away);
	float gap = 0.06;
	vec2 slope = vec2(0.0);
	if (away > -shoulder - 0.15) {
		slope = vec2(dome(field(spot + vec2(gap, 0.0)).x + bend) - high, dome(field(spot + vec2(0.0, gap)).x + bend) - high) / gap;
	}
	float lazy = noise2(spot * 0.7 + vec2(TIME * 0.06, -TIME * 0.045));
	float fold = noise2(spot * 1.25 + lazy * 2.4 + vec2(-TIME * 0.05, TIME * 0.04));
	vec2 lump = vec2(layered_noise(spot * 1.5 + lazy * 1.8 + fold + 31.0), layered_noise(spot.yx * 1.5 - lazy * 1.8 + fold + 73.0)) - 0.5;
	vec4 pop = vec4(0.0);
	if (high >= 0.75 && dry < 0.4) {
		pop = (bubble(spot, 1.15, 0.11, 3.0) + bubble(spot + 31.7, 0.55, 0.17, 17.0)) * (1.0 - smoothstep(0.1, 0.4, dry));
	}
	pop.zw = min(pop.zw, vec2(1.0));
	vec3 up = normalize(vec3(-slope.x * 0.55 - lump.x * 1.25 * (1.0 - dry) + pop.x * 0.9, 1.0, -slope.y * 0.55 - lump.y * 1.25 * (1.0 - dry) + pop.y * 0.9));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);

	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float glint = dot(up, normalize(normalize(SHINE_FROM) + vec3(view.x, max(view.y, 0.25), view.z)));
	float gloss = smoothstep(0.990, 0.994, glint) * (1.0 - smoothstep(0.0, 0.35, dry));

	vec3 paint = mix(body.rgb, deep.rgb, smoothstep(0.44, 0.52, fold) * 0.75);
	paint = mix(paint, light.rgb, smoothstep(0.62, 0.66, fold) * 0.6);
	paint = mix(paint, light.rgb, pop.z * 0.55);
	paint = mix(paint, rim.rgb, pop.w * 0.75);
	float edge = smoothstep(0.02, 0.07, -away) * (1.0 - smoothstep(0.13, 0.22, -away));
	paint = mix(paint, deep.rgb * 0.6, 1.0 - smoothstep(0.02, 0.07, -away));
	paint = mix(paint, rim.rgb, edge * 0.85);
	paint = mix(paint, wet.rgb, gloss * 0.85);
	paint = mix(paint, crust.rgb * mix(0.62, 1.08, smoothstep(0.02, 0.10, cracks)), smoothstep(0.0, 0.55, dry));
	ALBEDO = paint;
	ROUGHNESS = 0.62;
	SPECULAR = 0.2;
	ALPHA = mix(0.90, 0.98, high);
}
