shader_type spatial;
render_mode cull_disabled, shadows_disabled;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float leaf = 1.0 - abs(at.x) / max(0.62 * (1.0 - at.y * at.y) * (1.0 - 0.35 * at.y), 0.001);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (leaf < 0.16 || abs(at.x) < 0.05 ? 0.6 : 1.0);
	EMISSION = ALBEDO * 0.22;
	ROUGHNESS = 0.9;
	ALPHA = step(0.0, leaf) * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
