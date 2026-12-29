shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#define SPIRIT

uniform sampler3D recorded : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 cell = vec3(20.0, 36.0, 20.0);
uniform float climbs = 0.0752;
uniform vec3 grid = vec3(40.0, 72.0, 40.0);
uniform float finest = 1.6;
uniform vec3 lean = vec3(0.0);
uniform float width = 0.42;
uniform float base = -0.38;
uniform float tall = 1.7;
uniform float rise = 1.0;
uniform float hot = 0.0;
uniform float gain = 1.35;
uniform float round_foot = 1.3;
uniform float strength = 1.0;
uniform float halo = 0.2;
uniform float halo_radius = 0.65;
uniform vec3 halo_color : source_color = vec3(0.15, 0.45, 1.0);
uniform float push = 0.22;
uniform float seed = 0.0;
uniform float speed = 1.0;
uniform bool along_z = false;

varying vec3 eye;
varying vec3 spot;
varying flat vec3 dims;
varying flat vec3 low_end;
varying flat vec3 high_end;
varying flat vec3 bends;
varying flat vec3 metres;
varying flat float stride;
varying flat float now;
varying flat float next;
varying flat float mixed;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = max(length(MODEL_MATRIX[1].xyz), 0.0001);
	vec3 up = along_z ? normalize(MODEL_MATRIX[2].xyz) : vec3(0.0, 1.0, 0.0);
	vec3 side = along_z ? normalize(MODEL_MATRIX[0].xyz) : vec3(1.0, 0.0, 0.0);
	mat3 turn = mat3(side, up, cross(side, up));
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	origin -= normalize(to_cam - up * dot(to_cam, up) + side * 0.0001) * push * size;
	dims = grid / grid.y;
	low_end = vec3(-0.5 * dims.x, 0.0, -0.5 * dims.z);
	high_end = vec3(0.5 * dims.x, 1.0, 0.5 * dims.z);
	metres = vec3(width * 6.5, tall * max(rise, 0.01) * 1.45, width * 6.5);
	bends = transpose(turn) * lean / metres.x;
	bends.y = 0.0;
	float own = fract(seed * 0.137 + float(INSTANCE_ID) * 0.618);
	float beat = TIME * speed * 28.0 + own * 64.0;
	now = mod(floor(beat), 64.0);
	next = mod(now + 1.0, 64.0);
	mixed = fract(beat);
	vec3 foot = vec3(0.0, base, 0.0);
	spot = (VERTEX - foot) / metres;
	eye = (transpose(turn) * (CAMERA_POSITION_WORLD - origin) / size - foot) / metres;
	eye -= bends * eye.y;
	VERTEX = (VIEW_MATRIX * vec4(origin + turn * ((spot + bends * spot.y) * metres + foot) * size, 1.0)).xyz;
	stride = clamp(distance(eye, clamp(eye, low_end, high_end)) * 0.0035, finest / grid.y, 0.06);
}

vec3 cell_at(vec3 p, out vec2 bend) {
	bend = vec2(1.0, 0.0);
	p.xz -= bends.xz * (p.y * p.y - p.y) * 0.5;
	return vec3(p.x / dims.x + 0.5, p.y, p.z / dims.z + 0.5);
}

vec2 look(vec3 at, float frame) {
	at = clamp(at * cell, vec3(0.5), cell - 0.5);
	at.xz += vec2(mod(frame, 4.0), floor(frame / 4.0 + 0.001)) * cell.xz;
	return textureLod(recorded, at / (cell * vec3(4.0, 1.0, 16.0)), 0.0).rg;
}

vec2 film(vec3 at) {
	float go = climbs * smoothstep(0.02, 0.3, at.y);
	return mix(look(at - vec3(0.0, go * mixed, 0.0), now), look(at + vec3(0.0, go * (1.0 - mixed), 0.0), next), mixed);
}

vec2 fire_at(vec3 at) {
	float off = length((at.xz - 0.5) * dims.xz);
	float foot = smoothstep(off * round_foot - 0.04, off * round_foot + 0.1, at.y);
	return vec2(film(at).r * (gain + 0.35 * hot) * foot * strength, 0.0);
}

float glow_at(vec3 at) {
	return film(at).g;
}

float above(float y) {
	return y;
}

float grows_in(float y) {
	return strength;
}

vec3 halo_seen(vec3 ray, float stop) {
	vec3 way = ray * metres;
	vec3 from = vec3(0.0, tall * 0.25, 0.0) - eye * metres;
	float at = dot(from, way) / dot(way, way);
	vec3 off = (from - way * at) / halo_radius;
	float soft = max(1.0 - dot(off, off), 0.0);
	float open = smoothstep(-0.1, 0.1, stop - at);
	return halo_color * soft * soft * soft * halo * (1.0 + hot) * strength * open;
}

#include "res://assets/vfx/live_fire/live_fire_paint.gdshaderinc"
