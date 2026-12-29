shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 dark : source_color = vec3(0.2, 0.18, 0.19);
uniform vec3 pale : source_color = vec3(0.46, 0.43, 0.44);
uniform vec3 ember : source_color = vec3(0.9, 0.22, 0.08);
uniform float thickness : hint_range(0.0, 1.0) = 0.8;

varying flat float seed;
varying flat float age;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	age = INSTANCE_CUSTOM.y;
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	facing = facing * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[0].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float turn = seed * 3.0 + age * (seed - 180.0) * 0.006;
	vec2 spun = vec2(at.x * cos(turn) - at.y * sin(turn), at.x * sin(turn) + at.y * cos(turn));
	float lumps = layered_noise(spun * 2.6 + seed);
	float away = length(at) + (lumps - 0.5) * 0.7;
	float body = 1.0 - smoothstep(0.42, 0.78, away);
	float rim = 1.0 - smoothstep(0.7, 1.0, length(at));
	float life = smoothstep(0.0, 0.1, age) * (1.0 - smoothstep(0.55, 1.0, age));
	float high = smoothstep(-0.5, 0.7, -at.y + (lumps - 0.5) * 1.6);
	NORMAL = normalize(vec3(at.x, -at.y, 0.9));
	ALBEDO = mix(dark, pale, high * 0.7 + age * 0.3);
	EMISSION = ember * (1.0 - high) * pow(1.0 - age, 6.0) * 0.35;
	ALPHA = body * rim * life * thickness;
}
