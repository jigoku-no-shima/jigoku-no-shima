shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://assets/wind/plant.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform float painted = 0.0;
uniform vec2 stroke_size = vec2(0.4, 0.8);
uniform float foot_dark = 0.45;

varying vec3 place;
varying float own;

void vertex() {
	place = VERTEX;
	own = fract(dot(MODEL_MATRIX[3].xz, vec2(0.371, 0.617)));
	VERTEX = sway(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	vec2 paint = texture(strokes, vec2(place.x + place.z * 0.7, place.y + place.z * 0.3) / stroke_size + own).rg;
	float light = mix(0.5, 1.4, paint.r) * (1.0 - paint.g * 0.35) * mix(1.0 - foot_dark, 1.1, clamp(place.y / full_height, 0.0, 1.0)) * mix(0.9, 1.1, own);
	ALBEDO = albedo * mix(1.0, light, painted);
	ROUGHNESS = roughness;
	EMISSION = gold((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.8;
}
