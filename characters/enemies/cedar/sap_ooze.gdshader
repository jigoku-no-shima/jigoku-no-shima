shader_type spatial;

uniform vec3 amber : source_color = vec3(0.98, 0.6, 0.07);
uniform float len = 0.0;
uniform float thick = 0.018;
uniform float bulb = 0.02;
uniform vec3 droop = vec3(0.0);
uniform float waist = 0.0;
uniform float broken = 0.0;

void vertex() {
	float at = VERTEX.y;
	float left = (1.0 - at) * len;
	float root = exp(-at * len / 0.03);
	float round_end = sqrt(clamp(1.0 - pow(clamp((bulb - left) / bulb, 0.0, 1.0), 2.0), 0.0, 1.0));
	float swell = exp(-pow((left - bulb) / (bulb * 1.3), 2.0));
	float wide = (thick * (0.45 + 0.55 * root + 0.12 * sin(at * len * 40.0)) + (bulb - thick * 0.45) * swell) * round_end;
	wide *= smoothstep(0.0, 0.03, len) * sqrt(clamp(at * len / 0.03, 0.0, 1.0));
	float middle = abs(at * 2.0 - 1.0);
	wide *= (1.0 - waist * (1.0 - middle * middle)) * smoothstep(broken * 1.15 - 0.15, broken * 1.15, middle + 0.0001);
	VERTEX = vec3(NORMAL.x * wide, -at * len, NORMAL.z * wide) + droop * (1.0 - middle * middle);
}

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(amber, amber * vec3(0.85, 0.6, 0.35), rim * rim);
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
	EMISSION = amber * (0.4 - 0.2 * rim);
}
