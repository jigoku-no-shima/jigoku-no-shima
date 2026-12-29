uniform sampler3D recorded : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 grid = vec3(64.0, 96.0, 64.0);
uniform vec3 cell = vec3(32.0, 48.0, 32.0);
uniform float rise = 0.043;
uniform float finest = 2.0;
uniform float pace = 1.3;
uniform float foot = 0.07;
uniform float near_fade = 3.0;

varying vec3 eye;
varying vec3 spot;
varying flat vec3 lean;
varying flat vec3 dims;
varying flat vec3 low_end;
varying flat vec3 high_end;
varying flat float stride;
varying flat float now;
varying flat float next;
varying flat float mixed;
varying flat float weak;

vec4 dice(int id) {
	uvec4 h = (uvec4(uint(id), uint(id), uint(id), uint(id)) + uvec4(3u, 71u, 419u, 1303u)) * uvec4(1597334677u, 3812015801u, 2798796415u, 1979697957u);
	h = (h ^ (h >> 15u)) * uvec4(2246822519u);
	h = (h ^ (h >> 13u)) * uvec4(3266489917u);
	return vec4((h ^ (h >> 16u)) & uvec4(1023u)) / 1023.0;
}

void vertex() {
	vec4 own = dice(INSTANCE_ID);
	vec3 root;
	float size;
	float gone;
	block(INSTANCE_ID, own, MODEL_MATRIX, root, size, gone);
	weak = max(gone, 1.0 - smoothstep(0.6, 1.0, distance(CAMERA_POSITION_WORLD, root + vec3(0.0, size * 0.4, 0.0)) / near_fade));
	if (size <= 0.0 || weak >= 1.0) {
		VERTEX = vec3(0.0);
	} else {
		dims = grid / grid.y;
		low_end = vec3(-0.5 * dims.x, 0.0, -0.5 * dims.z);
		high_end = vec3(0.5 * dims.x, 1.0, 0.5 * dims.z);
		float yaw = own.x * TAU;
		mat3 turn = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw)));
		lean = vec3(own.y - 0.5, 0.0, own.z - 0.5) * 0.3;
		float beat = (TIME * pace * mix(0.85, 1.2, own.z) + own.w * 9.0) * 24.0;
		now = mod(floor(beat), 64.0);
		next = mod(now + 1.0, 64.0);
		mixed = fract(beat);
		spot = VERTEX * dims + vec3(0.0, 0.5, 0.0);
		eye = transpose(turn) * (CAMERA_POSITION_WORLD - root) / size;
		eye -= lean * eye.y;
		VERTEX = (VIEW_MATRIX * vec4(root + turn * (spot + lean * spot.y) * size, 1.0)).xyz;
		stride = clamp(distance(eye, clamp(eye, low_end, high_end)) * 0.0035, finest / grid.y, 0.06);
	}
}

vec3 cell_at(vec3 p, out vec2 bend) {
	bend = vec2(1.0, 0.0);
	p.xz -= lean.xz * (p.y * p.y - p.y) * 0.5;
	return vec3(p.x / dims.x + 0.5, p.y, p.z / dims.z + 0.5);
}

vec2 look(vec3 at, float frame) {
	at = clamp(at * cell, vec3(0.5), cell - 0.5);
	at.xz += vec2(mod(frame, 4.0), floor(frame / 4.0 + 0.001)) * cell.xz;
	return textureLod(recorded, at / (cell * vec3(4.0, 1.0, 16.0)), 0.0).rg;
}

vec2 film(vec3 at) {
	float go = rise * smoothstep(0.02, 0.3, at.y);
	return mix(look(at - vec3(0.0, go * mixed, 0.0), now), look(at + vec3(0.0, go * (1.0 - mixed), 0.0), next), mixed);
}

vec2 fire_at(vec3 at) {
	return vec2(max(film(at).r - weak * (0.35 + 0.65 * at.y), 0.0), 0.0);
}

float glow_at(vec3 at) {
	return film(at).g * (1.0 - weak);
}

float above(float y) {
	return y;
}

float grows_in(float y) {
	return smoothstep(0.0, foot, y);
}

#include "res://assets/vfx/live_fire/live_fire_paint.gdshaderinc"
