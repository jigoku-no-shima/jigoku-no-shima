shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, diffuse_lambert_wrap;

#include "res://assets/vfx/smoke_volume.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform float own_light : hint_range(0.0, 1.0) = 0.0;
uniform float fullness = 1.15;
uniform float thickness = 2.1;
uniform float raggedness = 0.95;

varying flat vec3 middle;
varying flat vec3 shift;
varying flat float radius;

void vertex() {
	middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	radius = length(MODEL_MATRIX[0].xyz) * abs(VERTEX.x) * fullness;
	shift = vec3(float(INSTANCE_ID % 61) * 0.37, INSTANCE_CUSTOM.x * 0.9 - INSTANCE_CUSTOM.y * 0.3, float(INSTANCE_ID % 23) * 0.61);
	float away = length(middle);
	vec3 back = -middle / max(away, 0.001);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), back));
	float wide = radius * clamp(away / sqrt(max(away * away - radius * radius, 0.01)), 1.0, 2.5);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = middle + (right * sign(VERTEX.x) + cross(back, right) * sign(VERTEX.y)) * wide;
}

void fragment() {
	Smoke smoke = march(normalize(VERTEX), middle, radius, ray_end(SCREEN_UV, INV_PROJECTION_MATRIX), mat3(INV_VIEW_MATRIX), shift, raggedness);
	vec3 front = mat3(VIEW_MATRIX) * smoke.front;
	vec3 paint = COLOR.rgb * tint.rgb * mix(0.84, 1.06, smoothstep(-0.6, 0.6, smoke.front.y));
	ALBEDO = paint * (1.0 - own_light);
	EMISSION = paint * own_light;
	ROUGHNESS = 1.0;
	NORMAL = normalize(front + vec3(0.0, 0.0, 0.15));
	LIGHT_VERTEX = middle + front * radius;
	ALPHA = (1.0 - exp(-smoke.amount * thickness)) * COLOR.a * tint.a * smoothstep(0.35, 1.5, length(middle) / max(radius, 0.3));
}
