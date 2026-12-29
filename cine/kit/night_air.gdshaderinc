uniform vec3 horizon_color : source_color = vec3(0.13, 0.19, 0.29);
uniform vec3 top_color : source_color = vec3(0.025, 0.04, 0.09);
uniform float sky_curve = 5.0;
uniform vec3 glow_color : source_color = vec3(0.42, 0.55, 0.78);
uniform vec3 glow_dir = vec3(0.0, 0.3, -1.0);
uniform float glow_power = 0.5;
uniform vec3 flash_color : source_color = vec3(0.6, 0.74, 1.0);
uniform vec3 flash_dir = vec3(0.0, 0.2, -1.0);
uniform float flash = 0.0;

vec3 air(vec3 dir) {
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 color = mix(horizon_color, top_color, 1.0 - pow(1.0 - up, sky_curve));
	float near = max(dot(dir, glow_dir), 0.0);
	color += glow_color * glow_power * (pow(near, 5.0) * 0.22 + pow(near, 40.0) * 0.4);
	float struck = max(dot(dir, flash_dir), 0.0);
	return color + flash_color * flash * (0.1 + 0.55 * pow(struck, 5.0));
}
