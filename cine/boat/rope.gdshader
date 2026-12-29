shader_type spatial;
render_mode cull_back;

const int MOST = 320;

uniform vec3 path[MOST];
uniform vec3 side[MOST];
uniform int rings = 2;
uniform float radius = 0.017;
uniform vec3 color : source_color = vec3(0.6, 0.44, 0.2);
uniform vec3 groove : source_color = vec3(0.17, 0.1, 0.04);
uniform vec3 whipping : source_color = vec3(0.3, 0.05, 0.12);
uniform float whipped = 0.0;

varying float depth;
varying flat int ring;

void vertex() {
	int i = int(VERTEX.z + 0.5);
	vec3 along = normalize(path[min(i + 1, rings - 1)] - path[max(i - 1, 0)]);
	vec3 n = side[i];
	vec3 b = cross(along, n);
	depth = length(VERTEX.xy);
	ring = i;
	NORMAL = n * VERTEX.x + b * VERTEX.y + along * 0.001;
	VERTEX = path[i] + (n * VERTEX.x + b * VERTEX.y) * radius;
}

void fragment() {
	vec3 tint = mix(groove, color, smoothstep(0.74, 0.92, depth));
	if (float(rings - 1 - ring) < whipped) {
		tint = whipping;
	}
	ALBEDO = tint;
	ROUGHNESS = 0.92;
}
