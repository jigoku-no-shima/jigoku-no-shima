shader_type spatial;

uniform vec3 steel : source_color = vec3(0.3, 0.32, 0.35);
uniform vec3 deep_heat : source_color = vec3(0.85, 0.12, 0.03);
uniform vec3 high_heat : source_color = vec3(1.0, 0.5, 0.13);
uniform float strength = 1.2;

void fragment() {
	float heat = smoothstep(0.16, 0.6, UV.x) * (0.92 + 0.08 * sin(TIME * 1.7 + UV.x * 5.0));
	ALBEDO = mix(steel * (0.75 + 0.5 * step(0.5, UV.y)), deep_heat * 0.4, heat);
	EMISSION = mix(deep_heat, high_heat, smoothstep(0.35, 1.0, heat + (UV.y - 0.5) * 0.3)) * heat * strength;
	ROUGHNESS = 0.6;
}
