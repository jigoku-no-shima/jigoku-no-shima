const float HALF_SPAN = 4.35;
const int NODES = 14;

uniform vec3 nodes[84];

vec3 rope_line(int kind, float x) {
	float side = x / HALF_SPAN;
	vec3 line = kind == 0 ? vec3(3.95, 0.5, -0.37) : (kind == 1 ? vec3(0.99, 0.12, -0.24) : vec3(0.54, 0.08, -0.51));
	return vec3(x, line.x + line.y * side * side, line.z);
}

mat3 lay(vec3 from, vec3 to) {
	vec3 axis = cross(from, to);
	float c = max(dot(from, to), -0.98);
	float k = 1.0 / (1.0 + c);
	return mat3(
		vec3(axis.x * axis.x * k + c, axis.x * axis.y * k + axis.z, axis.x * axis.z * k - axis.y),
		vec3(axis.y * axis.x * k - axis.z, axis.y * axis.y * k + c, axis.y * axis.z * k + axis.x),
		vec3(axis.z * axis.x * k + axis.y, axis.z * axis.y * k - axis.x, axis.z * axis.z * k + c));
}

vec3 rope_node(int first, int i) {
	return nodes[first + clamp(i, 0, NODES - 1)];
}

vec3 swing(vec3 rest, float kind, inout vec3 normal) {
	int rope = int(kind);
	int first = (rope * 2 + (rest.x < 0.0 ? 0 : 1)) * NODES;
	float along = (1.0 - abs(rest.x) / HALF_SPAN) * float(NODES - 1);
	if (along <= 0.0) {
		return rest;
	}
	int i = int(min(along, float(NODES) - 1.001));
	float t = along - float(i);
	vec3 a = rope_node(first, i);
	vec3 b = rope_node(first, i + 1);
	vec3 before = i > 0 ? rope_node(first, i - 1) : a * 2.0 - b;
	vec3 after = i < NODES - 2 ? rope_node(first, i + 2) : b * 2.0 - a;
	vec3 spot = 0.5 * (2.0 * a + (b - before) * t + (2.0 * before - 5.0 * a + 4.0 * b - after) * t * t + (3.0 * a - before - 3.0 * b + after) * t * t * t);
	vec3 way = normalize(mix(b - before, after - a, t));
	mat3 turn = lay(vec3(rest.x < 0.0 ? 1.0 : -1.0, 0.0, 0.0), way);
	normal = turn * normal;
	return spot + turn * (rest - rope_line(rope, rest.x));
}
