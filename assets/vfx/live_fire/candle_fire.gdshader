shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://assets/wind/wind.gdshaderinc"

uniform sampler3D recorded : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 edge : source_color = vec3(0.75, 0.2, 0.04);
uniform vec3 tip : source_color = vec3(1.0, 0.5, 0.12);
uniform vec3 heart : source_color = vec3(1.0, 0.86, 0.48);
instance uniform vec4 low_path = vec4(0.0);
instance uniform vec4 high_path = vec4(0.0, 0.0, 1.0, 0.0);
instance uniform float near = 0.0;
instance uniform float own_seed = 0.0;

const vec3 CELL = vec3(16.0, 54.0, 16.0);
const float WIDE = 0.2963;

varying vec3 eye;
varying vec3 spot;
varying flat vec2 low_bend;
varying flat vec2 high_bend;
varying flat vec2 lean;
varying flat float beat;
varying flat float count;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	float time = TIME + own_seed * 60.0;
	vec2 sway = WIND_WAY * wind_force(origin.xz, TIME) * 0.4 + vec2(sin(time * 1.13) + sin(time * 1.87 + 1.0), sin(time * 0.97 + 2.0) + sin(time * 1.71)) * 0.03;
	lean = mix(sway, high_path.xy, near);
	low_bend = mix(sway * 2.0 / 9.0, low_path.xy, near) - lean / 3.0;
	high_bend = mix(sway * 5.0 / 9.0, low_path.zw, near) - lean * 2.0 / 3.0;
	float tall = mix(1.0, high_path.z, near);
	beat = time * 24.0;
	spot = vec3(VERTEX.x * WIDE * 2.4, VERTEX.y + 0.5, VERTEX.z * WIDE * 2.4);
	eye = (CAMERA_POSITION_WORLD - origin) / size;
	eye.y /= tall;
	eye.xz -= lean * eye.y;
	vec3 at = vec3(spot.x + lean.x * spot.y, spot.y * tall, spot.z + lean.y * spot.y);
	VERTEX = (VIEW_MATRIX * vec4(origin + at * size, 1.0)).xyz;
	count = clamp(size / max(distance(CAMERA_POSITION_WORLD, origin), 0.01) * 110.0, 8.0, 24.0);
}

float look(vec3 at, float frame) {
	at.xz += vec2(mod(frame, 4.0), floor(frame / 4.0 + 0.001)) * CELL.xz;
	return textureLod(recorded, at / (CELL * vec3(4.0, 1.0, 12.0)), 0.0).r;
}

float fire(vec3 p) {
	p.xz -= 13.5 * p.y * (1.0 - p.y) * (low_bend * (2.0 / 3.0 - p.y) + high_bend * (p.y - 1.0 / 3.0));
	vec3 at = vec3(p.x / WIDE + 0.5, p.y, p.z / WIDE + 0.5);
	if (any(lessThan(at, vec3(0.0))) || any(greaterThan(at, vec3(1.0)))) {
		return 0.0;
	}
	at = clamp(at * CELL, vec3(0.5), CELL - 0.5);
	float now = mod(floor(beat), 48.0);
	return mix(look(at, now), look(at, mod(now + 1.0, 48.0)), fract(beat));
}

void fragment() {
	vec3 way = spot - eye;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
	float stop = min(1.0, (seen.z / seen.w) / VERTEX.z);
	vec3 half_box = vec3(WIDE * 1.2, 0.5, WIDE * 1.2);
	vec3 middle = vec3(0.0, 0.5, 0.0);
	vec3 first = min((middle - half_box - eye) / way, (middle + half_box - eye) / way);
	float start = max(max(first.x, first.z), max(first.y, 0.0));
	if (start >= stop) {
		discard;
	}
	float gap = (stop - start) / count;
	float stride = gap * length(way);
	float sum = 0.0;
	float high = 0.0;
	for (float i = 0.5; i < count; i += 1.0) {
		vec3 p = eye + way * (start + gap * i);
		float more = fire(p) * stride;
		sum += more;
		high += more * p.y;
	}
	high /= max(sum, 0.0001);
	float whole = 1.0 - exp(-sum * 26.0);
	float shape = smoothstep(0.14, 0.26, whole);
	float warm = clamp(1.0 - exp(-sum * 22.0) - high * 0.2, 0.0, 1.0);
	vec3 paint = mix(edge, mix(heart, tip, smoothstep(0.3, 0.8, high)), smoothstep(0.2, 0.62, warm));
	ALBEDO = paint * mix(0.95, 1.5, smoothstep(0.5, 0.9, warm)) * shape;
	ALPHA = shape * 0.97;
}
