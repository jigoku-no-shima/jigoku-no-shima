shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://levels/map/seal_swing.gdshaderinc"
#include "res://assets/wind/cloth.gdshaderinc"

uniform vec3 base : source_color = vec3(0.84, 0.68, 0.28);
uniform vec3 glow : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.85, 0.45);
uniform float fire = 0.0;
uniform float burn_length = 3.0;
uniform float strain = 0.0;
uniform vec3 snapped = vec3(-1.0);
uniform float eat_speed = 4.4;

varying vec3 rest;
varying flat float kind;

const float CROSS = 3.0;

float fuse(vec2 p) {
	float side = abs(p.x);
	if (kind < 0.5) {
		return min(5.84 + side, 6.07 + abs(side - 3.63));
	}
	if (kind < 1.5) {
		return side;
	}
	if (kind < 2.5) {
		return 0.3 + side;
	}
	vec2 q = vec2(side, p.y);
	vec2 up = q - vec2(0.28, -0.14);
	vec2 down = q - vec2(0.0, 3.98);
	float off_up = abs(up.x * 0.799 - up.y * 0.601);
	float off_down = abs(down.x * -0.742 - down.y * 0.67);
	return off_up < off_down ? 0.5 + length(up) : 2.9 + distance(q, vec2(1.85, 1.7));
}

void vertex() {
	rest = VERTEX;
	kind = floor(UV.x + 0.5);
	VERTEX = mix(blow(VERTEX, MODEL_MATRIX, TIME), VERTEX, smoothstep(0.0, 0.3, strain));
	if (kind < CROSS) {
		float side = abs(VERTEX.x);
		float slack = max(1.0 - side * side / (HALF_SPAN * HALF_SPAN), 0.0);
		VERTEX.z += slack * strain * (0.3 + 0.05 * sin(TIME * 43.0 + VERTEX.x * 3.0));
		VERTEX.y += slack * strain * 0.04 * sin(TIME * 37.0 + VERTEX.x * 5.0 + kind);
		float loose = snapped[int(kind)];
		if (loose > 0.0) {
			vec3 facing = NORMAL;
			VERTEX = swing(rest, kind, facing);
			NORMAL = facing;
		}
	}
}

void fragment() {
	float n = layered_noise(rest.xy * 7.0 + rest.z * 5.0);
	float lit = fire - fuse(rest.xy) + (n - 0.5) * 0.5;
	float left = burn_length - lit;
	if (kind < CROSS) {
		float cut = snapped[int(kind)];
		left = cut > 0.0 ? abs(rest.x) - cut * eat_speed + (n - 0.5) * 0.7 : 1.0;
	}
	if (left < 0.0) {
		discard;
	}
	float burnt = smoothstep(0.0, 0.3, lit);
	float front = burnt * (1.0 - smoothstep(0.3, 1.1, lit));
	float edge = 1.0 - smoothstep(0.0, 0.35, left);
	float veins = smoothstep(0.45, 0.75, layered_noise(rest.xy * 9.0 + vec2(0.0, TIME * 1.5)));
	ALBEDO = mix(base, vec3(0.03, 0.022, 0.02), burnt);
	ROUGHNESS = 0.95;
	EMISSION = mix(glow, hot, front) * front * 3.0 + glow * veins * burnt * 1.4 + mix(glow, hot, edge) * edge * burnt * 4.0;
}
