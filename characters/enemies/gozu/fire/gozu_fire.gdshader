shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler3D fire : filter_linear, repeat_disable;
uniform sampler3D glow : filter_linear, repeat_disable;
uniform sampler2D path : filter_nearest, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 grid = vec3(64.0, 96.0, 64.0);
uniform float finest = 1.1;
uniform bool bent = false;
uniform vec3 low_corner = vec3(-0.5, 0.0, -0.5);
uniform vec3 high_corner = vec3(0.5, 1.0, 0.5);
uniform float base = 0.0;
uniform float start = 14.0;
uniform vec2 burns = vec2(-100.0, 1000.0);
uniform float foot = 0.0;

varying vec3 eye;
varying vec3 spot;
varying flat vec3 low_end;
varying flat vec3 high_end;
varying flat float stride;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	mat3 turn = mat3(MODEL_MATRIX) / size;
	low_end = low_corner;
	high_end = high_corner;
	spot = mix(low_corner, high_corner, VERTEX + 0.5);
	eye = transpose(turn) * (CAMERA_POSITION_WORLD - origin) / size;
	VERTEX = (VIEW_MATRIX * vec4(origin + turn * spot * size, 1.0)).xyz;
	stride = clamp(distance(eye, clamp(eye, low_corner, high_corner)) * 0.0035, finest / grid.y, 0.06);
}

vec4 path_at(float x, int row) {
	float at = clamp((x - low_corner.x) / (high_corner.x - low_corner.x), 0.0, 1.0) * float(textureSize(path, 0).x - 1);
	int i = min(int(at), textureSize(path, 0).x - 2);
	return mix(texelFetch(path, ivec2(i, row), 0), texelFetch(path, ivec2(i + 1, row), 0), at - float(i));
}

vec3 cell_at(vec3 p, out vec2 way) {
	way = vec2(1.0, 0.0);
	if (!bent) {
		return vec3(p.x / grid.x * grid.y + 0.5, p.y, p.z / grid.z * grid.y + 0.5);
	}
	vec4 here = path_at(p.x, 0);
	way = normalize(path_at(p.x, 1).xy);
	float off = p.z - here.x;
	float aside = off * way.x;
	return vec3((start / grid.y + here.z + off * way.y) * grid.y / grid.x, p.y - here.y - here.w * aside, aside * grid.y / grid.z + 0.5);
}

vec2 fire_at(vec3 at) {
	float x = at.x * grid.x;
	vec3 room = step(abs(at - 0.5), vec3(0.5));
	return textureLod(fire, at, 0.0).rg * smoothstep(burns.x, burns.x + 6.0, x) * step(x, burns.y) * room.x * room.y * room.z;
}

float above(float y) {
	return max(y - base, 0.0) / (1.0 - base);
}

float grows_in(float y) {
	return foot > 0.0 ? smoothstep(0.0, 0.01 + foot, y) : 1.0;
}

float glow_at(vec3 at) {
	return textureLod(glow, at, 0.0).r;
}

#include "res://assets/vfx/live_fire/live_fire_paint.gdshaderinc"
