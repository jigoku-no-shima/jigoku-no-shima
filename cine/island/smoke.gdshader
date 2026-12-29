shader_type spatial;
render_mode specular_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float count = 84.0;
uniform float clock = 0.0;
uniform float glow = 0.0;
uniform float rise = 175.0;
uniform float speed = 0.022;
uniform vec2 wind = vec2(105.0, 28.0);
uniform vec3 smoke_color : source_color = vec3(0.17, 0.17, 0.2);
uniform vec3 crater_color : source_color = vec3(1.0, 0.2, 0.05);

varying float life;
varying vec3 place;
varying vec3 middle;
varying float seed;

void vertex() {
	int id = INSTANCE_ID;
	float a = hash(ivec2(id, 5));
	float b = hash(ivec2(id, 17));
	seed = a * 40.0;
	life = fract((float(id) + a * 0.7) / count + clock * speed);
	float spread = 9.0 + 52.0 * life;
	float turn = b * 6.2831 + life * 1.5;
	middle = NODE_POSITION_WORLD + vec3(cos(turn) * spread * a, rise * pow(life, 0.8), sin(turn) * spread * a);
	middle.xz += wind * pow(life, 1.7);
	float big = mix(12.0, 48.0, pow(life, 0.75)) * (0.75 + 0.5 * b) * smoothstep(0.0, 0.07, life);
	vec3 ball = normalize(VERTEX);
	float lump = noise(ball.xz * 2.2 + seed) * 0.5 + noise(ball.yx * 2.9 + seed + 7.0) * 0.4;
	place = middle + VERTEX * vec3(1.0, 0.82, 1.0) * big * (0.5 + lump * 0.95);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	NORMAL = ball;
}

void fragment() {
	vec3 n = normalize(mix(normalize(cross(dFdy(VERTEX), dFdx(VERTEX))), NORMAL, 0.9));
	NORMAL = n;
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float torn = noise(place.xz * 0.11 + seed) * 0.5 + noise(place.yx * 0.16 + seed) * 0.5;
	if (torn < smoothstep(0.45, 1.0, life) * 1.05) {
		discard;
	}
	float above = place.y - NODE_POSITION_WORLD.y;
	float under = clamp(0.5 - up.y * 0.6, 0.0, 1.0);
	float heat = exp(-max(above - 12.0, 0.0) / 30.0) * mix(0.12 + 1.9 * under * under, 0.55, 0.3);
	ALBEDO = smoke_color;
	ROUGHNESS = 1.0;
	EMISSION = crater_color * heat * glow * 1.5 + vec3(1.0, 0.5, 0.15) * glow * pow(max(1.0 - above / 34.0, 0.0), 2.0) * under;
}
