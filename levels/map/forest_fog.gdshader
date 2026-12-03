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
uniform vec3 glow : source_color = vec3(0.8, 0.83, 0.82);
uniform float glow_strength = 1.0;
uniform float brightness = 1.0;

void fog() {
	vec2 uv = (WORLD_POSITION.xz - ground_min) / ground_size;
	float floor_y = ground_low + texture(ground, uv).r * ground_range;
	float above = WORLD_POSITION.y - floor_y;
	float vertical = 1.0 - smoothstep(fog_height * 0.4, fog_height, above);
	vec2 to_edge = min(WORLD_POSITION.xz - ground_min, ground_min + ground_size - WORLD_POSITION.xz);
	float side = smoothstep(0.0, edge, min(to_edge.x, to_edge.y));
	DENSITY = density * vertical * side;
	ALBEDO = albedo;
	EMISSION = glow * brightness * glow_strength;
}
