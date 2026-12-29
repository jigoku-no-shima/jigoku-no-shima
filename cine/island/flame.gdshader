shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler3D recorded : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 grid = vec3(40.0, 72.0, 40.0);
uniform vec3 cell = vec3(20.0, 36.0, 20.0);
uniform float rise = 0.0752;
instance uniform float strength = 1.0;
instance uniform float clock = 0.0;

varying vec3 eye;
varying vec3 spot;
varying flat vec3 low_end;
varying flat vec3 high_end;
varying flat float stride;
varying flat vec3 beat;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz) * 1.7 * clamp(strength, 0.05, 1.6);
	vec3 dims = grid / grid.y;
	low_end = vec3(-0.5 * dims.x, 0.0, -0.5 * dims.z);
	high_end = vec3(0.5 * dims.x, 1.0, 0.5 * dims.z);
	float at = clock * 24.0 + fract(float(INSTANCE_ID) * 0.381966 + NODE_POSITION_WORLD.x * 0.137) * 64.0;
	beat = vec3(mod(floor(at), 64.0), mod(floor(at) + 1.0, 64.0), fract(at));
	spot = VERTEX * dims + vec3(0.0, 0.5, 0.0);
	eye = (CAMERA_POSITION_WORLD - origin) / size;
	VERTEX = (VIEW_MATRIX * vec4(origin + spot * size, 1.0)).xyz;
	stride = clamp(distance(eye, clamp(eye, low_end, high_end)) * 0.0035, 1.1 / grid.y, 0.05);
}

vec3 cell_at(vec3 p, out vec2 bend) {
	bend = vec2(1.0, 0.0);
	return p * vec3(grid.y / grid.x, 1.0, grid.y / grid.z) + vec3(0.5, 0.0, 0.5);
}

vec2 look(vec3 at, float frame) {
	at = clamp(at * cell, vec3(0.5), cell - 0.5);
	at.xz += vec2(mod(frame, 4.0), floor(frame / 4.0 + 0.001)) * cell.xz;
	return textureLod(recorded, at / (cell * vec3(4.0, 1.0, 16.0)), 0.0).rg;
}

vec2 film(vec3 at) {
	float go = rise * smoothstep(0.02, 0.3, at.y);
	return mix(look(at - vec3(0.0, go * beat.z, 0.0), beat.x), look(at + vec3(0.0, go * (1.0 - beat.z), 0.0), beat.y), beat.z);
}

vec2 fire_at(vec3 at) {
	return vec2(film(at).r, 0.0);
}

float glow_at(vec3 at) {
	return film(at).g;
}

float above(float y) {
	return y;
}

float grows_in(float y) {
	return 1.0;
}

#include "res://assets/vfx/live_fire/live_fire_paint.gdshaderinc"
