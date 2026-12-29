shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.28);
uniform vec3 warm : source_color = vec3(0.95, 0.2, 0.05);
uniform vec3 coal : source_color = vec3(0.1, 0.035, 0.03);
uniform float own : hint_range(0.0, 1.0) = 0.0;
uniform float shown : hint_range(0.0, 1.0) = 1.0;
uniform float grain = 5.0;
uniform float near_fade = 2.6;
uniform float warmth = 0.4;
uniform float shine = 1.5;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float n = noise3(place * grain) * 0.65 + noise3(place * grain * 2.3) * 0.35;
	float left = shown * 1.3 - n - 0.15;
	if (left < 0.0) {
		discard;
	}
	float away = length(VERTEX);
	ivec2 dot_at = ivec2(FRAGCOORD.xy) & ivec2(1);
	if (away < near_fade && float(dot_at.x + 2 * dot_at.y) / 4.0 + 0.05 > away / near_fade) {
		discard;
	}
	float flow = noise3(place * grain * 0.7 + vec3(0.0, -TIME * 0.9, 0.0));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float edge = 1.0 - smoothstep(0.0, 0.14, left);
	float glow = clamp(rim * 0.9 + smoothstep(0.55, 0.75, flow) * 0.55, 0.0, 1.0) * mix(1.0, 0.16, own);
	ALBEDO = mix(coal, COLOR.rgb, own);
	EMISSION = mix(warm, hot, clamp(glow + edge, 0.0, 1.0)) * (glow * shine + edge * 2.4) + ALBEDO * 0.25 + warm * warmth * (1.0 - own);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
