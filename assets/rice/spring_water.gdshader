shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

#include "res://assets/rice/sky_mirror.gdshaderinc"
#include "res://assets/rice/water_bed.gdshaderinc"
#include "res://assets/rice/water_rings.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.06, 0.13, 0.12);
uniform vec3 shallow : source_color = vec3(0.17, 0.24, 0.18);
uniform vec3 foam : source_color = vec3(0.78, 0.84, 0.8);
uniform float murk : hint_range(0.0, 1.0) = 0.3;
uniform float mirror : hint_range(0.0, 1.0) = 0.6;
uniform float scum : hint_range(0.0, 1.0) = 0.0;
uniform vec3 scum_look : source_color = vec3(0.36, 0.38, 0.13);
uniform float fixed_depth = 0.0;
uniform int fall_count = 0;
uniform vec3 falls[9];
uniform int big_falls = 9;
uniform float bubbles : hint_range(0.0, 1.0) = 0.0;

instance uniform float spread = 10000.0;
instance uniform vec2 inflow = vec2(0.0);
instance uniform vec4 mouth = vec4(0.0);
instance uniform vec2 pipe = vec2(0.0);
instance uniform float thick : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;

float grain(ivec2 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float(n >> 8u) / 16777215.0;
}

vec4 bubble(vec2 at, float size, float pace, float seed) {
	vec4 sum = vec4(0.0);
	vec2 grid = at / size;
	ivec2 home = ivec2(floor(grid - 0.5));
	for (int k = 0; k < 4; k++) {
		ivec2 cell = home + ivec2(k & 1, k >> 1);
		float beat = TIME * pace * (0.6 + 0.8 * grain(cell + ivec2(int(seed), 91))) + grain(cell) * 9.0;
		int turn = int(floor(beat));
		float age = fract(beat);
		if (grain(cell + ivec2(turn, int(seed))) > 0.62) {
			continue;
		}
		vec2 spot = vec2(cell) + 0.25 + 0.5 * vec2(grain(cell + ivec2(turn, 7)), grain(cell + ivec2(3, turn)));
		vec2 way = (grid - spot) * size;
		float gap = length(way);
		vec2 out_way = way / (gap + 0.004);
		float wide = size * 0.13 * (0.5 + grain(cell + ivec2(turn, 29)));
		float grown = wide * smoothstep(0.0, 0.5, age);
		if (age < 0.62) {
			float dome = smoothstep(grown, grown * 0.8, gap);
			sum.xy -= out_way * dome * (gap / max(grown, 0.001)) * 1.1;
			sum.z = max(sum.z, dome);
			sum.w = max(sum.w, smoothstep(0.016, 0.004, abs(gap - grown)) * step(0.02, grown));
		} else {
			float since = (age - 0.62) / 0.38;
			float off = gap - wide - since * size * 0.5;
			sum.xy += out_way * sin(off * 30.0) * exp(-off * off * 220.0) * (1.0 - since) * 0.45;
			sum.w = max(sum.w, smoothstep(0.02, 0.0, abs(off)) * (1.0 - since) * 0.5);
		}
	}
	return sum;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world.xz;
	vec2 drift = vec2(TIME * 0.006, TIME * 0.004);
	vec2 lazy = texture(sea_noise, at * 0.05 - drift).ba - 0.5;
	float web = texture(sea_noise, at * 0.16 + lazy * 0.25 + drift).r;
	float wide = texture(sea_noise, at * 0.11 + lazy * 0.2 - drift * 1.4).g;
	float fine = texture(sea_noise, at * 0.62 + lazy * 0.2 + drift * 3.0).g;
	float over = water_over(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, world.y);
	if (fixed_depth > 0.0) {
		over = fixed_depth;
	}
	if (pipe.x != 0.0) {
		vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
		vec3 off = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz - vec3(pipe.x, world.y + 0.045, pipe.y);
		if (length(off.xy) < 0.152 && abs(off.z) < 1.8) {
			over = max(over, 0.2);
		}
	}
	float edge_foam = 0.0;
	if (spread < 5000.0) {
		float since = spread - distance(at, inflow) - (web * 0.9 + fine * 0.7);
		if (since < 0.0) {
			discard;
		}
		float torn = texture(sea_noise, vec2(atan(at.y - inflow.y, at.x - inflow.x) * 0.9, since * 0.12 + TIME * 0.15)).g;
		edge_foam = max(smoothstep(1.1, 0.35, since) * (0.65 + 0.35 * fine), smoothstep(5.0, 0.8, since) * smoothstep(0.5, 0.66, torn * 0.65 + fine * 0.35) * 0.85);
		edge_foam = max(edge_foam, smoothstep(3.0, 0.6, distance(at, inflow)) * smoothstep(0.4, 0.56, torn * 0.5 + fine * 0.5) * smoothstep(16.0, 10.0, spread) * 0.9);
	}
	float under = smoothstep(wet_band - 0.012, wet_band + 0.03, over + (fine - 0.5) * 0.045);
	float depth = max(over - wet_band, 0.0);
	vec3 rings = rings_at(at, fine);
	vec4 pop = vec4(0.0);
	if (bubbles > 0.0) {
		pop = (bubble(at, 0.85, 0.16, 3.0) + bubble(at + 31.7, 0.42, 0.24, 17.0)) * bubbles;
	}
	vec2 slope = (texture(sea_noise, at * 0.21 + vec2(TIME * 0.02, 0.0)).ba + texture(sea_noise, at.yx * 0.33 - vec2(TIME * 0.025, 0.0)).ba - 1.0) * 0.12 + rings.xy + pop.xy;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	float churn = 0.0;
	for (int i = 0; i < fall_count; i++) {
		vec2 way = at - falls[i].xy;
		float gap = length(way) * (i < big_falls ? 1.0 : 2.4);
		if (gap < 2.6 && abs(world.y - falls[i].z) < 0.2) {
			churn = max(churn, smoothstep(0.85, 0.1, gap + (fine - 0.5) * 0.5));
			slope += way / (gap + 0.05) * sin(gap * 14.0 - TIME * 9.0) * exp(-gap * 1.5) * 0.35;
		}
	}
	up = normalize(vec3(-slope.x, 1.0, -slope.y));
	rings.z = max(rings.z, edge_foam);
	rings.z = max(rings.z, churn * smoothstep(0.85 - churn * 0.6, 1.15 - churn * 0.6, web * 0.4 + texture(sea_noise, at * 1.3 - vec2(TIME * 0.4, TIME * 0.21)).g * 0.75));
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 back = reflect(-view, up);
	back.y = abs(back.y);
	float grazing = 1.0 - clamp(dot(view, up), 0.0, 1.0);

	float push = clamp(length(rings.xy) * 1.6, 0.0, 1.0);
	float edge = smoothstep(0.16, 0.0, depth) * 0.25;
	float skin = scum > 0.0 ? smoothstep(1.0 - scum, 1.07 - scum, wide * 0.62 + web * 0.22 + fine * 0.16 + edge - push * 0.5) * under : 0.0;
	float froth = clamp(max(rings.z, smoothstep(0.05, 0.0, depth) * smoothstep(0.5, 0.75, fine) * 0.3), 0.0, 1.0) * under;
	float shine = mirror * (0.05 + 0.95 * pow(grazing, 3.5)) * (1.0 - froth) * mix(1.0, 0.25, skin) * under;
	vec3 color = mix(shallow, deep, smoothstep(0.02, 0.45, depth)) * (0.8 + 0.4 * smoothstep(0.3, 0.7, wide));
	color = mix(color, scum_look * (0.55 + 0.75 * fine) * (0.8 + 0.3 * web), skin);
	color = mix(color, scum_look * 1.25, pop.z * 0.55);
	color = mix(color, foam * mix(vec3(1.0), scum_look * 2.0, scum), max(froth, pop.w * 0.55));
	float body = mix(0.3 + murk * 0.55, 0.8 + murk * 0.19, smoothstep(0.0, 0.45, depth));
	body = mix(body, 1.0, thick);
	body = max(max(body, froth), max(skin * 0.97, pop.z * 0.9));
	float film = smoothstep(-0.01, wet_band, over) * (0.6 + (fine - 0.5) * 0.5);
	float shown = 1.0;
	if (dot(mouth.zw, mouth.zw) > 0.0) {
		float out_there = clamp(dot(at - mouth.xy, mouth.zw), 0.0, 1.0);
		shown = smoothstep(1.0, 0.0, out_there + out_there * (1.0 - out_there) * (fine - 0.5) * 3.0);
	}
	ALPHA = mix(film, mix(body, 1.0, shine), under) * shown;
	ALBEDO = mix(wet_ground, color, under) * (1.0 - shine);
	EMISSION = mirrored(back) * shine;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}
