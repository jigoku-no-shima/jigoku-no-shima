shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.93, 0.76);
uniform float progress = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = progress * 0.9 + 0.2;
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float life = sin(clamp(progress, 0.0, 1.0) * PI);
	vec2 q = abs(p) / max(life, 0.01);
	float star = max(0.0, 1.0 - q.x) * max(0.0, 0.05 / (q.y + 0.03) - 0.09) + max(0.0, 1.0 - q.y) * max(0.0, 0.05 / (q.x + 0.03) - 0.09);
	float edge = 1.0 - smoothstep(0.6, 0.95, length(p));
	ALBEDO = color * star * edge * life;
	ALPHA = 1.0;
}
