shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler3D recorded : filter_linear, repeat_disable;
uniform sampler3D fire : filter_linear, repeat_disable;
uniform sampler3D glow : filter_linear, repeat_disable;
uniform vec3 cell = vec3(32.0, 48.0, 32.0);
uniform float rise = 0.043;
uniform float clock = -1.0;
uniform bool turns = false;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 grid = vec3(64.0, 96.0, 64.0);
uniform float finest = 1.1;
instance uniform vec3 lean = vec3(0.0);
instance uniform float alive = 0.0;
instance uniform float own_seed = 0.0;

varying vec3 eye;
varying vec3 spot;
varying flat vec3 dims;
varying flat vec3 low_end;
varying flat vec3 high_end;
varying flat float stride;
varying flat float now;
varying flat float next;
varying flat float mixed;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	dims = grid / grid.y;
	low_end = vec3(-0.5 * dims.x, 0.0, -0.5 * dims.z);
	high_end = vec3(0.5 * dims.x, 1.0, 0.5 * dims.z);
	vec3 side = turns ? normalize(vec3(MODEL_MATRIX[0].x, 0.0, MODEL_MATRIX[0].z)) : vec3(1.0, 0.0, 0.0);
	mat3 turn = mat3(side, vec3(0.0, 1.0, 0.0), vec3(-side.z, 0.0, side.x));
	float beat = ((clock < 0.0 ? TIME : clock) + own_seed * 9.0) * 24.0;
	now = mod(floor(beat), 64.0);
	next = mod(now + 1.0, 64.0);
	mixed = fract(beat);
	vec3 at = vec3(VERTEX.x * dims.x, VERTEX.y + 0.5, VERTEX.z * dims.z);
	spot = at;
	eye = transpose(turn) * (CAMERA_POSITION_WORLD - origin) / size;
	eye -= lean * eye.y;
	VERTEX = (VIEW_MATRIX * vec4(origin + turn * (at + lean * at.y) * size, 1.0)).xyz;
	vec3 nearest = clamp(eye, low_end, high_end);
	stride = clamp(distance(eye, nearest) * 0.0035, finest / grid.y, 0.06);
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
	vec2 found = alive > 0.0 ? textureLod(fire, at, 0.0).rg : vec2(0.0);
	return alive < 1.0 ? mix(vec2(film(at).r, 0.0), found, alive) : found;
}

float glow_at(vec3 at) {
	float found = alive > 0.0 ? textureLod(glow, at, 0.0).r : 0.0;
	return alive < 1.0 ? mix(film(at).g, found, alive) : found;
}

float above(float y) {
	return y;
}

float grows_in(float y) {
	return 1.0;
}

#include "res://assets/vfx/live_fire/live_fire_paint.gdshaderinc"
