uniform mat4 hull_from_world = mat4(1.0);
uniform float hull_cut = 0.0;

const vec4 HULL_LOW[7] = vec4[](vec4(-2.93, 0.03, 0.55, 0.0), vec4(-2.33, 0.2, 0.26, 0.0), vec4(-1.7, 0.4, 0.14, 0.0), vec4(-0.9, 0.55, 0.05, 0.0), vec4(1.0, 0.6, 0.02, 0.0), vec4(2.0, 0.56, 0.05, 0.0), vec4(2.86, 0.46, 0.15, 0.0));
const vec2 HULL_TOP[7] = vec2[](vec2(0.04, 1.3), vec2(0.44, 1.02), vec2(0.7, 0.81), vec2(0.83, 0.7), vec2(0.86, 0.67), vec2(0.8, 0.71), vec2(0.64, 0.79));

bool inside_hull(vec3 world) {
	vec3 p = (hull_from_world * vec4(world, 1.0)).xyz;
	if (hull_cut < 0.5 || p.z < HULL_LOW[0].x || p.z > HULL_LOW[6].x) {
		return false;
	}
	for (int i = 0; i < 6; i++) {
		if (p.z <= HULL_LOW[i + 1].x) {
			float s = (p.z - HULL_LOW[i].x) / (HULL_LOW[i + 1].x - HULL_LOW[i].x);
			vec2 low = mix(HULL_LOW[i].yz, HULL_LOW[i + 1].yz, s);
			vec2 top = mix(HULL_TOP[i], HULL_TOP[i + 1], s);
			float h = (p.y - low.y) / (top.y - low.y);
			return h > 0.0 && h < 1.0 && abs(p.x) < mix(low.x, top.x, h) - 0.02;
		}
	}
	return false;
}
