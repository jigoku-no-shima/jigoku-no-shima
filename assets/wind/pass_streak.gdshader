shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 color : source_color = vec3(0.86, 0.8, 0.68);
uniform vec2 near = vec2(5.0, 10.0);
uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec4 ground_area = vec4(0.0, 0.0, 1.0, 1.0);

varying float seed;
varying float age;
varying float side_on;
varying vec3 place;

void vertex() {
	seed = INSTANCE_CUSTOM.w * 40.0;
	age = INSTANCE_CUSTOM.y;
	vec3 along = vec3(WIND_WAY.x, 0.0, WIND_WAY.y);
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 spot = root + along * VERTEX.x;
	float land = textureLod(ground, (spot.xz - ground_area.xy) / ground_area.zw, 0.0).r;
	spot.y = land + INSTANCE_CUSTOM.z + 0.16 * sin(UV.x * 5.0 + seed);
	vec3 to_lens = normalize(CAMERA_POSITION_WORLD - spot);
	vec3 across = cross(to_lens, along);
	side_on = length(across);
	across = side_on > 0.001 ? across / side_on : vec3(0.0, 1.0, 0.0);
	across *= sign(across.y + 0.0001);
	spot += across * VERTEX.y;
	place = spot;
	VERTEX = (VIEW_MATRIX * vec4(spot, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

float line(vec2 at, float middle, float thick, float from, float to) {
	float run = clamp((at.x - from) / (to - from), 0.0, 1.0);
	float taper = pow(sin(run * PI), 0.7);
	float bend = middle + 0.09 * sin(at.x * 6.0 + seed + middle * 9.0);
	float off = abs(at.y - bend) - thick * taper;
	return (1.0 - smoothstep(-0.012, 0.012, off)) * step(0.02, taper);
}

void fragment() {
	vec2 at = vec2(UV.x, UV.y * 2.0 - 1.0);
	float ink = line(at, 0.34, 0.085, 0.08, 0.86);
	ink = max(ink, line(at, -0.02, 0.13, 0.0, 1.0));
	ink = max(ink, line(at, -0.42, 0.06, 0.22, 0.94) * 0.8);
	float head = age * 1.8;
	ink *= smoothstep(head - 0.95, head - 0.45, UV.x) * (1.0 - smoothstep(head - 0.25, head, UV.x));
	ink *= smoothstep(near.x, near.y, distance(place, CAMERA_POSITION_WORLD)) * smoothstep(0.15, 0.5, side_on);
	ALBEDO = color;
	ROUGHNESS = 1.0;
	ALPHA = clamp(ink * COLOR.a, 0.0, 0.5);
}
