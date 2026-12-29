shader_type spatial;

uniform vec4 crust : source_color = vec4(0.08, 0.035, 0.03, 1.0);
uniform vec4 deep : source_color = vec4(0.62, 0.07, 0.02, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.4, 0.06, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform float cell_scale = 0.11;
uniform float flow = 0.6;
uniform vec2 flow_dir = vec2(1.0, 0.3);
uniform float stretch = 1.8;
uniform float warp = 1.7;
uniform float bands = 3.0;
uniform float crust_amount = 0.66;
uniform float band_soft = 0.06;
uniform float glow = 2.6;
uniform float heave = 0.08;
instance uniform float flare : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) * (1.0 / 16777215.0);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	const mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = turn * p * 2.02 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v / 0.9375;
}

vec2 flow_space(vec2 xz) {
	vec2 d = normalize(flow_dir);
	vec2 s = vec2(dot(xz, d), dot(xz, vec2(-d.y, d.x)) * stretch);
	return s * cell_scale;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = flow_space(world.xz) * 1.4 - vec2(TIME * flow * cell_scale * 1.4, 0.0);
	VERTEX.y += (fbm(p + vec2(TIME * 0.05, 0.0)) - 0.5) * heave * (2.0 + flare * 4.0);
}

void fragment() {
	float t = TIME;
	vec2 p = flow_space(world.xz);
	vec2 adv = vec2(t * flow * cell_scale, 0.0);
	vec2 q = vec2(fbm(p - adv * 0.4 + vec2(0.0, t * 0.015)), fbm(p + vec2(5.2, 1.3) - adv * 0.4 - vec2(0.0, t * 0.012)));
	vec2 r = vec2(fbm(p + warp * q + vec2(1.7, 9.2) - adv * 0.8), fbm(p + warp * q + vec2(8.3, 2.8) - adv * 0.7));
	float v = fbm(p + warp * r - adv);
	float h = smoothstep(0.25, 0.75, v);
	float swirl = 0.5 + 0.5 * sin((v + r.x * 0.6) * 6.2831 * bands - t * 0.4);
	float streak = smoothstep(0.62, 0.92, swirl) * smoothstep(0.2, 0.55, h);
	float plates = fbm(p * 2.2 + r * 0.8 + vec2(31.0, 7.0) - adv * 2.2);
	float melt = noise(p * 2.6 + vec2(t * 0.05, -t * 0.04) + vec2(3.0, 11.0));
	float cool = plates * 0.8 + melt * 0.25 + (0.5 - h) * 0.3;
	float edge = crust_amount + flare * 0.25;
	float crust_mask = smoothstep(edge - band_soft * 0.5, edge + band_soft * 0.5, cool);
	float rim = smoothstep(edge - band_soft * 2.0, edge - band_soft * 0.4, cool) * (1.0 - crust_mask);
	float g = clamp(h * 0.75 + streak * 0.45 + rim * 0.3 + flare * 0.2, 0.0, 1.0);
	vec3 col = mix(deep.rgb, hot.rgb, smoothstep(0.3 - band_soft, 0.3 + band_soft, g));
	col = mix(col, core.rgb, smoothstep(0.8 - band_soft, 0.8 + band_soft, g));
	float pulse = 0.9 + 0.1 * sin(t * 1.1 + q.x * 9.0);
	vec3 heat = col * (0.5 + 0.6 * g) * pulse;
	vec3 crust_col = mix(crust.rgb, deep.rgb * 0.35, 1.0 - smoothstep(0.0, 0.1, cool - edge));
	ALBEDO = mix(col * 0.2, crust_col, crust_mask);
	EMISSION = heat * glow * (1.0 + flare * 1.2) * (1.0 - crust_mask) + deep.rgb * 0.25 * crust_mask * (1.0 - plates);
	ROUGHNESS = mix(0.45, 0.95, crust_mask);
	SPECULAR = 0.2;
}
