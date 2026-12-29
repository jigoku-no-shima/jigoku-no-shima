shader_type spatial;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://assets/rice/water_rings.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.03, 0.09, 0.13);
uniform vec3 shallow : source_color = vec3(0.1, 0.27, 0.32);
uniform vec3 gleam : source_color = vec3(0.45, 0.75, 0.8);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = COLOR.a;
	float wave = layered_noise(place.xz * 1.6 + vec2(TIME * 0.12, TIME * 0.07));
	float other = layered_noise(place.xz * 2.4 - vec2(TIME * 0.09, -TIME * 0.11) + 40.0);
	float line = smoothstep(0.045, 0.02, abs(wave - other)) * smoothstep(0.35, 0.5, wave);
	vec3 color = mix(deep, shallow, smoothstep(0.55, 0.95, rim + (wave - 0.5) * 0.4));
	vec3 rings = rings_at(place.xz, other);
	line = max(line, max(rings.z, smoothstep(0.12, 0.4, length(rings.xy)) * 0.7));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-rings.x, 0.0, -rings.y, 0.0)).xyz);
	ALBEDO = mix(color, gleam, line * 0.5);
	EMISSION = gleam * (line * 0.12 + smoothstep(0.8, 1.0, rim) * 0.05 + 0.008);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
