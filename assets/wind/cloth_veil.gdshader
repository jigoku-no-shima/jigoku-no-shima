shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_draw_always;

#include "res://assets/wind/cloth.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform sampler2D picture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float strokes : hint_range(0.0, 1.0) = 0.0;
uniform float stroke_size = 0.7;

varying vec3 rest;
varying vec3 rest_side;

void vertex() {
	rest = VERTEX;
	rest_side = abs(NORMAL);
	VERTEX = blow(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	float tone = 1.0;
	if (strokes > 0.0) {
		vec2 sheet = rest_side.y > 0.7 ? rest.xz : vec2(rest_side.x > rest_side.z ? rest.z : rest.x, rest.y);
		float brush = texture(picture, sheet / stroke_size).g;
		float broad = texture(picture, sheet.yx / stroke_size * 0.23 + 0.37).g;
		tone = mix(1.0, 0.36 + 0.72 * brush + 0.58 * broad, strokes);
	}
	ALBEDO = albedo * tone;
	ROUGHNESS = roughness;
}
