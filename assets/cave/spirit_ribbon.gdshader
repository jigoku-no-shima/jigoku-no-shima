shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.15, 0.45, 1.0);
uniform vec3 hot : source_color = vec3(0.7, 0.9, 1.0);

void fragment() {
	float old = 1.0 - COLOR.a;
	float side = abs(UV.y * 2.0 - 1.0);
	float n = layered_noise(vec2(UV.x * 2.6 + TIME * 1.5, UV.y * 2.2 - TIME * 2.4));
	float f = 1.0 - side + (n - 0.5) * mix(1.1, 2.0, old) - old * old * 1.1;
	f -= smoothstep(0.75, 1.0, side) * 2.0;
	float outer = smoothstep(0.08, 0.14, f);
	float mid = smoothstep(0.5, 0.56, f);
	float core = smoothstep(0.88, 0.94, f);
	vec3 col = mix(color * 0.75, mix(color, hot, 0.5) * 1.2, mid);
	col = mix(col, hot * 1.35, core);
	ALBEDO = col * outer * (0.45 + 0.35 * mid + 0.2 * core) * (1.0 - smoothstep(0.8, 1.0, old));
}
