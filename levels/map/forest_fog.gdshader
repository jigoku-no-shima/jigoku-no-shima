shader_type fog;

uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec2 ground_min = vec2(24.5, 123.5);
uniform vec2 ground_size = vec2(175.0, 240.0);
uniform float ground_low = -1.0;
uniform float ground_range = 111.0;
uniform float density : hint_range(0.0, 1.0) = 0.11;
uniform float fog_height = 14.4;
uniform float edge = 20.0;
uniform vec3 albedo : source_color = vec3(0.2, 0.2, 0.2);
uniform vec3 night_tint : source_color = vec3(0.86, 1.0, 0.87);
uniform vec3 glow : source_color = vec3(0.8, 0.83, 0.82);
uniform float glow_strength = 1.0;
uniform float brightness = 1.0;
uniform sampler3D lumps : filter_linear, repeat_enable;
uniform float low_density = 0.045;
uniform float low_height = 3.2;
uniform float patch_size = 26.0;

const vec3 EMISSION_STEP = vec3(1.0 / 511.0, 1.0 / 511.0, 1.0 / 255.0);

float grain(ivec3 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u ^ uint(p.z) * 2798796415u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float(n >> 8u) / 16777215.0;
}

void fog() {
	vec2 uv = (WORLD_POSITION.xz - ground_min) / ground_size;
	float floor_y = ground_low + texture(ground, uv).r * ground_range;
	float above = WORLD_POSITION.y - floor_y;
	float vertical = 1.0 - smoothstep(fog_height * 0.4, fog_height, above);
	vec2 to_edge = min(WORLD_POSITION.xz - ground_min, ground_min + ground_size - WORLD_POSITION.xz);
	float side = smoothstep(0.0, edge, min(to_edge.x, to_edge.y));
	vec3 drift = WORLD_POSITION / patch_size + vec3(0.012, 0.0, 0.007) * TIME;
	float wide = textureLod(lumps, drift * 0.41 + 0.3, 0.0).r;
	float fine = textureLod(lumps, drift * vec3(1.0, 1.6, 1.0) - vec3(0.0, 0.01, 0.0) * TIME, 0.0).r;
	float banks = smoothstep(0.4, 0.75, wide * 0.5 + fine * 0.5);
	float low = 1.0 - smoothstep(low_height * 0.15, low_height, above + (0.5 - fine) * 1.6);
	DENSITY = (density * vertical * mix(0.7, 1.3, wide) + low_density * banks * low) * side;
	ALBEDO = albedo;
	EMISSION = glow * mix(night_tint, vec3(1.0), smoothstep(0.35, 0.9, brightness)) * brightness * glow_strength;
	EMISSION += EMISSION_STEP * grain(ivec3(floor(WORLD_POSITION * 16.0)) + ivec3(int(TIME * 60.0))) / max(DENSITY, 0.001);
}
