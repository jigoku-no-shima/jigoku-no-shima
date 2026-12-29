shader_type spatial;

uniform vec3 color : source_color = vec3(0.3, 0.21, 0.13);
uniform float spin = 9.0;
uniform float glow = 0.0;

varying vec3 paint;

float chance(uint n) {
	n = (n << 13u) ^ n;
	n = n * (n * n * 15731u + 789221u) + 1376312589u;
	return float(n & 0x7fffffffu) / 2147483647.0;
}

void vertex() {
	uint one = uint(INSTANCE_ID) * 5u + 3u;
	vec3 axis = normalize(vec3(chance(one), chance(one + 1u), chance(one + 2u)) * 2.0 - vec3(1.0, 1.0, 0.98));
	float mood = chance(one + 3u);
	float age = INSTANCE_CUSTOM.y;
	float angle = mood * 6.283 + age * spin * (0.4 + chance(one + 4u));
	float s = sin(angle);
	float c = cos(angle);
	float k = 1.0 - c;
	mat3 turn = mat3(
		vec3(axis.x * axis.x * k + c, axis.x * axis.y * k + axis.z * s, axis.x * axis.z * k - axis.y * s),
		vec3(axis.x * axis.y * k - axis.z * s, axis.y * axis.y * k + c, axis.y * axis.z * k + axis.x * s),
		vec3(axis.x * axis.z * k + axis.y * s, axis.y * axis.z * k - axis.x * s, axis.z * axis.z * k + c));
	VERTEX = turn * VERTEX * (1.0 - smoothstep(0.8, 1.0, age));
	NORMAL = turn * NORMAL;
	paint = color * COLOR.rgb * mix(0.78, 1.2, mood);
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	EMISSION = color * glow;
}
