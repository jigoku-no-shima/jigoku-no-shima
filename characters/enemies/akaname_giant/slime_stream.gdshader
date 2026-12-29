shader_type spatial;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

const int SPOTS = 16;
const vec3 SHINE_FROM = vec3(-0.42, 0.78, 0.46);

uniform vec4 spots[SPOTS];
uniform float born[SPOTS];
uniform float floor_y = -1000.0;
uniform float spreads = 1.4;
uniform vec4 body : source_color = vec4(0.42, 0.44, 0.115, 1.0);
uniform vec4 deep : source_color = vec4(0.22, 0.235, 0.055, 1.0);
uniform vec4 rim : source_color = vec4(0.72, 0.72, 0.30, 1.0);
uniform vec4 wet : source_color = vec4(0.88, 0.90, 0.62, 1.0);

varying vec2 skin;

vec4 along(float k) {
	float at = clamp(k, 0.0, 1.0) * float(SPOTS - 1);
	int i = min(int(at), SPOTS - 2);
	float t = at - float(i);
	vec4 a = spots[max(i - 1, 0)];
	vec4 b = spots[i];
	vec4 c = spots[i + 1];
	vec4 d = spots[min(i + 2, SPOTS - 1)];
	return b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)));
}

void vertex() {
	float k = UV.y;
	float turn = UV.x * TAU;
	vec4 here = along(k);
	vec3 way = along(k + 0.015).xyz - along(k - 0.015).xyz;
	way = length(way) > 0.0001 ? normalize(way) : vec3(0.0, -1.0, 0.0);
	vec3 side = cross(way, vec3(0.0, 1.0, 0.0));
	side = length(side) > 0.05 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 up = cross(side, way);
	float at = k * float(SPOTS - 1);
	int i = min(int(at), SPOTS - 2);
	float age = mix(born[i], born[i + 1], at - float(i));
	float formed = smoothstep(0.0, 0.3, age);
	float ridges = 0.14 * sin(turn * 2.0 + age * 9.0) + 0.09 * sin(turn * 5.0 - age * 13.0);
	float leans = 0.28 * cos(turn * 2.0 + age * 9.0) + 0.45 * cos(turn * 5.0 - age * 13.0);
	float wide = max(here.w, 0.0) * (1.0 + ridges * formed);
	vec3 out_way = side * cos(turn) + up * sin(turn);
	float low = 1.0 - smoothstep(0.0, 0.45, here.y - floor_y);
	vec3 off = out_way * wide;
	off.xz *= 1.0 + spreads * low;
	VERTEX = here.xyz + off;
	VERTEX.y = max(VERTEX.y, floor_y + 0.02);
	NORMAL = normalize(out_way - (up * cos(turn) - side * sin(turn)) * leans * formed + vec3(0.0, low, 0.0));
	skin = vec2(UV.x, age);
}

void fragment() {
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float across = sin(skin.x * TAU) * 1.3;
	float fold = noise2(vec2(across + 30.0, skin.y * 5.0 + 0.4 * sin(skin.x * TAU * 2.0) + 200.0));
	vec3 paint = mix(body.rgb, deep.rgb, smoothstep(0.42, 0.6, fold) * 0.7);
	paint = mix(paint, rim.rgb, smoothstep(0.5, 0.85, 1.0 - max(dot(NORMAL, VIEW), 0.0)) * 0.7);
	float ripple = noise2(vec2(across * 2.0 + 60.0, skin.y * 11.0 + 90.0));
	float glint = dot(normalize(up + (ripple - 0.5) * vec3(0.9, 0.5, 0.9)), normalize(normalize(SHINE_FROM) + view));
	ALBEDO = mix(paint, wet.rgb, smoothstep(0.965, 0.98, glint) * 0.85);
	EMISSION = ALBEDO * 0.12;
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
}
