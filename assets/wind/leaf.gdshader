shader_type spatial;
render_mode cull_disabled, shadows_disabled;

void vertex() {
	VERTEX.y += abs(VERTEX.x) * 0.5;
	VERTEX *= smoothstep(0.7, 1.6, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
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
