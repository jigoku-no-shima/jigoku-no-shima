shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.6, 0.25);
uniform float strength = 0.5;
instance uniform float night : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float near = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = color * strength * (0.25 + 0.75 * night) * near * near * smoothstep(0.5, 1.8, -VERTEX.z);
}
