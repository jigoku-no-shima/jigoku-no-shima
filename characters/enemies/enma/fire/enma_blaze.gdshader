shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float up = 1.0;
uniform float down = 0.0;

void block(int id, vec4 own, mat4 model, out vec3 origin, out float size, out float gone) {
	origin = model[3].xyz;
	size = length(model[1].xyz) * smoothstep(0.35 * own.w - 0.3, 0.35 * own.w + 0.65, up) * step(0.001, up);
	gone = smoothstep(0.35 * own.y, 0.65 + 0.35 * own.y, down);
}

#include "res://characters/enemies/enma/fire/enma_blaze.gdshaderinc"
