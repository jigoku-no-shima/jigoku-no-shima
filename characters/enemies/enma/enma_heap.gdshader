shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 ash = vec3(0.4);

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float soft = noise2(place.xz * 3.0) * 0.6 + noise2(place.xz * 9.0) * 0.4;
	float grain = noise2(place.xz * 46.0);
	float coal = smoothstep(0.8, 0.95, noise2(place.xz * 31.0 + 5.0));
	ALBEDO = ash * mix(0.72, 1.12, soft) * mix(0.86, 1.12, grain) * mix(1.0, 0.6, coal);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(noise2(place.xz * 24.0) - 0.5, 0.0, noise2(place.xz * 24.0 + 9.0) - 0.5, 0.0)).xyz * 0.7);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
