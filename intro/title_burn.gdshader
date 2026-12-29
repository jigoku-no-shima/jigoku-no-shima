shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/travel/spirit_fire.gdshaderinc"

const float REACH = 12.0;
const float PAD = 14.0;
const float RAGGED = 0.035;
const int TAPS = 36;
const int SPARKS = 22;

uniform sampler2D ink : filter_linear, repeat_disable;
uniform vec2 letters = vec2(568.0, 63.0);
uniform float margin = 96.0;
uniform float clock = 0.0;
uniform float write = 0.0;
uniform float fire = 0.0;
uniform float ember = 0.0;
uniform float shade = 0.0;

vec3 sheet(vec2 p) {
	vec3 s = textureLod(ink, (p + PAD) / (letters + PAD * 2.0), 0.0).rgb;
	return vec3((s.r - 0.5) * REACH * 2.0, s.g, (s.b - 0.5) * 16.0);
}

float wet(vec3 s) {
	float bristle = noise(vec2(s.z * 1.1 + 40.0, s.y * 9.0));
	return write * (1.0 + RAGGED * 4.0) - s.y - bristle * RAGGED;
}

void fragment() {
	vec2 p = UV * (letters + margin * 2.0) - margin;
	float pixel = max(fwidth(p.y), 0.001);
	vec3 s = sheet(p);
	float lead = wet(s);
	float dry = 1.0 - smoothstep(0.0, RAGGED * 3.0, lead);
	float streak = noise(vec2(s.z * 1.7 + 9.0, s.y * 46.0)) * 0.7 + noise(vec2(s.z * 3.9, s.y * 90.0)) * 0.3;
	float body = clamp((s.x - dry * streak * 1.8) / pixel + 0.5, 0.0, 1.0);
	body *= smoothstep(0.0, 0.006, lead) * (1.0 - smoothstep(0.0, 0.12, streak - 1.0 + dry * 0.75));

	float heat = 0.0;
	float aura = 0.0;
	if (fire > 0.0) {
		float gust = noise(vec2(p.x * 0.045 + 5.0, clock * 1.6));
		float tall = 40.0 * fire * (0.25 + 0.95 * gust * gust + 0.35 * noise(vec2(p.x * 0.14, clock * 3.1)));
		float sway = noise(vec2(p.x * 0.05, p.y * 0.045 + clock * 2.3)) - 0.5;
		float curl = noise(vec2(p.x * 0.13 + 3.0, p.y * 0.1 + clock * 3.7)) - 0.5;
		for (int i = 0; i < TAPS; i++) {
			float up = float(i) / float(TAPS - 1);
			if (heat >= 1.0 - up * 0.92) {
				break;
			}
			vec2 q = p + vec2((sway * 26.0 + curl * 11.0) * up, up * tall + 0.5);
			vec3 low = sheet(q);
			if (low.x <= -3.4) {
				continue;
			}
			float lit = smoothstep(-3.4, 1.0, low.x) * smoothstep(0.0, 0.05, wet(low));
			heat = max(heat, lit * (1.0 - up * 0.92));
		}
		float lick = noise(vec2(p.x * 0.17, p.y * 0.075 + clock * 3.3)) * 0.65 + noise(vec2(p.x * 0.4, p.y * 0.17 + clock * 5.2)) * 0.35;
		heat = clamp(heat * 1.25 - lick * (1.15 - heat) * 0.75, 0.0, 1.0) * smoothstep(0.0, 0.15, fire);
		float rim = smoothstep(-4.5, 0.0, s.x) * smoothstep(0.0, 0.05, lead);
		heat = max(heat, rim * (0.22 + 0.4 * lick) * min(fire * 2.0, 1.0));
		float near = clamp(1.0 + s.x / REACH, 0.0, 1.0);
		aura = near * near * near * 0.5 * fire * smoothstep(0.0, 0.1, lead);
	}

	float front = smoothstep(0.0, 0.004, lead) * (1.0 - smoothstep(0.01, 0.075, lead));
	float glowing = clamp(ember * (1.0 - smoothstep(0.2, 2.4, s.x)) + front * 0.85, 0.0, 1.0);
	vec3 paint = mix(vec3(1.0), mix(flame, core, 0.1 + 0.75 * smoothstep(0.2, 2.2, s.x)), glowing);

	vec3 sparks = vec3(0.0);
	if (fire > 0.0) {
		for (int i = 0; i < SPARKS; i++) {
			float turn = clock * mix(0.55, 0.95, hash(ivec2(i, 3))) + hash(ivec2(i, 11));
			int beat = int(floor(turn));
			float age = fract(turn);
			vec2 from = vec2(hash(ivec2(i * 7 + beat, 23)) * letters.x, letters.y * mix(0.15, 0.8, hash(ivec2(i, beat + 41))));
			vec2 at = from + vec2(sin(age * 5.0 + float(i)) * 9.0 + 16.0 * age, -age * mix(60.0, 118.0, hash(ivec2(i, 5))));
			float big = mix(0.9, 2.1, hash(ivec2(i, 71))) * (1.0 - age * 0.7);
			float seen = clamp((big - distance(p, at)) / pixel + 0.5, 0.0, 1.0);
			sparks += mix(flame, core, 0.35) * seen * smoothstep(0.0, 0.1, age) * (1.0 - age);
		}
		sparks *= fire * smoothstep(0.0, 14.0, min(p.y + margin, letters.y + margin - p.y));
	}

	float over = 1.0 - body;
	float dim = shade * smoothstep(-REACH, 0.0, s.x) * smoothstep(0.0, 0.12, lead) * 0.6;
	float cover = max(smoothstep(0.05, 0.5, heat) * 0.9, dim);
	vec3 light = spirit_fire(heat * 0.8) + flame * aura + sparks;
	COLOR = vec4(light * over + paint * body, max(cover * over, body)) * COLOR.a;
}
