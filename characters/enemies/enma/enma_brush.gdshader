shader_type spatial;
render_mode fog_disabled;

uniform float paper = 0.0;
uniform vec3 trail = vec3(0.0);

uniform float reach = 0.33;
uniform float soft = 0.045;
uniform float lies_at = 0.012;

varying float hair;
varying float around;

vec3 bent(vec3 spoke, vec3 axis, vec3 way, vec2 slope) {
	float along = dot(spoke, way);
	return spoke - way * along + (way * slope.y - axis * slope.x) * along;
}

void vertex() {
	hair = smoothstep(-0.235, -0.27, VERTEX.z);
	around = atan(VERTEX.y, VERTEX.x);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, -0.235, 1.0)).xyz;
	vec3 tip = (MODEL_MATRIX * vec4(0.0, 0.0, -0.4, 1.0)).xyz;
	vec3 axis = normalize(tip - root);
	float pressed = smoothstep(0.0, 0.03, paper + lies_at - tip.y);
	if (VERTEX.z < -0.236 && pressed > 0.0) {
		float gone = dot(at - root, axis);
		float room = (root.y - paper - lies_at) / max(-axis.y, 0.5);
		float over = soft * log(1.0 + exp((gone - room) / soft));
		vec3 way = trail + vec3(0.02, 0.0, 0.015);
		way = normalize(way - axis * dot(way, axis));
		float lying = 1.0 / (1.0 + exp((room - gone) / soft));
		vec2 slope = normalize(vec2(lying, 1.0 - lying));
		vec3 spoke = bent(at - root - axis * gone, axis, way, slope);
		vec3 side = cross(way, axis);
		spoke += side * dot(spoke, side) * (0.4 * lying);
		vec3 lands = root + axis * (gone - over) + way * over + spoke;
		lands.y = max(lands.y, paper + 0.003);
		at = mix(at, lands, pressed);
		vec3 facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		facing = mix(facing, bent(facing - axis * dot(facing, axis), axis, way, slope), pressed);
		NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(facing, 0.0)).xyz);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float strands = sin(around * 23.0) * 0.5 + sin(around * 41.0 + 1.3) * 0.5;
	ALBEDO = COLOR.rgb * (1.0 + strands * 0.3 * hair);
	EMISSION = ALBEDO * 0.5;
	ROUGHNESS = mix(0.65, 0.6, hair);
	SPECULAR = 0.3;
}
