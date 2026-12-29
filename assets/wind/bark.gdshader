shader_type spatial;

#include "res://assets/wind/plant.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.14, 0.08, 0.06);
uniform vec3 light : source_color = vec3(0.45, 0.28, 0.2);
uniform vec2 grain_size = vec2(1.7, 2.6);
uniform vec3 moss_dark : source_color = vec3(0.13, 0.19, 0.09);
uniform vec3 moss_light : source_color = vec3(0.3, 0.42, 0.19);
uniform float moss_height = 1.6;
uniform float relief = 1.6;

varying vec3 place;
varying vec3 outward;
varying vec3 facing;

void vertex() {
	place = VERTEX;
	outward = NORMAL;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	VERTEX = sway(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	vec3 share = pow(abs(normalize(outward)) + 0.001, vec3(6.0));
	share.y *= 0.3;
	share /= share.x + share.y + share.z;
	vec2 shift = fract(MODEL_MATRIX[3].xz * 0.37);
	vec3 paint = texture(strokes, vec2(place.z, -place.y) / grain_size + shift).rgb * share.x
			+ texture(strokes, vec2(place.x, -place.y) / grain_size + shift.yx).rgb * share.z
			+ texture(strokes, place.xz / grain_size + shift).rgb * share.y;
	float foot = clamp(place.y / moss_height, 0.0, 3.0);
	vec3 color = mix(dark, light, smoothstep(0.08, 0.85, paint.r)) * (1.0 - paint.g * 0.4) * mix(0.72, 1.0, smoothstep(0.0, 0.7, foot));
	if (moss_height > 0.0) {
		float blot = texture(blots, vec2(place.x + place.z, place.y * 0.8) * 0.33 + shift).r;
		float damp = dot(normalize(facing), vec3(-0.5, 0.75, -0.35));
		float cover = damp * 0.75 + 0.25 - foot * 0.75 + (blot - 0.5) * 1.5 + (paint.r - 0.5) * 0.6;
		color = mix(color, color * vec3(0.7, 0.8, 0.55), smoothstep(-0.35, 0.0, cover));
		color = mix(color, mix(moss_dark, moss_light, clamp(blot * 0.95 + paint.r * 0.35 - 0.3, 0.0, 1.0)), smoothstep(0.0, 0.18, cover));
	}
	mat3 view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	NORMAL = normalize(NORMAL - relief * (paint.b - 0.5) * normalize(view * vec3(share.z, 0.0, share.x + 0.001)));
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
