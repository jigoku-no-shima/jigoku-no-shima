shader_type spatial;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 crust : source_color = vec3(0.09, 0.05, 0.05);
uniform vec3 low : source_color = vec3(0.62, 0.1, 0.05);
uniform vec3 mid : source_color = vec3(0.95, 0.38, 0.08);
uniform vec3 high : source_color = vec3(1.0, 0.78, 0.32);
uniform float bottom = 0.0;
uniform float height = 0.2;
uniform float grain = 13.0;
uniform float heat = 1.0;
uniform float brightness = 1.3;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float n = noise3(spot * grain - vec3(0.0, TIME * 0.5, 0.0)) * 0.65 + noise3(spot * grain * 2.3 + vec3(0.0, TIME * 0.35, 4.0)) * 0.35;
	float breath = 0.07 * sin(TIME * 1.3 + spot.x * 5.0) + 0.05 * sin(TIME * 3.1);
	float hot = heat - (spot.y - bottom) / height + (n - 0.5) * 1.5 + breath;
	vec3 glow = low * smoothstep(0.18, 0.22, hot);
	glow = mix(glow, mid, smoothstep(0.42, 0.46, hot));
	glow = mix(glow, high, smoothstep(0.74, 0.78, hot));
	ALBEDO = crust;
	ROUGHNESS = 0.95;
	EMISSION = glow * brightness;
}
