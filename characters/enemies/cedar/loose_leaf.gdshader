shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float flat_at = 1.5708;

void vertex() {
	float turn = INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * TAU;
	float rest = floor((turn - flat_at) / PI + 0.5) * PI + flat_at;
	turn = mix(turn, rest, smoothstep(0.0, 1.0, INSTANCE_CUSTOM.x));
	mat3 tip = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(turn), sin(turn)), vec3(0.0, -sin(turn), cos(turn)));
	VERTEX = tip * VERTEX;
	VERTEX *= smoothstep(0.7, 1.6, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float wide = 0.62 * (1.0 - at.y * at.y) * (1.0 - 0.35 * at.y);
	if (abs(at.x) > wide) {
		discard;
	}
	ALBEDO = COLOR.rgb * (abs(at.x) < 0.07 ? 0.72 : (at.x < 0.0 ? 1.0 : 0.88));
	ROUGHNESS = 0.95;
}
