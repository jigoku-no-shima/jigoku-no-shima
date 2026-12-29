shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://cine/kit/flame_fire.gdshaderinc"
#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

const int POINTS = 24;
const int MOST_STEPS = 52;
const float REACH = 1.45;
const float FLOW = 3.6;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float clock = 0.0;
const float BRIGHT = 1.5;
const float KERNEL = 0.25;
const float ROUGH = 0.6;
const float DARK = 0.4;
const float GAIN = 3.2;
const float WEAR = 1.05;
const float PULL = 0.4;
uniform vec4 line[POINTS];
uniform vec4 state[POINTS];
uniform vec3 side[POINTS];

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 ray = normalize(spot - eye);
	vec4 solid = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
	float wall = length(solid.xyz / solid.w);
	int first = POINTS;
	int last = -1;
	float along = 1e9;
	float end = 0.0;
	for (int i = 0; i < POINTS - 1; i++) {
		vec3 way = line[i + 1].xyz - line[i].xyz;
		vec3 from = line[i].xyz - eye;
		float wide = max(line[i].w, line[i + 1].w) * REACH;
		float ww = max(dot(way, way), 1e-6);
		float wr = dot(way, ray);
		float part = clamp((dot(from, ray) * wr - dot(from, way)) / max(ww - wr * wr, ww * 1e-4), 0.0, 1.0);
		vec3 near = from + way * part;
		float deep = dot(near, ray);
		vec3 gap = near - ray * deep;
		if (dot(gap, gap) < wide * wide) {
			first = min(first, i);
			last = i;
			float a = dot(from, ray);
			float b = a + wr;
			along = min(along, min(a, b) - wide);
			end = max(end, max(a, b) + wide);
		}
	}
	if (last < 0) {
		discard;
	}
	along = max(along, 0.05);
	end = min(end, wall);
	vec3 light = vec3(0.0);
	float clear = 1.0;
	float dice = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	for (int k = 0; k < MOST_STEPS; k++) {
		if (along > end || clear < 0.03) {
			break;
		}
		vec3 p = eye + ray * along;
		float inside = -1e9;
		float gap = 1e9;
		float total = 0.0;
		float girth = 0.0;
		vec4 mood = vec4(0.0);
		vec3 off = vec3(0.0);
		vec3 right = vec3(0.0);
		vec3 back = vec3(0.0);
		for (int i = first; i <= last; i++) {
			vec3 way = line[i + 1].xyz - line[i].xyz;
			vec3 from = p - line[i].xyz;
			float part = clamp(dot(from, way) / max(dot(way, way), 1e-6), 0.0, 1.0);
			vec3 away = from - way * part;
			float wide = max(mix(line[i].w, line[i + 1].w, part), 1e-4);
			float far = length(away);
			float here = 1.0 - far / wide;
			inside = max(inside, here);
			gap = min(gap, far - wide * REACH);
			float weight = exp(clamp(here, -6.0, 1.0) * 7.0);
			total += weight;
			girth += wide * weight;
			mood += mix(state[i], state[i + 1], part) * weight;
			off += away / wide * weight;
			right += mix(side[i], side[i + 1], part) * weight;
			back += way / max(length(way), 1e-4) * weight;
		}
		mood /= total;
		girth /= total;
		off /= total;
		if (gap > 0.0) {
			along += max(gap, girth * 0.14) * (k == 0 ? mix(0.85, 1.0, dice) : 1.0);
			continue;
		}
		float pace = max(girth * 0.12, (end - along) / float(MOST_STEPS - k));
		float flow = mood.x * 1.35 - clock * FLOW;
		right = normalize(right);
		back = normalize(back);
		vec3 up = normalize(cross(right, back));
		vec2 lick = (vec2(noise2(vec2(flow * 0.85, 3.7)), noise2(vec2(flow * 0.85, 9.1))) - 0.5) * min(mood.x, 2.4) * 0.45;
		off += right * lick.x + up * lick.y;
		vec2 across = vec2(dot(off, right), dot(off, up));
		float tongues = noise3(vec3(across * 2.2, flow * PULL));
		float flicker = noise3(vec3(across * 4.4 + 7.0, flow * 1.5));
		float n = (tongues * 0.7 + flicker * 0.3 - 0.5) * 1.7;
		float body = 1.0 - length(off) + n * mix(ROUGH, GAIN, mood.w) - mood.w * WEAR;
		float thick = smoothstep(0.0, 0.2 + 0.7 * mood.w, body) * smoothstep(0.05, 0.45, mood.y) * (1.0 - 0.9 * mood.w * abs(dot(ray, back)));
		if (thick > 0.002) {
			float fold = 1.0 - smoothstep(0.0, 0.2, abs(flicker - 0.5));
			float heat = clamp(min(body, 1.0) * mood.y * mix(1.5, 0.8, mood.w) - fold * DARK * (1.0 - 0.6 * mood.w) + max(1.0 - 1.3 * length(off), 0.0) * (1.0 - mood.w) * (1.0 - mood.w) * mood.y * KERNEL, 0.0, 1.0);
			vec3 glow = mix(mix_red(fringe, turning_fringe, red_fringe, mood.z), mix_red(flame, turning_flame, red_flame, mood.z), smoothstep(0.05, 0.42, heat));
			glow = mix(glow, mix_red(core, turning_core, red_core, mood.z), smoothstep(0.5, 1.0, heat)) * mix(0.9, BRIGHT, heat);
			float hide = 1.0 - exp(-thick * mix(1.3, 6.0, heat) * pace / girth);
			light += glow * hide * clear;
			clear *= 1.0 - hide;
		}
		along += k == 0 ? pace * mix(0.8, 1.0, dice) : pace;
	}
	ALBEDO = light;
	ALPHA = (1.0 - clear) * 0.85;
}
