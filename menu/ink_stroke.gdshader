shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/travel/spirit_fire.gdshaderinc"

const float PAD = 32.0;

instance uniform vec2 box = vec2(320.0, 46.0);
instance uniform float fire : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * (box + PAD * 2.0) - PAD - box * 0.5;
	vec2 out_by = abs(p) - box * 0.5;
	float seed = box.x * 0.37;
	float pixel = fwidth(p.y);

	float small = clamp((box.y - 16.0) / 30.0, 0.15, 1.0);
	float side = p.y < 0.0 ? 3.0 : 47.0;
	float wave = 0.6 + (2.6 * noise(vec2(p.x * 0.05 + seed, side)) + 1.7 * noise(vec2(p.x * 0.27 + seed, side))) * small;
	float dry = p.x < 0.0 ? 0.5 : 1.0;
	float bristle = noise(vec2(seed + sign(p.x) * 9.0, p.y * 0.34)) * 0.65 + noise(vec2(seed - sign(p.x) * 5.0, p.y * 0.95)) * 0.35;
	float round_off = smoothstep(box.y * 0.5 + 2.0, box.y * 0.5 - 7.0, abs(p.y));
	float tail = 1.0 + round_off * (1.5 + 15.0 * dry * bristle * bristle) * mix(0.3, 1.0, small);
	float ink = clamp(0.5 - (out_by.y - wave) / pixel, 0.0, 1.0) * clamp(0.5 - (out_by.x - tail) / pixel, 0.0, 1.0);
	float bare = smoothstep(0.52, 0.72, noise(vec2(p.x * 0.12 + seed, p.y * 0.85)));
	ink *= 1.0 - bare * smoothstep(1.0, 7.0, out_by.x) * 0.85;

	float gather = smoothstep(0.4, 0.8, noise(vec2(p.x * 0.02 + seed - TIME * 0.1, TIME * 0.17)));
	float ends = smoothstep(40.0, 0.0, -out_by.x) * smoothstep(box.y * 0.5, -box.y * 0.5, p.y);
	float up = max(out_by.y - wave + 1.5, 0.0);
	float lean = p.x + (noise(vec2(p.x * 0.04, up * 0.12 - TIME * 1.2)) - 0.5) * up * 1.6;
	float tongue = noise(vec2(lean * 0.17, TIME * 1.3)) * 0.6 + noise(vec2(lean * 0.39 + 7.0, TIME * 2.3)) * 0.4;
	float tall = 11.0 * small * fire * (0.3 + 0.7 * max(gather, ends)) * smoothstep(0.2, 0.85, tongue);
	float heat = min((1.0 - up / max(tall, 0.001)) * 1.25, 0.95) * (1.0 - smoothstep(0.0, 4.0, out_by.x - 1.0)) * step(p.y, 0.0);
	float halo = pow(clamp(1.0 - length(max(out_by, 0.0)) / 22.0, 0.0, 1.0), 3.0) * 0.26 * fire * (0.35 + 0.65 * max(gather, ends));
	vec3 glow = spirit_fire(heat) + flame * halo;
	float cover = max(smoothstep(0.0, 0.7, heat) * 0.7, halo * 0.3);

	COLOR = vec4(mix(glow, vec3(1.0), ink), mix(cover, 1.0, ink)) * COLOR.a;
}
