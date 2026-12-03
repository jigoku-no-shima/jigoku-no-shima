shader_type spatial;

uniform vec4 crust : source_color = vec4(0.09, 0.05, 0.05, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.62, 0.15, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.92, 0.55, 1.0);
uniform vec4 deep : source_color = vec4(0.75, 0.12, 0.02, 1.0);
uniform float cell_scale = 0.55;
uniform float seam_width = 0.12;
uniform float flow = 0.06;
uniform float glow = 4.0;
uniform float heave = 0.06;

varying vec3 world;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

vec3 cells(vec2 p, float t) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash2(n + g);
			o = 0.5 + 0.4 * sin(t + 6.2831 * o);
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = n + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(d2 - d1, hash(id), d1);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (fbm(world.xz * 0.4 + TIME * 0.15) - 0.5) * heave * 2.0;
}

void fragment() {
	vec2 drift = vec2(TIME * flow, TIME * flow * 0.4);
	vec2 p = world.xz * cell_scale + drift + vec2(fbm(world.xz * 0.3 + TIME * 0.05)) * 0.8;
	vec3 c = cells(p, TIME * 0.25);
	float pulse = 0.65 + 0.35 * sin(TIME * 1.7 + c.y * 6.2831);
	float swell = fbm(world.xz * 0.25 - drift * 2.0);
	float width = seam_width * (0.6 + swell);
	float seam = 1.0 - smoothstep(0.0, width, c.x);
	float glow_core = 1.0 - smoothstep(0.0, width * 0.35, c.x);
	float plate = smoothstep(0.15, 0.55, c.z) * (0.4 + 0.6 * c.y);
	vec3 crust_col = crust.rgb * (0.7 + 0.6 * plate) + deep.rgb * 0.12 * swell;
	vec3 seam_col = mix(deep.rgb, hot.rgb, seam) + core.rgb * glow_core * 0.6;
	vec3 col = mix(crust_col, seam_col, seam);
	ALBEDO = col * 0.3;
	EMISSION = seam_col * seam * glow * pulse + deep.rgb * 0.25 * (1.0 - seam) * swell;
	ROUGHNESS = mix(0.95, 0.4, seam);
	SPECULAR = 0.2;
}
