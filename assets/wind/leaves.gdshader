shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/plant.gdshaderinc"

uniform sampler2D leaves : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.05, 0.15, 0.07);
uniform vec3 mid : source_color = vec3(0.12, 0.35, 0.12);
uniform vec3 light : source_color = vec3(0.38, 0.62, 0.25);
uniform vec3 other : source_color = vec3(0.5, 0.55, 0.2);
uniform float mixed = 0.25;

varying float shade;
varying float own;

void vertex() {
	shade = COLOR.r;
	own = fract(dot(MODEL_MATRIX[3].xz, vec2(0.371, 0.617)));
	VERTEX = sway(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	vec4 leaf = texture(leaves, UV);
	float tone = clamp(leaf.r * 0.62 + shade * 0.5 - 0.04, 0.0, 1.0);
	vec3 paint = tone < 0.5 ? mix(dark, mid, tone * 2.0) : mix(mid, light, tone * 2.0 - 1.0);
	paint = mix(paint, other * (0.25 + tone), mixed * smoothstep(0.35, 1.0, leaf.g * 0.7 + own * 0.45));
	ALBEDO = paint * mix(0.88, 1.08, own);
	ALPHA = leaf.a * (1.0 + 0.1 * min(textureQueryLod(leaves, UV).x, 2.0));
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = paint * 0.13;
	EMISSION = gold((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * (0.15 + tone);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
