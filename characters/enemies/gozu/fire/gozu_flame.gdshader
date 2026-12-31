shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://assets/vfx/flame.gdshaderinc"

uniform vec3 smoulder : source_color = vec3(0.45, 0.05, 0.015);
uniform vec3 body : source_color = vec3(0.95, 0.3, 0.045);
uniform vec3 heart : source_color = vec3(1.0, 0.76, 0.34);
uniform float thick = 0.2;
uniform float seed = 0.0;
uniform float strength = 1.0;

void fragment() {
	float t = TIME * 1.7;
	vec2 at = vec2(UV.x, UV.y - UV.x * UV.x / thick * 0.8);
	vec4 fire = paint_tongue(at, 1.0, thick, seed, seed, t, 0.0, smoulder, body, heart);
	for (int i = 0; i < 2; i++) {
		float side = i == 0 ? 1.0 : -1.0;
		vec4 behind = paint_tongue(at + vec2(thick * 0.6 * side, -0.03), 0.8, thick * 0.75, seed + 11.0 + side * 7.0, seed, t, 0.5, smoulder, body, heart);
		fire += behind * (1.0 - fire.a);
	}
	ALBEDO = fire.rgb * strength;
	ALPHA = fire.a * strength;
}
