shader_type spatial;
render_mode cull_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 lining : source_color = vec3(0.3, 0.11, 0.12);
uniform vec3 legs[4];
uniform float lift = 0.0;

const float HINGE = 0.505;

float gap(vec3 spot) {
	float near = 1.0;
	for (int i = 0; i < 4; i += 2) {
		vec3 bone = legs[i + 1] - legs[i];
		float along = clamp(dot(spot - legs[i], bone) / max(dot(bone, bone), 0.0001), 0.0, 1.0);
		near = min(near, length(spot - legs[i] - bone * along) - mix(0.088, 0.066, along));
	}
	return near;
}

void vertex() {
	if (lift > 0.0 && VERTEX.y < HINGE) {
		vec3 outward = normalize(vec3(VERTEX.x, 0.0, VERTEX.z));
		vec3 hinge = vec3(VERTEX.x, HINGE, VERTEX.z) - outward * 0.012;
		vec3 arm = VERTEX - hinge;
		float angle = 0.0;
		vec3 spot = VERTEX;
		for (int i = 0; i < 12; i++) {
			angle += clamp(-gap(spot) / max(length(arm), 0.02), 0.0, 0.3);
			angle = min(angle, 1.5);
			spot = hinge + outward * (dot(arm, outward) * cos(angle) - arm.y * sin(angle)) + vec3(0.0, arm.y * cos(angle) + dot(arm, outward) * sin(angle), 0.0);
		}
		VERTEX = spot;
	}
}

void fragment() {
	ALBEDO = FRONT_FACING ? texture(picture, UV).rgb : lining;
	ROUGHNESS = 0.5;
}
