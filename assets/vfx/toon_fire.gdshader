shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://assets/vfx/loose_flame.gdshaderinc"

void fragment() {
	vec4 fire = loose_flame(TIME);
	ALBEDO = fire.rgb;
	ALPHA = fire.a;
}
