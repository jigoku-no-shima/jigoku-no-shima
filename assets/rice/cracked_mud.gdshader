shader_type spatial;
render_mode depth_draw_never;

uniform vec3 mud : source_color = vec3(0.43, 0.31, 0.2);
uniform vec3 mud_light : source_color = vec3(0.57, 0.43, 0.29);
uniform vec3 crack : source_color = vec3(0.14, 0.09, 0.055);
uniform vec3 damp : source_color = vec3(0.27, 0.175, 0.105);
uniform float plate = 0.72;
uniform int corners = 0;
uniform vec2 rim[48];

instance uniform float spread = -10000.0;
instance uniform vec2 inflow = vec2(0.0);

varying vec3 world;

float grain(ivec3 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u ^ uint(p.z) * 2798796415u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float(n >> 8u) / 16777215.0;
}

float cloud(vec2 at, int seed) {
	ivec2 home = ivec2(floor(at));
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(ivec3(home, seed)), grain(ivec3(home + ivec2(1, 0), seed)), f.x), mix(grain(ivec3(home + ivec2(0, 1), seed)), grain(ivec3(home + ivec2(1, 1), seed)), f.x), f.y);
}

float rim_gap(vec2 at) {
	float nearest = 1000.0;
	for (int i = 0; i < corners; i++) {
		vec2 a = rim[i];
		vec2 b = rim[(i + 1) % corners] - a;
		vec2 p = at - a;
		nearest = min(nearest, length(p - b * clamp(dot(p, b) / max(dot(b, b), 0.0001), 0.0, 1.0)));
	}
	return nearest;
}

vec4 plates(vec2 at, int seed) {
	ivec2 home = ivec2(floor(at));
	vec2 mine = vec2(0.0);
	float best = 9.0;
	float tone = 0.0;
	for (int k = 0; k < 9; k++) {
		ivec2 cell = home + ivec2(k % 3 - 1, k / 3 - 1);
		vec2 spot = vec2(cell) + 0.08 + 0.84 * vec2(grain(ivec3(cell, seed)), grain(ivec3(cell, seed + 1)));
		float gap = distance(at, spot);
		if (gap < best) {
			best = gap;
			mine = spot;
			tone = grain(ivec3(cell, seed + 2));
		}
	}
	float edge = 9.0;
	vec2 out_way = vec2(0.0);
	for (int k = 0; k < 25; k++) {
		ivec2 cell = home + ivec2(k % 5 - 2, k / 5 - 2);
		vec2 spot = vec2(cell) + 0.08 + 0.84 * vec2(grain(ivec3(cell, seed)), grain(ivec3(cell, seed + 1)));
		if (distance(spot, mine) > 0.001) {
			vec2 way = normalize(spot - mine);
			float gap = dot(0.5 * (spot + mine) - at, way);
			if (gap < edge) {
				edge = gap;
				out_way = way;
			}
		}
	}
	return vec4(edge, tone, out_way);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ground = world.xz;
	float broad = cloud(ground * 0.55, 11) * 0.65 + cloud(ground * 1.7, 12) * 0.35;
	float small = cloud(ground * 5.0, 13) * 0.6 + cloud(ground * 12.0, 14) * 0.4;
	vec2 bend = vec2(cloud(ground * 2.3, 15), cloud(ground * 2.3, 16)) - 0.5 + (vec2(cloud(ground * 7.0, 17), cloud(ground * 7.0, 18)) - 0.5) * 0.3;
	vec2 at = ground / plate + bend * 0.42;
	float soft = fwidth(at.x) + fwidth(at.y);
	float near = 1.0 - smoothstep(0.25, 0.9, soft);
	vec4 big = plates(at, 1);
	float split = step(0.45, big.y) * smoothstep(0.35, 0.6, broad);
	float wide = mix(0.008, 0.075, smoothstep(0.25, 0.8, cloud(ground * 1.3, 19)));
	float open = 1.0 - smoothstep(wide * 0.5, wide + 0.02 + soft, big.x);
	if (split > 0.0) {
		open = max(open, split * 0.75 * (1.0 - smoothstep(0.004, 0.035 + soft * 2.3, plates(at * 2.3 + 40.0, 5).x)));
	}
	float lip = smoothstep(0.2, 0.05, big.x) * (1.0 - open);
	float tone = big.y;

	float gap = corners > 0 ? rim_gap(ground) : 5.0;
	float dry = smoothstep(0.35, 1.7, gap + (broad - 0.5) * 1.3);
	vec3 paint = mix(mud, mud_light, clamp(tone * 0.55 + broad * 0.5 - 0.12, 0.0, 1.0));
	paint *= 0.88 + 0.24 * small;
	paint = mix(damp * (0.85 + 0.3 * small), paint, dry);
	paint = mix(paint, paint * 1.25, lip * (0.4 + 0.6 * tone) * dry * near);
	paint = mix(paint, paint * 0.8, smoothstep(0.16, 0.34, big.x) * 0.45);
	ALBEDO = mix(paint, crack, open * mix(0.5, 1.0, dry) * near + 0.2 * (1.0 - near));
	float curl = lip * (0.25 + 0.5 * tone) * dry * near;
	vec3 up = normalize(vec3(-big.z * curl + (tone - 0.5) * 0.12, 1.0, -big.w * curl + (fract(tone * 7.3) - 0.5) * 0.12));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float ahead = spread - distance(ground, inflow) + 1.1 - 0.9 * tone + lip * 0.25;
	float wet = smoothstep(0.0, 0.9, ahead);
	ALBEDO *= mix(vec3(1.0), vec3(0.4, 0.38, 0.36), wet);
	ALPHA = smoothstep(0.05, 0.6, gap + (small - 0.5) * 0.3 * smoothstep(0.0, 0.2, gap) + (broad - 0.5) * 0.4 * smoothstep(0.0, 0.3, gap));
	ROUGHNESS = mix(1.0, 0.85, wet);
	SPECULAR = mix(0.05, 0.12, wet);
}
