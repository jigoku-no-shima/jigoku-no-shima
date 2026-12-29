shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 dark : source_color = vec3(0.004, 0.003, 0.01);
uniform float spread = 0.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float away = length(at);
	vec2 way = at / max(away, 0.001);
	float ragged = layered_noise(way * 4.0 + spread * 2.0) - 0.5;
	float radius = spread * (0.9 + ragged * 0.35);
	float gone = 1.0 - smoothstep(0.45, 1.0, spread);
	float ring = smoothstep(radius - 0.32, radius, away) * (1.0 - smoothstep(radius, radius + 0.06, away));
	float inside = 1.0 - smoothstep(radius - 0.1, radius + 0.02, away);
	float push = ring * gone * smoothstep(0.0, 0.1, spread) * (1.0 - smoothstep(0.92, 1.0, away));
	vec2 bend = way * push * 0.05;
	vec3 seen = textureLod(screen, SCREEN_UV - bend, 0.0).rgb;
	float shade = clamp(push * (0.35 + ragged * 0.5) + inside * gone * 0.35 * (1.0 - spread), 0.0, 0.9);
	ALBEDO = mix(seen, dark, shade);
	ALPHA = smoothstep(0.0, 0.02, push + inside * gone * (1.0 - spread));
}
