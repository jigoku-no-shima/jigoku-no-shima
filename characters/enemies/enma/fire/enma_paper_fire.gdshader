shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://characters/enemies/enma/enma_sheet_shape.gdshaderinc"

uniform int in_row = 5;
uniform float apart = 0.24;
uniform vec2 sizes = vec2(0.45, 0.9);
uniform bool only_hanging = false;

void block(int id, vec4 own, mat4 model, out vec3 at, out float size, out float gone) {
	vec2 sheet = vec2((float(id % in_row) + 0.15 + 0.7 * own.x) / float(in_row) * 2.0 - 1.0, (float(id / in_row) + own.z) * apart);
	float left = paper_left(sheet);
	size = mix(sizes.x, sizes.y, own.y) * smoothstep(-0.12, 0.1, -left) * step(sheet.y, shown) * step(0.001, burnt) * (only_hanging ? step(sheet.y, drop - 0.1) : 1.0);
	gone = smoothstep(0.12 + 0.25 * own.w, 0.45 + 0.3 * own.w, -left);
	at = size > 0.0 && gone < 1.0 ? sheet_point(sheet.y, sheet.x) - vec3(0.0, 0.05 * size, 0.0) : vec3(0.0);
}

#include "res://characters/enemies/enma/fire/enma_blaze.gdshaderinc"
