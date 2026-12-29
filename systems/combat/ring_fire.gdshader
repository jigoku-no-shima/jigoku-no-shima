shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler3D fire : filter_linear, repeat_enable;
uniform sampler3D glow : filter_linear, repeat_enable;
uniform sampler2D lie : filter_linear, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 grid = vec3(384.0, 96.0, 40.0);
uniform float finest = 2.1;
uniform bool straight = false;
uniform float radius = 2.0;
uniform float thick = 0.42;
uniform float copies = 4.0;
uniform float half_long = 1.0;
uniform float top = 1.4;
uniform float bottom = -0.1;
uniform float rise = 1.0;
uniform float brighter = 1.0;
uniform vec2 clear = vec2(0.2, 0.7);
uniform vec2 clear_outside = vec2(0.45, 1.25);
uniform vec4 flare_a = vec4(0.0);
uniform vec4 flare_s = vec4(0.0);
uniform float flare_w = 0.03;
uniform float surge_by = 0.35;

varying vec3 eye;
varying vec3 spot;
varying flat vec2 clears;
varying flat float rough;
varying float surge;

const float TURN = 6.2831853;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	mat3 turn = mat3(MODEL_MATRIX) / size;
	spot = VERTEX;
	eye = transpose(turn) * (CAMERA_POSITION_WORLD - origin) / size;
	float out_there = straight ? 0.0 : smoothstep(radius - thick * 1.6, radius - thick * 0.5, length(eye.xz));
	clears = mix(clear, clear_outside, out_there);
	rough = 1.0 + 0.6 * out_there;
	surge = 1.0;
	float around = atan(VERTEX.x, VERTEX.z) / TURN;
	for (int i = 0; i < 4; i++) {
		float off = abs(fract(around - flare_a[i] + 0.5) - 0.5) / flare_w;
		surge += surge_by * flare_s[i] * exp(-off * off);
	}
	VERTEX = (VIEW_MATRIX * vec4(origin + turn * spot * size, 1.0)).xyz;
}

float begins(vec3 ray, float long, inout float stop) {
	vec2 high_low = (vec2(bottom, top) - eye.y) / ray.y;
	float flat_ray = max(dot(ray.xz, ray.xz), 0.000001);
	float t = max(min(high_low.x, high_low.y), clears.x / sqrt(flat_ray));
	stop = min(stop, max(high_low.x, high_low.y));
	if (straight) {
		vec2 half_size = vec2(half_long, 0.5 * thick);
		vec2 a = (-half_size - eye.xz) / ray.xz;
		vec2 b = (half_size - eye.xz) / ray.xz;
		vec2 near = min(a, b);
		vec2 far = max(a, b);
		stop = min(stop, min(far.x, far.y));
		return max(t, max(near.x, near.y));
	}
	float middle = -dot(eye.xz, ray.xz) / flat_ray;
	float aside = dot(eye.xz, eye.xz) - middle * middle * flat_ray;
	float outer = radius + 0.5 * thick;
	float hollow = (radius - 0.5 * thick) * 0.99946;
	float half_outer = sqrt(max(outer * outer - aside, 0.0) / flat_ray);
	stop = min(stop, middle + half_outer);
	t = max(t, middle - half_outer);
	if (aside < hollow * hollow) {
		float half_inner = sqrt((hollow * hollow - aside) / flat_ray);
		if (long > middle) {
			t = max(t, middle + half_inner);
		} else {
			stop = min(stop, middle - half_inner);
		}
	}
	return t;
}

vec3 cell_at(vec3 p, out vec2 bend) {
	float around = straight ? p.x / half_long * 0.25 : atan(p.x, p.z) / TURN;
	vec4 here = textureLod(lie, vec2(around, 0.5), 0.0);
	float slow = TIME * 0.35;
	float wave = here.y * sin(slow) + here.z * cos(slow);
	float tall = (0.96 + 0.3 * wave) * rise * surge;
	float along = around * copies + 0.05 * (here.z * sin(slow * 0.7) - here.y * cos(slow * 0.7));
	float y = (p.y - here.x) / max(tall, 0.01);
	if (straight) {
		bend = vec2(1.0, 0.0);
		return vec3(along, y, p.z / thick + 0.5);
	}
	float far = length(p.xz);
	bend = vec2(p.z, -p.x) / far;
	return vec3(along, y, (far - radius) / thick + 0.5 + 0.09 * here.w);
}

vec2 fire_at(vec3 at) {
	vec2 room = step(abs(at.yz - 0.5), vec2(0.5));
	return room.x * room.y == 0.0 ? vec2(0.0) : textureLod(fire, vec3(at.x, clamp(at.yz, 0.5 / grid.yz, 1.0 - 0.5 / grid.yz)), 0.0).rg;
}

float glow_at(vec3 at) {
	return textureLod(glow, vec3(at.x, clamp(at.yz, 0.03, 0.97)), 0.0).r;
}

float clear_of(float away) {
	return smoothstep(clears.x, clears.y, away);
}

float above(float y) {
	return y;
}

float grows_in(float y) {
	return smoothstep(0.0, 0.025, y);
}

#define RING
#include "res://assets/vfx/live_fire/live_fire_paint.gdshaderinc"
