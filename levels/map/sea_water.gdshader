shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, world_vertex_coords;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

#include "res://levels/map/sea_waves.gdshaderinc"
#include "res://levels/map/sky_air.gdshaderinc"

group_uniforms foam;
uniform float whitecaps : hint_range(0.0, 1.0, 0.05) = 0.8;
uniform float foam_width : hint_range(0.0, 1.0, 0.01) = 0.12;
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);

group_uniforms colors;
uniform vec3 shallow_color : source_color = vec3(0.41, 0.82, 0.85);
uniform vec3 deep_color : source_color = vec3(0.05, 0.3, 0.56);
uniform vec3 crest_color : source_color = vec3(0.45, 0.85, 0.92);
uniform vec3 wet_sand : source_color = vec3(0.3, 0.22, 0.12);
uniform float shallow_alpha : hint_range(0.0, 1.0, 0.05) = 0.55;
uniform float deep_depth = 1.3;
uniform float glitter : hint_range(0.0, 2.0, 0.05) = 1.0;
uniform float mirror : hint_range(0.0, 1.0, 0.05) = 0.75;

group_uniforms horizon;
uniform float haze_from = 450.0;
uniform float haze_to = 3300.0;

group_uniforms;
uniform vec4 fog_look = vec4(0.0);
uniform vec2 fog_reach = vec2(0.0);
uniform float air_energy = 1.0;
uniform vec4 ripples[12];
uniform vec4 splash = vec4(0.0);
uniform float clock = -1.0;

const float CELL = 0.5;
const float REACH = 64.0;
const float LEVELS = 7.0;
const float JITTER = 0.55;

varying vec3 world_pos;
varying vec2 still;
varying vec4 swell;
varying vec4 force;
varying vec4 surf;
varying vec2 away;
varying float face;
varying float bed;
varying float white;
varying float thin;

vec2 spot(ivec2 key, float size) {
	return (vec2(key) + (vec2(hash(key), hash(key + ivec2(7919, 104729))) - 0.5) * JITTER * size) * CELL;
}

void vertex() {
	vec2 middle = NODE_POSITION_WORLD.xz;
	float rest = NODE_POSITION_WORLD.y;
	float level = round(VERTEX.y - rest);
	float size = exp2(level);
	float cell = CELL * size;
	vec2 eye = CAMERA_POSITION_WORLD.xz;
	vec2 local = VERTEX.xz - middle;
	vec2 p;
	if (level >= LEVELS) {
		p = local + eye;
		cell = 1000.0;
	} else {
		ivec2 key = ivec2(round(eye / (cell * 2.0))) * int(size) * 2 + ivec2(round(local)) * int(size);
		ivec2 coarse = key - (key & ivec2(int(size)));
		vec2 off = abs(vec2(key) * CELL - eye) / cell;
		float blend = clamp((max(off.x, off.y) - REACH * 0.68) / (REACH * 0.23), 0.0, 1.0);
		p = mix(spot(key, size), spot(coarse, size * 2.0), blend);
		cell *= 1.0 + blend;
	}
	float t = clock < 0.0 ? TIME : clock;
	bed = 0.9;
	still = p;
	vec4 shore = shore_at(p);
	vec3 field = field_at(p);
	float far_out = seaward(p, shore.g);
	float d = mix(shore.g, field.r, far_out);
	surf = vec4(shore.g, 0.0, 0.0, 0.0);
	vec2 inward = to_shore(p);
	away = mix(-inward, field.gb, far_out);
	face = mix(mix(0.6, 1.0, clamp(dot(inward, wind()) + 0.4, 0.0, 1.0)) * smoothstep(0.25, 0.7, length(inward)), 1.0, far_out);
	vec2 near = textureLod(sea_noise, turned(p, 0.4) / 760.0 + drift(wind() * 0.9, 760.0, t), 0.0).ba;
	vec3 wide = textureLod(sea_noise, turned(p, -0.9) / 1310.0 + drift(wind() * 1.7, 1310.0, t), 0.0).gba;
	force = vec4(wide.y, near.x, near.y, wide.z);
	float turn = shore_turn(p, d, t);
	d += ((wide.z - 0.5) * 14.0 + (textureLod(sea_noise, turned(p, 1.7) / 3700.0, 0.0).b - 0.5) * 42.0) * clamp((d - 20.0) / 140.0, 0.0, 1.0);
	swell = vec4(d, turn, mix(1.0, mix(0.35, 1.35, wide.x), gusts), -shore.r);
	vec3 move = vec3(0.0);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p.x, rest, p.y, 1.0);
	vec2 room = (cell * 2.0 + 7.0) * vec2(abs(PROJECTION_MATRIX[0][0]), abs(PROJECTION_MATRIX[1][1])) + max(clip.w, 0.0) * 1.05;
	if (clip.w > -cell * 2.0 - 7.0 && abs(clip.x) < room.x && abs(clip.y) < room.y && shore.g > -9.0 - cell * 1.5) {
		Water w = water(p, d - max(cell - 1.0, 0.0) * 1.5 * (1.0 - far_out), away, swell.y, force, swell.z, swell.w, face, cell, t);
		move = vec3(w.push.x, w.height, w.push.y);
		float beach = (1.0 - smoothstep(48.0, 66.0, shore.g)) * (1.0 - smoothstep(1.6, 3.2, cell));
		if (beach > 0.0) {
			float part = fract(turn);
			float swash = (wash_shape(part) * wave_size(int(floor(turn)), p) - 0.1 * smoothstep(0.5, 0.95, part) * (1.0 - smoothstep(0.95, 1.0, part))) * wash_height * 1.25;
			move.y += swash * (1.0 - smoothstep(0.0, 9.0, shore.g)) * beach * shore.a;
			surf.z = turn;
			surf.w = beach * shore.a;
		}
		move *= mix(shore.a, 1.0, smoothstep(6.0, 9.0, shore.g));
		if (CAMERA_POSITION_WORLD.y > rest) {
			move.y = min(move.y, mix(max(CAMERA_POSITION_WORLD.y - rest - 0.5, 0.0), 9.0, smoothstep(1.5, 6.0, distance(p, eye))));
		}
		bed = move.y - shore.r;
	}
	surf.y = rest + move.y;
	float film = 0.0;
	if (surf.w > 0.0) {
		film = max(min(shore.r + 0.1, wash_height * 1.4 + 0.12) - move.y, 0.0) * smoothstep(3.0, 0.5, shore.g) * surf.w;
	}
	world_pos = vec3(p.x + move.x, surf.y + film, p.y + move.z);
	VERTEX = world_pos;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
	POSITION.z = max(POSITION.z, POSITION.w * 0.0000001);
}

float noise_at(vec2 uv, float tile, float foot) {
	return textureLod(sea_noise, uv, log2(max(foot * 512.0 / tile, 1.0))).g;
}

float shine_of(vec3 normal, vec3 view, vec3 way, float power) {
	return pow(clamp(dot(normal, normalize(view + way)), 0.0, 1.0), power);
}

void fragment() {
	float t = clock < 0.0 ? TIME : clock;
	float rest = NODE_POSITION_WORLD.y;
	vec2 p = world_pos.xz;
	float dist = length(VERTEX);
	vec2 px = dFdx(p);
	vec2 py = dFdy(p);
	float foot = max(length(px), length(py));
	float thick = max(min(length(px), length(py)), foot * 0.18);
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec3 floor_pos = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	float depth = surf.y - floor_pos.y;
	float far_out = smoothstep(16.0, 24.0, surf.x);
	float open = smoothstep(9.0, 46.0, swell.x);
	float deepness = mix(smoothstep(0.0, deep_depth, max(bed, 0.0)) * 0.62, 1.0, smoothstep(9.0, 48.0, surf.x));

	Water w = water(still, swell.x, away, swell.y, force, swell.z, swell.w, face, thick * 2.0, t);

	vec2 blow = wind();
	float torn = texture(sea_noise, turned(p, 0.5) / 27.0 + drift(blow * 0.15, 27.0, t)).g;
	float mid = noise_at(turned(p, -0.8) / 9.7, 9.7, thick);
	vec2 bent = p + (vec2(torn, mid) - 0.5) * 1.3;
	float web = texture(sea_noise, bent / 13.0).r * 0.62 + texture(sea_noise, turned(bent, 1.1) / 5.9).r * 0.38;
	vec2 chop = texture(sea_noise, turned(p, 0.3) / 31.0 - drift(vec2(0.8, 0.5), 31.0, t)).ba - 0.5;
	if (thick < 0.5) {
		chop += (textureLod(sea_noise, turned(p, -1.2) / 11.0 + drift(vec2(0.5, -0.7), 11.0, t), log2(max(thick * 46.0, 1.0))).ba - 0.5) * 0.6 * smoothstep(0.5, 0.3, thick);
	}

	vec2 arm = still - MIDDLE;
	float around = atan(arm.y, arm.x) / TAU;
	float inbound = turns(6.0 / 96.0, t);
	float brush = noise_at(vec2(swell.x / 96.0 + inbound + (force.x - 0.5) * 0.06 + around * 6.0, around * 13.0), 96.0, thick);
	brush = brush * 0.6 + noise_at(vec2(swell.x / 41.0 + turns(5.0 / 41.0, t) + (force.y - 0.5) * 0.12 - around * 15.0, around * 24.0 + 0.3), 41.0, thick) * 0.4;

	float crest = w.crest;
	float fresh = smoothstep(0.46, 0.58, w.foam.x + (torn * 0.25 + mid * 0.35 + web * 0.4 - 0.55) * 1.6 * smoothstep(0.0, 0.2, w.foam.x));
	float amount = clamp(w.foam.y * 1.15 + (torn - 0.5) * 0.7 * smoothstep(0.0, 0.25, w.foam.y), 0.0, 1.0);
	float lace = smoothstep(1.0 - amount * 0.52, 1.12 - amount * 0.52, web) * smoothstep(0.05, 0.3, amount);
	float foam = max(fresh, lace * 0.85) * mix(whitecaps, 1.0, 1.0 - open);

	float wet = 0.0;
	if (surf.w > 0.0 && surf.x < 12.0) {
		float turn = surf.z;
		float s = fract(turn);
		int count = int(floor(turn));
		float top = wash_height * 1.25;
		float height = floor_pos.y - rest + (mid - 0.5) * 0.05;
		float now = wave_size(count, p) * top;
		float before = wave_size(count - 1, p) * top;
		float last = wave_size(count - 2, p) * top;
		wet = max(wet, smoothstep(0.01, -0.03, height - now * smoothstep(0.0, 0.2, s)) * (1.0 - 0.45 * smoothstep(0.2, 1.0, s)));
		wet = max(wet, smoothstep(0.01, -0.03, height - before) * (0.55 - 0.4 * s));
		wet = max(wet, smoothstep(0.01, -0.03, height - last) * (0.15 - 0.15 * s));
		wet *= surf.w * step(-9.0, surf.x);
		float left = smoothstep(0.75, 0.0, s) * smoothstep(0.0, 0.1, s) * smoothstep(7.0, 0.0, surf.x);
		foam = max(foam, smoothstep(1.02 - left * 0.62, 1.1 - left * 0.62, web) * 0.9 * step(0.0, depth));
	}
	float edge = foam_width * mix(0.25, 1.1, torn) * (1.0 + 2.2 * crest * open);
	float line = 1.0 - smoothstep(edge * 0.6, edge + 0.004 + min(foot, 1.0) * 0.05, depth - 0.03 + (mid - 0.5) * edge * 0.9);
	foam = max(foam, line * (1.0 - smoothstep(90.0, 220.0, dist)) * step(0.000001, raw));

	float under = max(smoothstep(0.0, 0.012 + min(foot, 0.4) * 0.05, depth - (torn * 0.6 + mid * 0.4) * 0.05), far_out);
	for (int i = 0; i < 12 && dist < 40.0; i++) {
		if (ripples[i].w > 0.0) {
			float ring = distance(p, ripples[i].xy) + (mid - 0.5) * 0.12;
			float wide = ripples[i].z;
			foam = max(foam, smoothstep(0.02 + 0.07 * ripples[i].w, 0.01, abs(ring - wide)) * smoothstep(0.3, 0.55, mid + ripples[i].w * 0.35) * ripples[i].w * 0.75 * under);
		}
	}
	if (splash.w > 0.0) {
		float ring = distance(p, splash.xy) + (mid - 0.5) * 0.35 + (torn - 0.5) * 0.3;
		float body = smoothstep(splash.z + 0.12, splash.z - 0.05, ring) * smoothstep(splash.z * 0.35, splash.z * 0.85, ring + splash.w * splash.z * 0.8);
		foam = max(foam, body * smoothstep(1.02 - splash.w * 0.9, 1.12 - splash.w * 0.9, web + 0.25) * under);
	}
	foam = clamp(foam, 0.0, 1.0) * under;

	float rough = (0.05 + 0.1 * (1.0 - open)) * (1.0 - smoothstep(0.4, 3.0, thick));
	vec2 slope = w.slope * mix(0.35, 1.0, under) + chop * rough * 1.6;
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	normal = normalize(mix(vec3(0.0, 1.0, 0.0), normal, under));

	float shoreward = clamp(dot(slope, away) * 1.9, -1.0, 1.0);
	vec3 trough = deep_color * mix(vec3(1.0), vec3(0.62, 0.74, 0.86), open);
	vec3 color = mix(shallow_color, deep_color, deepness);
	color = mix(color * mix(1.0, 0.8, open), trough, open * (1.0 - smoothstep(0.02, 0.3, crest + (brush - 0.5) * 0.5)));
	color = mix(color, crest_color, smoothstep(0.24, 0.95, crest + (brush - 0.5) * 0.34) * 0.66);
	color = mix(color, crest_color, smoothstep(0.55, 0.8, brush) * 0.16 * open);
	color *= 1.0 + shoreward * 0.22 * open;
	if (thick < 0.4) {
		vec2 dab = textureLod(sea_noise, turned(p, 2.3) / 5.3 + drift(vec2(-0.35, 0.3), 5.3, t), log2(max(thick * 97.0, 1.0))).ba - 0.5;
		color *= 1.0 + (dot(chop, vec2(0.75, 0.6)) * 0.5 + dot(dab, vec2(-0.6, 0.7)) * 0.22) * (1.0 - smoothstep(0.03, 0.4, thick));
	}

	float haze = smoothstep(haze_from, haze_to, dist);
	haze = 1.0 - (1.0 - haze) * (1.0 - haze);
	haze = max(haze, 0.6 * exp(-20.0 * clamp(view.y, 0.0, 1.0)) * smoothstep(60.0, 400.0, dist) * (1.0 - foam));

	float close = 1.0 - smoothstep(0.004, 0.05, foot);
	float grain = close > 0.0 ? textureLod(sea_noise, turned(p, 1.9) / 3.1 + (vec2(mid, torn) - 0.5) * 0.12, log2(max(foot * 165.0, 1.0))).g : 0.5;
	float cream = mid * 0.45 + web * 0.35 + torn * 0.2;
	cream = mix(cream, cream * 0.6 + grain * 0.4, close);
	vec3 bubbles = foam_color * mix(vec3(0.62, 0.8, 0.89), vec3(1.0), smoothstep(0.38, 0.58, cream));
	float holes = close * smoothstep(0.36, 0.26, grain * 0.6 + web * 0.4) * (1.0 - line);
	foam *= 1.0 - holes * 0.7;
	color = mix(color, bubbles, foam);

	float body = mix(mix(0.2, shallow_alpha, smoothstep(0.0, 0.12, depth)), 1.0, smoothstep(0.1, 0.9, depth));
	body = mix(body, 1.0, max(far_out, foam));
	color = mix(wet_sand, color, under);
	ALPHA = mix(wet * 0.55, body, under);

	vec3 calm = normalize(mix(normal, vec3(0.0, 1.0, 0.0), 0.35));
	vec3 back = reflect(-view, calm);
	back.y = abs(back.y);
	float bare = (1.0 - foam) * under;
	float fresnel = (0.03 + 0.97 * pow(1.0 - clamp(dot(calm, view), 0.0, 1.0), 4.0)) * mirror * bare;
	vec3 glow = fresnel > 0.002 ? air(back) * fresnel : vec3(0.0);

	vec2 flick = chop * mix(0.5, 0.05, smoothstep(0.03, 0.22, thick)) + slope * 0.45;
	float grand = smoothstep(0.3, 2.0, thick);
	float broken = smoothstep(0.44, 0.58, brush);
	flick += vec2(brush - 0.5, 0.5 - brush) * 0.22 * grand;
	vec3 glass = normalize(vec3(-flick.x, 1.0, -flick.y));
	float day = smoothstep(-0.06, 0.04, sun_way.y);
	vec3 key_way = day > 0.0 ? sun_way : moon_way;
	vec3 key_look = day > 0.0 ? sun_look * day : moon_look * 0.6 * smoothstep(-0.02, 0.12, moon_way.y);
	float low = smoothstep(0.6, 0.05, key_way.y);
	float path = shine_of(glass, view, key_way, mix(260.0, 70.0, low));
	float spark = smoothstep(mix(0.42, 0.3, low), mix(0.6, 0.5, low), path) * mix(0.6 + 0.4 * broken, broken, grand);
	glow += key_look * (spark * mix(0.75, 1.25, low) + path * mix(0.03, 0.42, low) * mix(1.0, 0.25 + 0.75 * broken, grand)) * glitter * bare;

	vec3 far_sky = haze > 0.0 ? air(normalize(vec3(-view.x, 0.0001, -view.z))) : vec3(0.0);
	ALBEDO = color * (1.0 - haze) * (1.0 - fresnel);
	EMISSION = mix(glow, far_sky, haze) * air_energy;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	white = foam;
	thin = crest * bare * (1.0 - haze);

	float mist = 1.0 - exp(-dist * fog_reach.x);
	FOG = vec4(fog_look.rgb, mix(mist, fog_reach.y * step(0.0000001, fog_reach.x), haze));
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.6)) * 0.5 + 0.5, 0.0, 1.0), 3.0) * thin;
	vec3 plain = vec3(dot(LIGHT_COLOR, vec3(0.3, 0.55, 0.15)));
	DIFFUSE_LIGHT += (facing * 0.88 + 0.12 + through * 1.4) * ATTENUATION * mix(plain, LIGHT_COLOR, mix(0.35, 0.7, white)) / PI;
}
