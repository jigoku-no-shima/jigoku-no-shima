shader_type spatial;
render_mode unshaded;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float glow = 0.0;
uniform float clock = 0.0;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float flow = noise(place.xz * 0.22 + vec2(clock * 0.12, 0.0)) * 0.65 + noise(place.xz * 0.6 - vec2(0.0, clock * 0.2)) * 0.35;
	float heat = floor(smoothstep(0.25, 0.75, flow) * 4.0 + 0.5) / 4.0;
	vec3 color = mix(vec3(0.35, 0.02, 0.01), vec3(1.0, 0.13, 0.02), smoothstep(0.0, 0.5, heat));
	color = mix(color, vec3(1.0, 0.62, 0.16), smoothstep(0.5, 1.0, heat));
	ALBEDO = color * mix(0.1, 2.2, glow);
}
