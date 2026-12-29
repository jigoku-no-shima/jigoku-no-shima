shader_type spatial;
render_mode unshaded;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.05, 0.22, 0.85);
uniform vec3 color : source_color = vec3(0.15, 0.45, 1.0);
uniform vec3 hot : source_color = vec3(0.7, 0.9, 1.0);
uniform vec3 lean = vec3(0.0);
uniform float base = -0.115;
uniform float tall = 0.555;
uniform float heat = 0.0;
uniform float shade = 0.0;
uniform float flash = 0.0;
uniform float seed = 0.0;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
	float h = clamp((VERTEX.y - base) / tall, 0.0, 1.0);
	float tip = clamp((h - 0.52) / 0.48, 0.0, 1.0);
	float t = TIME + seed;
	vec3 drift = vec3(sin(t * 4.1 + h * 4.0), sin(t * 6.0) * 0.8, cos(t * 3.3 + h * 5.0)) * 0.05;
	mat3 turn = mat3(MODEL_MATRIX);
	vec3 local_lean = (transpose(turn) * lean) / dot(turn[1], turn[1]);
	VERTEX += (drift - local_lean * 0.5) * tip * tip;
}

void fragment() {
	float h = clamp((lpos.y - base) / tall, 0.0, 1.0);
	vec3 out_way = (lpos - vec3(0.0, base + tall * 0.32, 0.0)) * vec3(1.0, 0.7, 1.0);
	float facing = clamp(dot(normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * out_way), normalize(VIEW)), 0.0, 1.0);
	facing = facing * facing;
	float n = noise3(lpos * vec3(11.0, 8.0, 11.0) + vec3(seed, seed - TIME * 2.2, seed));
	float v = facing * 0.8 + (n - 0.5) * 0.6 - h * 0.3 + heat * 0.25 - shade * 0.6;
	vec3 col = deep;
	col = mix(col, mix(color, hot, 0.45) * 1.15, smoothstep(0.24, 0.28, v));
	col = mix(col, hot * 1.3, smoothstep(0.52, 0.56, v));
	ALBEDO = mix(col, vec3(2.0), flash);
}
