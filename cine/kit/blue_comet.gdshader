shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

const int POINTS = 26;

uniform sampler3D fire : filter_linear, repeat_disable;
uniform sampler3D glow : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 grid = vec3(56.0, 160.0, 56.0);
uniform vec3 heart_at = vec3(0.0);
uniform float unit = 1.0;
uniform float finest = 0.012;
uniform float first_y = 0.09;
uniform vec4 places[POINTS];
uniform vec4 sides[POINTS];
uniform vec3 ways[POINTS];

varying vec3 eye;
varying vec3 spot;
varying flat vec3 low_end;
varying flat vec3 high_end;
varying flat float stride;

void vertex() {
	eye = (CAMERA_POSITION_WORLD - heart_at) / unit;
	spot = (VERTEX - heart_at) / unit;
	VERTEX = (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	low_end = vec3(-1000.0);
	high_end = vec3(1000.0);
	stride = clamp(length(eye) * 0.0016, finest, 0.03);
}

vec2 reach_of(vec3 ray, out vec2 part) {
	part = vec2(float(POINTS), -1.0);
	vec2 reach = vec2(1e9, 0.0);
	for (int i = 0; i < POINTS - 1; i++) {
		vec3 way = places[i + 1].xyz - places[i].xyz;
		vec3 from = places[i].xyz - eye;
		float wide = max(places[i].w, places[i + 1].w);
		float ww = max(dot(way, way), 1e-6);
		float wr = dot(way, ray);
		float at = clamp((dot(from, ray) * wr - dot(from, way)) / max(ww - wr * wr, ww * 1e-4), 0.0, 1.0);
		vec3 near = from + way * at;
		vec3 gap = near - ray * dot(near, ray);
		if (dot(gap, gap) < wide * wide) {
			float a = dot(from, ray);
			part = vec2(min(part.x, float(i)), float(i));
			reach = vec2(min(reach.x, min(a, a + wr) - wide), max(reach.y, max(a, a + wr) + wide));
		}
	}
	return reach;
}

bool lie_at(vec3 p, vec2 part, out vec3 at, out mat3 turn) {
	float total = 0.0;
	at = vec3(0.0);
	turn = mat3(0.0);
	for (int i = int(part.x); i <= int(part.y); i++) {
		float past = dot(p - places[i].xyz, ways[i]);
		float ahead = dot(places[i + 1].xyz - p, ways[i + 1]);
		if (past < 0.0 || ahead <= 0.0) {
			continue;
		}
		float share = past / (past + ahead);
		vec3 back = normalize(mix(ways[i], ways[i + 1], share));
		vec3 right = mix(sides[i].xyz, sides[i + 1].xyz, share);
		right = normalize(right - back * dot(right, back));
		vec3 up = cross(right, back);
		vec3 off = (p - mix(places[i].xyz, places[i + 1].xyz, share)) / mix(places[i].w, places[i + 1].w, share);
		float weight = exp(-14.0 * min(length(off), 5.0));
		total += weight;
		at += weight * vec3(dot(off, right) * 0.5 + 0.5, mix(sides[i].w, sides[i + 1].w, share), dot(off, up) * 0.5 + 0.5);
		turn += weight * mat3(right, back, up);
	}
	at = total > 0.0 ? at / total : vec3(-1.0);
	return total > 0.0;
}

vec3 cell_at(vec3 p, inout vec2 part) {
	vec3 at;
	mat3 turn;
	lie_at(p, part, at, turn);
	return at;
}

vec2 fire_at(vec3 at) {
	vec3 room = step(abs(at - 0.5), vec3(0.5));
	return textureLod(fire, at, 0.0).rg * room.x * room.y * room.z;
}

float above(float y) {
	return max(y - first_y, 0.0) / (1.0 - first_y);
}

float grows_in(float y) {
	return 1.0;
}

float glow_at(vec3 at) {
	return textureLod(glow, at, 0.0).r;
}

#define COMET
#include "res://assets/vfx/live_fire/live_fire_paint.gdshaderinc"
