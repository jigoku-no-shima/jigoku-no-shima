shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/travel/spirit_fire.gdshaderinc"

const float PAD = 32.0;

instance uniform vec2 box = vec2(320.0, 200.0);

float torn(float along, float away, float side) {
	float flake = noise(vec2(along * 0.04, away * 0.4 + side)) * 0.62 + noise(vec2(along * 0.15, away * 0.8 + side)) * 0.38;
	return 0.8 + flake * flake * 13.0;
}

void fragment() {
	vec2 p = UV * (box + PAD * 2.0) - PAD - box * 0.5;
	vec2 out_by = abs(p) - box * 0.5;
	float pixel = fwidth(p.y);
	float across = torn(p.x + box.x, out_by.y, sign(p.y) * 31.0);
	float down = torn(p.y + box.y, out_by.x, sign(p.x) * 57.0);
	float ink = clamp(0.5 - (out_by.y - across) / (pixel * 1.5), 0.0, 1.0) * clamp(0.5 - (out_by.x - down) / (pixel * 1.5), 0.0, 1.0);
	float inside = -max(out_by.x, out_by.y);
	ink *= mix(1.0, 0.4 * (1.0 - smoothstep(0.0, 26.0, inside)), smoothstep(0.0, 1.0, inside));
	COLOR = vec4(COLOR.rgb, 1.0) * COLOR.a * ink;
}
