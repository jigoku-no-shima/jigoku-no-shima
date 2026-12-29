shader_type sky;

#include "res://levels/map/sky_air.gdshaderinc"

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform sampler2D moon_face : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

uniform vec3 cloud_lit = vec3(1.0);
uniform vec3 cloud_dark = vec3(0.5, 0.6, 0.75);
uniform float cloud_cover : hint_range(0.0, 1.0) = 1.0;
uniform float cloud_drift = 0.0;
uniform float stars : hint_range(0.0, 1.0) = 0.0;
uniform float star_turn = 0.0;
uniform vec3 star_axis = vec3(0.0, -0.2, 0.98);

uniform vec3 fill_top = vec3(0.12, 0.17, 0.26);
uniform vec3 fill_low = vec3(0.39, 0.4, 0.43);
uniform vec3 fill_ground = vec3(0.033, 0.024, 0.016);

float hash(ivec3 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u ^ uint(p.z) * 2798796415u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float(n >> 8u) / 16777215.0;
}

vec3 turned(vec3 v, vec3 axis, float angle) {
	return v * cos(angle) + cross(axis, v) * sin(angle) + axis * dot(axis, v) * (1.0 - cos(angle));
}

vec3 fill(vec3 way) {
	vec3 low = mix(fill_low, mood_low.rgb, mood_low.a);
	float c = acos(clamp(way.y, -1.0, 1.0)) / (PI * 0.5);
	if (c > 1.0) {
		return mix(low, fill_ground, 1.0 - pow(max(2.0 - c, 0.0), 50.0));
	}
	return mix(low, mix(fill_top, mood_top.rgb, mood_top.a), 1.0 - pow(c, 1.0 / 0.15));
}

vec3 star_field(vec3 way, float pixel) {
	vec3 v = turned(way, normalize(star_axis), star_turn);
	vec3 a = abs(v);
	int side = a.x > a.y && a.x > a.z ? (v.x > 0.0 ? 0 : 1) : (a.y > a.z ? (v.y > 0.0 ? 2 : 3) : (v.z > 0.0 ? 4 : 5));
	vec2 uv = side < 2 ? v.yz / a.x : (side < 4 ? v.xz / a.y : v.xy / a.z);
	vec3 sum = vec3(0.0);
	float band = exp(-pow(dot(v, normalize(vec3(0.62, 0.55, -0.56))) * 3.6, 2.0));
	vec3 pole = normalize(vec3(0.62, 0.55, -0.56));
	vec3 start = normalize(cross(pole, vec3(0.0, 1.0, 0.0)));
	vec2 along = vec2(atan(dot(v, cross(pole, start)), dot(v, start)) / TAU * 3.0, dot(v, pole) * 0.62);
	vec3 milk = textureLod(noise, along, 1.0).gba * 0.6 + textureLod(noise, along * vec2(3.0, 2.7) + 0.4, 1.0).gba * 0.4;
	float dust = smoothstep(0.35, 0.75, milk.x * 0.6 + milk.y * 0.4);
	sum += band * (0.25 + 0.75 * dust) * vec3(0.05, 0.065, 0.12);
	for (int layer = 0; layer < 3; layer++) {
		float cells = layer == 0 ? 9.0 : (layer == 1 ? 22.0 : 52.0);
		vec2 grid = uv * cells;
		ivec2 home = ivec2(floor(grid));
		ivec3 key = ivec3(home, side + layer * 8);
		float pick = hash(key);
		float odds = layer == 0 ? 0.3 : (layer == 1 ? 0.5 : mix(0.3, 0.85, band));
		if (pick > odds) {
			continue;
		}
		vec2 at = vec2(hash(key + ivec3(17, 3, 90)), hash(key + ivec3(5, 41, 180))) * 0.7 + 0.15;
		float size = hash(key + ivec3(71, 9, 270));
		float wide = (layer == 0 ? mix(0.0026, 0.0044, size * size) : (layer == 1 ? mix(0.0015, 0.0024, size) : 0.0012));
		vec2 off = (fract(grid) - at) / cells;
		float away = length(off);
		float real = max(wide, pixel * 0.8);
		float shine = smoothstep(real, real * 0.35, away) * (wide * wide) / (real * real);
		float beat = 0.72 + 0.28 * sin(TIME * mix(1.2, 3.6, size) + pick * 60.0);
		if (layer == 0 && size > 0.55) {
			vec2 arm = abs(off);
			float ray = max(smoothstep(wide * 0.5, 0.0, arm.x) * smoothstep(wide * 5.0, 0.0, arm.y), smoothstep(wide * 0.5, 0.0, arm.y) * smoothstep(wide * 5.0, 0.0, arm.x));
			shine = max(shine, ray * 0.7 * beat);
		}
		vec3 tint = mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.86, 0.66), hash(key + ivec3(33, 77, 360)));
		sum += tint * shine * beat * (layer == 0 ? 1.0 : (layer == 1 ? 0.62 : 0.34));
	}
	return sum;
}

vec4 cloud_at(vec2 uv, vec3 light, float lift) {
	vec2 wrapped = vec2(fract(uv.x + 0.5) - 0.5, uv.y);
	vec2 other = vec2(fract(uv.x), uv.y);
	vec2 dx = abs(dFdx(wrapped.x)) < abs(dFdx(other.x)) ? dFdx(wrapped) : dFdx(other);
	vec2 dy = abs(dFdy(wrapped.x)) < abs(dFdy(other.x)) ? dFdy(wrapped) : dFdy(other);
	vec4 puff = textureGrad(clouds, uv, dx, dy);
	vec3 bump = vec3(puff.rg * 2.0 - 1.0, 0.0);
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.0));
	float lit = dot(bump, light) * 0.5 + 0.5;
	vec2 brush = texture(noise, uv * vec2(9.0, 2.6)).gb - 0.5;
	lit = lit * 0.6 + puff.b * 0.42 + brush.x * 0.22 + lift;
	float tone = smoothstep(0.4, 0.46, lit) * 0.4 + smoothstep(0.56, 0.61, lit) * 0.35 + smoothstep(0.72, 0.77, lit) * 0.25;
	return vec4(tone, puff.b, lit, puff.a);
}

void sky() {
	vec3 way = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		COLOR = fill(way);
	} else {
		vec3 plain = air(way);
		vec3 color = plain;
		float high = way.y;
		float pixel = max(length(fwidth(way)), 0.0001);
		float clear = 1.0 - mood_top.a;

		if (stars > 0.0 && high > -0.05) {
			color += star_field(way, pixel) * stars * clear * smoothstep(0.0, 0.22, high) * 3.0;
		}

		float low = smoothstep(0.42, 0.02, sun_way.y);
		float gap = acos(clamp(dot(way, sun_way), -1.0, 1.0));
		float disc = mix(0.046, 0.082, low);
		if (sun_way.y > -0.15 && gap < 0.7) {
			vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), sun_way));
			vec3 over = cross(sun_way, right);
			vec2 flat_at = vec2(dot(way, right), dot(way, over));
			float turn = atan(flat_at.y, flat_at.x);
			float rays = sin(turn * 9.0 + TIME * 0.05) * 0.5 + sin(turn * 14.0 - TIME * 0.037) * 0.5;
			float reach = gap / disc;
			float beams = smoothstep(-0.1, 0.9, rays) * exp(-reach * 0.34) * smoothstep(1.0, 1.7, reach);
			float ring = smoothstep(2.1, 1.9, reach + rays * 0.06) * 0.2 + smoothstep(3.7, 3.2, reach + rays * 0.14) * 0.1;
			vec3 shine = sun_look * (ring + beams * 0.3 + 0.24 * exp(-reach * 0.55)) * clear;
			color += shine * smoothstep(-0.12, 0.05, sun_way.y) * smoothstep(0.7, 0.45, gap);
			float edge = pixel * 1.2;
			float inside = smoothstep(disc + edge, disc - edge, gap);
			float height = flat_at.y / disc;
			vec3 face = mix(sun_look * vec3(1.7, 1.75, 1.9) + 0.35, sun_look * mix(vec3(1.5, 1.0, 0.9), vec3(1.9, 2.0, 1.9), smoothstep(-0.9, 0.8, height)), low);
			face *= 1.0 + 0.18 * smoothstep(0.75, 0.7, reach) + 0.1 * smoothstep(0.45, 0.4, reach);
			color = mix(color, face, inside * smoothstep(-0.012, 0.012, high) * mix(1.0, 0.8, mood_top.a));
		}

		float moon_gap = acos(clamp(dot(way, moon_way), -1.0, 1.0));
		const float MOON = 0.085;
		float moon_up = smoothstep(-0.1, 0.05, moon_way.y);
		if (moon_up > 0.0 && moon_gap < 0.7) {
			vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_way));
			vec3 over = cross(moon_way, right);
			vec2 flat_at = vec2(dot(way, right), dot(way, over)) / MOON;
			float reach = moon_gap / MOON;
			float halo = exp(-(reach - 1.0) * 0.8) * 0.2 + smoothstep(3.3, 3.0, reach) * smoothstep(1.0, 3.0, reach) * 0.05 + smoothstep(3.0, 1.0, reach) * 0.06;
			color += moon_look * halo * moon_up * clear;
			vec4 face = texture(moon_face, vec2(flat_at.x, -flat_at.y) * 0.5 + 0.5);
			float inside = smoothstep(1.0 + pixel / MOON, 1.0 - pixel / MOON, reach);
			color = mix(color, moon_look * face.rgb * 1.12, inside * moon_up * smoothstep(-0.012, 0.012, high) * mix(1.0, 0.7, mood_top.a));
		}

		if (cloud_cover > 0.0 && high > -0.02) {
			float night = smoothstep(-0.02, -0.2, sun_way.y);
			float across = atan(way.x, -way.z) / TAU;
			float tall = asin(clamp(high, -1.0, 1.0));
			vec3 key_way = sun_way.y > -0.12 ? sun_way : moon_way;
			vec2 round_way = normalize(way.xz + vec2(0.00001));
			vec3 light = normalize(vec3(dot(key_way.xz, vec2(-round_way.y, round_way.x)), key_way.y + 0.35, -dot(key_way.xz, round_way) * 0.8 + 0.2));
			float key_gap = min(gap, 3.0);
			if (sun_way.y <= -0.12) {
				key_gap = moon_gap;
			}
			vec3 lit = mix(cloud_lit, mood_sky(mood_low.rgb * 1.15), mood_top.a * 0.85);
			vec3 dark = mix(cloud_dark, mood_sky(mood_top.rgb * 0.8 + mood_low.rgb * 0.15), mood_top.a * 0.85);
			vec3 rim = (sun_way.y > -0.12 ? sun_look : moon_look) * exp(-key_gap * 3.2) * clear;
			vec2 wobble = (texture(noise, vec2(across * 7.0, tall * 1.1) + cloud_drift * 0.9).ba - 0.5) * vec2(0.0016, 0.006);

			if (high > 0.1) {
				vec2 up_at = way.xz / (high + 0.16);
				vec2 flow = up_at + vec2(cloud_drift * 9.0, 0.0);
				float bend = (texture(noise, flow * 0.05).b - 0.5) * 0.12;
				float patch_of = texture(noise, flow * vec2(0.05, 0.12)).g;
				float hair = texture(noise, vec2(flow.x * 0.035, flow.y * 0.75 + bend)).g * 0.45 + texture(noise, vec2(flow.x * 0.08, flow.y * 1.9 + bend * 2.0)).b * 0.55;
				float streak = smoothstep(-0.07, 0.3, hair - 0.53 - max(0.62 - patch_of, 0.0) * 0.7) * smoothstep(0.2, 0.5, high) * mix(smoothstep(0.98, 0.72, abs(round_way.x)), 1.0, smoothstep(0.5, 0.9, high));
				color = mix(color, mix(dark, lit, 0.82) + rim * 0.3, streak * mix(0.42, 0.16, night) * cloud_cover);
			}

			for (int layer = 0; layer < 3; layer++) {
				vec2 uv;
				if (layer == 0) {
					uv = vec2(across * 2.0 + 0.31 + cloud_drift * 0.35, 1.0 - (tall + 0.004) / 0.36 * 0.5);
				} else if (layer == 1) {
					uv = vec2(across * 2.0 + cloud_drift * 0.75, 0.5 - (tall - 0.13) / 0.36 * 0.5);
				} else {
					uv = vec2(across + 0.6 + cloud_drift, 0.5 - (tall - 0.24) / 0.72 * 0.5);
				}
				float from = layer == 0 ? 0.5 : 0.0;
				if (uv.y < from || uv.y > from + 0.5) {
					continue;
				}
				uv += wobble * (layer == 2 ? 0.6 : 1.0);
				uv.y = clamp(uv.y, from + 0.004, from + 0.496);
				vec4 puff = cloud_at(uv, light, layer == 0 ? -0.04 : 0.0);
				float body = puff.a * cloud_cover;
				vec3 paint = mix(dark, lit, puff.x);
				paint += rim * ((1.0 - smoothstep(0.35, 0.98, puff.a)) * 1.2 + 0.18);
				float far_off = layer == 0 ? 0.45 * exp(-high * 7.0) + 0.12 : 0.12 * exp(-high * 5.0);
				paint = mix(paint, plain, far_off);
				color = mix(color, paint, body * smoothstep(0.0, 0.03, high));
			}
		}
		COLOR = color;
	}
}
