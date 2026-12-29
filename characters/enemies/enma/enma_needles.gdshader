shader_type spatial;
render_mode cull_back;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform float heat : hint_range(0.0, 1.0) = 1.0;
uniform vec3 iron : source_color = vec3(0.075, 0.062, 0.072);
uniform vec3 worn : source_color = vec3(0.3, 0.235, 0.23);
uniform vec3 warm : source_color = vec3(0.95, 0.2, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.28);

varying vec3 place;
varying float grown;

void vertex() {
	place = VERTEX + vec3(float(INSTANCE_ID) * 1.7, 0.0, 0.0);
	grown = UV.y;
}

void fragment() {
	float away = length(VERTEX);
	ivec2 dot_at = ivec2(FRAGCOORD.xy) & ivec2(1);
	if (away < 2.4 && float(dot_at.x + 2 * dot_at.y) / 4.0 + 0.05 > away / 2.4) {
		discard;
	}
	float stroke = noise3(place * vec3(9.0, 2.2, 9.0));
	float ridge = COLOR.r;
	vec3 metal = mix(iron, worn, smoothstep(0.45, 0.95, ridge * 0.75 + stroke * 0.4));
	metal *= mix(0.8, 1.25, smoothstep(0.35, 0.65, noise3(place * 3.0)));
	float front = grown + (stroke - 0.5) * 0.22;
	float glow = heat * (1.0 - smoothstep(0.02, 0.55, front));
	float vein = heat * (1.0 - smoothstep(0.0, 0.05, abs(noise3(place * vec3(4.0, 1.6, 4.0)) - 0.5))) * (1.0 - smoothstep(0.35, 0.9, grown));
	ALBEDO = metal;
	EMISSION = metal * 0.35 + mix(warm, hot, glow * glow) * glow * 0.95 + warm * vein * 1.1;
	ROUGHNESS = 0.45;
	SPECULAR = 0.45;
}
