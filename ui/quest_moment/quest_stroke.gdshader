shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/travel/spirit_fire.gdshaderinc"

const float PAD = 64.0;

uniform vec2 box = vec2(560.0, 72.0);
uniform vec3 ink_color : source_color = vec3(0.047, 0.047, 0.059);
uniform float sweep : hint_range(0.0, 1.0) = 1.0;
uniform float fire : hint_range(0.0, 1.0) = 0.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * (box + PAD * 2.0) - PAD - box * 0.5;
	float size = box.y / 72.0;
	float seed = box.x * 0.37;
	float bend = sin(p.x / box.x * 3.4 + 0.5) * 3.0 * size;
	float y = p.y + bend;
	vec2 out_by = vec2(abs(p.x), abs(y)) - box * 0.5;
	float pixel = fwidth(p.y);

	float side = y < 0.0 ? 3.0 : 47.0;
	float wave = (4.5 * noise(vec2(p.x * 0.018 + seed, side)) + 2.4 * noise(vec2(p.x * 0.11 + seed, side)) - 3.0) * size;
	float bristle = noise(vec2(seed + sign(p.x) * 9.0, y * 0.22 / size)) * 0.6 + noise(vec2(seed - sign(p.x) * 5.0, y * 0.8 / size)) * 0.4;
	float dry = p.x < 0.0 ? 14.0 : 46.0;
	float tail = (bristle * bristle * dry - 4.0) * size;
	float ink = clamp(0.5 - (out_by.y - wave) / pixel, 0.0, 1.0) * clamp(0.5 - (out_by.x - tail) / pixel, 0.0, 1.0);
	float bare = smoothstep(0.55, 0.75, noise(vec2(p.x * 0.035 + seed, y * 0.7 / size)));
	ink *= 1.0 - bare * smoothstep(-box.x * 0.16, 20.0, p.x < 0.0 ? out_by.x - 40.0 : out_by.x) * 0.9;

	float front = mix(-box.x * 0.5 - 40.0, box.x * 0.5 + 100.0, sweep) - (1.0 - bristle) * 46.0 * size;
	float drawn = clamp((front - p.x) / 5.0, 0.0, 1.0);
	float wet = drawn * smoothstep(70.0 * size, 0.0, front - p.x) * (1.0 - smoothstep(0.92, 1.0, sweep));
	ink *= drawn;

	float grain = noise(p * 0.028 + seed) * 0.62 + noise(p * 0.1) * 0.38;
	float left = clamp((grain - 0.5) * 1.7 + 0.5, 0.02, 1.0) - burn * 1.05;
	float alive = burn > 0.0 ? smoothstep(0.0, 0.015, left) : 1.0;
	float ember = burn > 0.0 ? ink * alive * smoothstep(0.09, 0.0, left) : 0.0;
	ink *= alive;

	float gather = smoothstep(0.35, 0.8, noise(vec2(p.x * 0.013 + seed - TIME * 0.12, TIME * 0.2)));
	float ends = smoothstep(90.0, 0.0, -out_by.x);
	float up = max(out_by.y - wave + 2.0, 0.0);
	float lean = p.x + (noise(vec2(p.x * 0.03, up * 0.07 - TIME * 1.3)) - 0.5) * up * 1.4;
	float tongue = noise(vec2(lean * 0.085, TIME * 1.4)) * 0.6 + noise(vec2(lean * 0.2 + 7.0, TIME * 2.5)) * 0.4;
	float tall = 40.0 * size * fire * (0.35 + 0.65 * max(gather, ends)) * smoothstep(0.2, 0.85, tongue);
	float heat = min((1.0 - up / max(tall, 0.001)) * 1.25, 0.95) * (1.0 - smoothstep(-6.0, 4.0, out_by.x)) * step(y, 0.0) * drawn * (1.0 - burn);
	heat = max(heat, 0.0) * (1.0 - ink);
	heat = max(heat, max(wet * ink * 0.75, ember));
	float halo = pow(clamp(1.0 - length(max(out_by, 0.0)) / 46.0, 0.0, 1.0), 3.0) * 0.3 * fire * drawn * (1.0 - burn) * (1.0 - ink);

	vec3 glow = spirit_fire(heat) + flame * halo;
	float cover = max(smoothstep(0.0, 0.7, heat) * 0.75, halo * 0.4);
	COLOR = vec4(ink_color * ink * 0.95 + glow, max(cover, ink * 0.95)) * COLOR.a;
}
