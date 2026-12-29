shader_type spatial;
render_mode unshaded;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float glow = 0.0;
uniform float clock = 0.0;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float channels(vec2 p) {
	ivec2 cell = ivec2(floor(p));
	float first = 8.0;
	float second = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			ivec2 near = cell + ivec2(x, y);
			vec2 middle = vec2(near) + vec2(hash(near), hash(near + 91)) * 0.8 + 0.1;
			float far = distance(p, middle);
			second = min(second, max(first, far));
			first = min(first, far);
		}
	}
	return second - first;
}

void fragment() {
	vec2 at = place.xz * 0.32 + vec2(clock * 0.03, 0.0);
	at += vec2(noise(place.xz * 0.3), noise(place.zx * 0.3 + 40.0)) * 1.1;
	float heat = 1.0 - smoothstep(0.02, 0.38, channels(at));
	heat *= 0.7 + 0.5 * noise(place.xz * 0.12 - vec2(clock * 0.15, 0.0));
	vec3 color = mix(vec3(0.05, 0.008, 0.006), vec3(1.0, 0.13, 0.015), smoothstep(0.05, 0.5, heat));
	color = mix(color, vec3(1.0, 0.62, 0.16), smoothstep(0.5, 1.0, heat));
	ALBEDO = color * mix(0.1, 2.4, glow);
}
