shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform vec3 dark : source_color = vec3(0.15, 0.21, 0.31);
uniform vec3 pale : source_color = vec3(0.33, 0.43, 0.57);
uniform float open = 0.0;
uniform float clock = 0.0;
uniform vec2 size = vec2(1800.0, 260.0);
instance uniform float seed = 0.0;

float billow(vec2 p) {
	return (noise(p) + noise(p * 2.1 + 9.0) * 0.5 + noise(p * 4.3 + 21.0) * 0.25) / 1.75;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y) * size;
	float way = clamp(p.x / 90.0, -1.0, 1.0);
	float gap = pow(open, 1.7) * size.x * 0.4;
	vec2 q = vec2(p.x - way * gap * 0.55 + clock * (3.0 + seed), p.y - open * 14.0);
	float cloud = billow(vec2(q.x * 0.0075, q.y * 0.032) + seed * 13.7);
	float fine = billow(vec2(q.x * 0.022, q.y * 0.075) + seed * 5.1 + 40.0);
	float roof = mix(70.0, 235.0, cloud * 0.75 + fine * 0.25);
	float cover = 1.0 - smoothstep(roof * 0.45, roof, p.y);
	float torn = (cloud - 0.5) * 330.0 + (fine - 0.5) * 120.0;
	cover *= smoothstep(0.0, 150.0, abs(p.x) - gap * 1.15 + torn * min(open * 5.0, 1.0) + 170.0 * (1.0 - min(open * 5.0, 1.0)));
	cover *= 1.0 - smoothstep(0.7, 1.0, open);
	float light = clamp(cloud * 0.7 + fine * 0.5 + p.y * 0.0012 - 0.1, 0.0, 0.99);
	float tone = mix(floor(light * 4.0) / 3.0, light, 0.55);
	ALBEDO = mix(dark, pale, tone);
	ALPHA = cover * 0.94;
}
