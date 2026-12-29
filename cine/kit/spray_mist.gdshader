shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float age = 0.0;
uniform float life = 1.6;
uniform float power = 7.0;
uniform float spread = 0.6;
uniform float breadth = 1.0;
uniform float size = 0.9;
uniform float strength = 0.6;
uniform int seed = 1;
uniform vec3 tint : source_color = vec3(0.8, 0.92, 1.0);

varying vec2 spot;
varying flat float part;
varying flat float mark;

void vertex() {
	ivec2 key = ivec2(INSTANCE_ID, seed * 131 + 7);
	float a = hash(key);
	float b = hash(key + ivec2(0, 11));
	float c = hash(key + ivec2(0, 23));
	mark = hash(key + ivec2(0, 37)) * 60.0;
	float time = max(age - a * 0.15 * life, 0.0);
	part = clamp(time / (life * mix(0.6, 1.0, b)), 0.0, 1.0);
	float turn = c * TAU;
	vec3 way = normalize(vec3(cos(turn) * spread * b, 1.0, sin(turn) * spread * b)) * power * mix(0.25, 0.75, a);
	float slow = (1.0 - exp(-time * 2.6)) / 2.6;
	mat3 turned = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 world = NODE_POSITION_WORLD + turned * (vec3((c - 0.5) * breadth, 0.0, 0.0) + way * slow) + vec3(0.0, -1.3 * time * time, 0.0);
	spot = VERTEX.xy;
	float grow = size * mix(0.6, 1.3, b) * mix(0.35, 1.5, sqrt(part)) * step(0.0001, time);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz + vec3(VERTEX.xy * grow, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.6));
}

void fragment() {
	float away = length(spot);
	float ragged = noise(spot * 2.6 + mark) * 0.6 + noise(spot * 6.0 - mark) * 0.4;
	float body = 1.0 - away + (ragged - 0.5) * 0.9 - part * 0.75;
	float shape = smoothstep(0.12, 0.3, body) * 0.55 + smoothstep(0.42, 0.55, body) * 0.45;
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = tint * 0.14;
	ALPHA = shape * strength * (1.0 - smoothstep(0.75, 1.0, away)) * (1.0 - part * part);
}
