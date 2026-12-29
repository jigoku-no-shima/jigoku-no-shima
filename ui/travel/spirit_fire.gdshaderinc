uniform vec3 core : source_color = vec3(0.86, 1.0, 1.0);
uniform vec3 flame : source_color = vec3(0.2, 0.68, 0.95);
uniform vec3 fringe : source_color = vec3(0.06, 0.2, 0.75);

float hash(ivec2 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float(n >> 8u) / 16777215.0;
}

float noise(vec2 p) {
	ivec2 cell = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + ivec2(1, 0)), f.x), mix(hash(cell + ivec2(0, 1)), hash(cell + ivec2(1, 1)), f.x), f.y);
}

vec3 fire_ramp(float heat, vec3 hot, vec3 middle, vec3 edge) {
	return edge * smoothstep(0.0, 0.35, heat) + middle * smoothstep(0.15, 0.6, heat) + hot * smoothstep(0.68, 1.0, heat) * 0.8;
}

vec3 spirit_fire(float heat) {
	return fire_ramp(heat, core, flame, fringe);
}
