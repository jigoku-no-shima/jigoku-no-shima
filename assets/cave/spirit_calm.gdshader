shader_type spatial;
render_mode unshaded;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.48, 0.97, 1.0);
uniform vec3 edge : source_color = vec3(0.25, 0.8, 0.9);
uniform vec3 heart : source_color = vec3(0.82, 1.0, 1.0);
uniform float base = -0.115;
uniform float tall = 0.555;

varying vec3 lpos;
varying flat float seed;

void vertex() {
	lpos = VERTEX;
	seed = fract(dot(NODE_POSITION_WORLD, vec3(0.137, 0.071, 0.193))) * 40.0;
	float h = clamp((VERTEX.y - base) / tall, 0.0, 1.0);
	float tip = smoothstep(0.42, 1.0, h);
	float t = TIME * 1.5 + seed;
	vec2 sway = vec2(sin(t * 1.9 - h * 4.5), cos(t * 1.6 - h * 5.0)) * 0.075;
	float lick = (noise2(vec2(atan(VERTEX.z, VERTEX.x + 0.0001) * 1.2 + seed, h * 2.5 - t * 1.6)) - 0.5) * 0.16;
	VERTEX.xz += sway * tip * tip + normalize(VERTEX.xz + vec2(0.0001)) * lick * tip * (1.0 - tip * 0.6);
	VERTEX.y += (sin(t * 2.3) * 0.5 + lick * 4.0) * 0.05 * tip * tip;
}

void fragment() {
	float h = clamp((lpos.y - base) / tall, 0.0, 1.0);
	vec3 out_way = (lpos - vec3(0.0, base + tall * 0.3, 0.0)) * vec3(1.0, 0.65, 1.0);
	float facing = clamp(dot(normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * out_way), normalize(VIEW)), 0.0, 1.0);
	float flow = noise3(lpos * vec3(8.0, 5.0, 8.0) + vec3(seed, seed - TIME * 1.1, seed));
	float v = facing * 0.75 + (flow - 0.5) * 0.7 - h * 0.25;
	vec3 look = mix(edge, color, smoothstep(0.08, 0.2, v));
	ALBEDO = mix(look, heart, smoothstep(0.42, 0.62, v) * 0.75);
}
