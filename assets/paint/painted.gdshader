shader_type spatial;

#include "res://assets/wind/wind.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform float size = 2.0;
uniform float strength : hint_range(0.0, 1.0) = 0.8;
uniform float relief_depth = 1.0;
uniform float worn_light = 1.9;
uniform float dirt_height = 0.8;
uniform float swing = 0.0;
uniform bool held = false;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform vec3 dirt_color : source_color = vec3(0.24, 0.17, 0.11);
uniform vec3 moss_dark : source_color = vec3(0.17, 0.21, 0.1);
uniform vec3 moss_light : source_color = vec3(0.33, 0.39, 0.19);

instance uniform float veil : hint_range(0.0, 1.0) = 0.0;

const float DOTS[16] = { 0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34 };

varying vec3 place;
varying vec3 facing;
varying vec4 rim;

void vertex() {
	if (swing > 0.0) {
		vec2 root = MODEL_MATRIX[3].xz;
		float phase = dot(root, vec2(0.71, 1.13));
		float push = swing * wind_force(root, TIME);
		vec3 along = wind_along(MODEL_MATRIX);
		vec3 lean = along * push * (0.5 + 0.7 * sin(TIME * 2.6 + phase));
		lean += cross(along, vec3(0.0, 1.0, 0.0)) * push * 0.45 * sin(TIME * 1.9 + phase * 1.7);
		VERTEX += lean * -VERTEX.y;
	}
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	rim = CUSTOM0;
}

void fragment() {
	if (veil > 0.0) {
		ivec2 dot_at = ivec2(FRAGCOORD.xy) & ivec2(3);
		if (veil > DOTS[dot_at.x + dot_at.y * 4]) {
			discard;
		}
	}
	vec3 stroke = mix(vec3(1.0), texture(picture, UV / size).rgb * 4.0, strength);
	float brush = stroke.g;
	vec2 wall = held ? UV * 2.0 : abs(facing.y) > 0.7 ? place.xz : vec2(place.x + place.z, place.y * 0.7);
	float broad = texture(blots, wall * 0.17).r;
	float fine = texture(blots, wall * 0.83 + 0.37).r;
	vec3 paint = COLOR.rgb * stroke * mix(0.62, 1.3, broad);
	float worn = smoothstep(0.35, 0.75, COLOR.a * (0.35 + 0.5 * brush + 0.45 * fine));
	if (rim.z > 0.0) {
		vec2 left = rim.zw - abs(rim.xy);
		float near = min(left.x, left.y);
		float soft = fwidth(near);
		float edge = 1.0 - smoothstep(0.006, 0.02 + soft, near + (0.5 - broad) * 0.012);
		worn = max(worn, edge * clamp(0.022 / max(soft, 0.0001), 0.0, 1.0) * smoothstep(0.3, 0.8, 0.25 + 0.5 * brush + 0.35 * fine) * 0.85);
	}
	paint = mix(paint, mix(paint, vec3(dot(paint, vec3(0.33))), 0.25) * worn_light + 0.012, worn);
	float dirt = smoothstep(1.0, 0.0, UV2.x / dirt_height + (broad - 0.5) * 0.9 + (fine - 0.5) * 0.5);
	paint = mix(paint, dirt_color * (0.55 + 0.45 * brush), dirt * 0.72);
	float moss = smoothstep(0.42, 0.62, UV2.y + (broad - 0.5) * 0.9 + (fine - 0.5) * 0.6 + (brush - 1.0) * 0.12);
	paint = mix(paint, mix(moss_dark, moss_light, clamp(fine * 1.3 - 0.3 + 0.3 * brush, 0.0, 1.0)), moss * 0.88);
	ALBEDO = paint;
	NORMAL_MAP = texture(relief, UV / size).rgb;
	NORMAL_MAP_DEPTH = relief_depth * (1.0 - 0.6 * moss);
	ROUGHNESS = clamp(roughness + 0.1 * (1.0 - brush) + 0.1 * moss, 0.0, 1.0);
	SPECULAR = 0.3;
}
