shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://assets/wind/cloth.gdshaderinc"

uniform vec3 base : source_color = vec3(0.97);
uniform vec3 glow : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.85, 0.45);
uniform float size = 0.67;
uniform float burn = 0.0;
uniform float heat = 0.0;
uniform float seed = 0.0;

varying vec2 rest;

void vertex() {
	rest = VERTEX.xy;
	float curl = burn * 4.2;
	VERTEX = mix(blow(VERTEX, MODEL_MATRIX, TIME), VERTEX, smoothstep(0.0, 0.15, burn));
	if (curl > 0.01) {
		float down = -rest.y / size;
		VERTEX.y = -sin(curl * down) / curl * size;
		VERTEX.z += (1.0 - cos(curl * down)) / curl * size;
	}
}

void fragment() {
	float n = layered_noise(rest * 11.0 + seed);
	float left = 1.45 + rest.y / size - burn * 1.75 + (n - 0.5) * 0.45;
	if (burn > 0.0 && left < 0.0) {
		discard;
	}
	float close = burn > 0.0 ? 1.0 - smoothstep(0.0, 0.45, left) : 0.0;
	float edge = burn > 0.0 ? 1.0 - smoothstep(0.0, 0.16, left) : 0.0;
	ALBEDO = mix(base, vec3(0.05, 0.03, 0.02), close);
	ROUGHNESS = 0.95;
	EMISSION = mix(glow, hot, edge) * edge * 4.0 + glow * close * 0.8 + mix(glow, hot, heat * 0.25) * heat * 0.55;
}
