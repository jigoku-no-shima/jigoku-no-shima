shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/hud/ink.gdshaderinc"

const vec3 INK = vec3(0.035, 0.035, 0.045);
const vec3 PALE = vec3(0.95, 0.87, 0.68);

instance uniform vec2 box = vec2(220.0, 16.0);
instance uniform vec3 paint : source_color = vec3(0.78, 0.05, 0.11);
instance uniform float drawn : hint_range(0.0, 1.0) = 1.0;
instance uniform float fire : hint_range(0.0, 1.0) = 0.0;
instance uniform float low : hint_range(0.0, 1.0) = 0.0;
instance uniform float iron : hint_range(0.0, 1.0) = 0.0;

float tip_at(float part, float rag) {
	float at = part * box.x;
	return at + rag * min(at / 12.0, 1.0) * smoothstep(0.0, 8.0, box.x - at);
}

void fragment() {
	float hurt = COLOR.b;
	vec2 p = UV * (box + PAD * 2.0) - PAD;
	float pixel = fwidth(p.y);
	float big = clamp(box.y / 16.0, 0.35, 1.3);
	float seed = box.y * 3.7;
	float middle = p.y - box.y * 0.5;
	float side = middle < 0.0 ? 3.0 : 47.0;
	float wave = (noise(vec2(p.x * 0.05 + seed, side)) * 2.6 + noise(vec2(p.x * 0.24 + seed, side)) * 1.6 - 1.4) * big;
	float bristle = noise(vec2(seed, p.y * 0.42 / big)) * 0.6 + noise(vec2(seed + 9.0, p.y * 1.1 / big)) * 0.4;
	float round_off = smoothstep(box.y * 0.5 + 2.0, box.y * 0.1, abs(middle));
	float off = abs(middle) - box.y * 0.5;
	float reach = box.x * drawn;
	float left = -p.x - 1.0 - 6.0 * bristle * round_off * big;
	float right = p.x - reach - 1.0 - 20.0 * bristle * bristle * round_off * big;
	float outside = max(off - wave, max(left, right));
	float bare = smoothstep(0.5, 0.75, noise(vec2(p.x * 0.12 + seed, p.y * 0.8 / big))) * smoothstep(0.0, 6.0, p.x - reach);

	vec4 color = vec4(vec3(0.9), 1.0) * smoothstep(2.4, 0.4, outside) * 0.3 * (1.0 - bare);
	color = over(color, INK, cover_of(outside, pixel) * 0.86 * (1.0 - bare * 0.8));

	float rag = (noise(vec2(p.y * 0.55 / big + seed, 2.0)) - 0.5) * 11.0 * big;
	float inner = max(max(off + 2.4 * big - wave * 0.5, -p.x - 2.0 * bristle), p.x - reach);
	float tip = tip_at(COLOR.r, rag);
	float lag = tip_at(max(COLOR.g, COLOR.r), rag);
	color = over(color, PALE, cover_of(max(inner, p.x - lag), pixel) * step(0.001, COLOR.g) * 0.9);

	float pulse = low * (0.5 + 0.5 * sin(TIME * 3.4));
	float streak = noise(vec2(p.x * 0.03 + seed, p.y * 0.75 / big));
	vec3 wet = paint * (0.8 + 0.55 * streak + 0.45 * smoothstep(7.0 * big, 0.0, tip - p.x) + 0.25 * smoothstep(0.0, -box.y * 0.4, middle));
	wet = mix(wet, paint * 1.75 + 0.05, pulse * 0.75);
	wet = mix(wet, vec3(1.0, 0.88, 0.82), hurt * 0.55);
	color = over(color, wet, cover_of(max(inner, p.x - tip), pixel) * step(0.001, COLOR.r));
	color.rgb += paint * pow(clamp(1.0 - max(outside, 0.0) / 18.0, 0.0, 1.0), 2.0) * (pulse * 0.55 + hurt * 0.4) * (1.0 - color.a);

	if (hurt > 0.0) {
		float gone = 1.0 - hurt * hurt;
		for (int i = 0; i < 8; i++) {
			float turn = (hash(ivec2(i, 11)) - 0.5) * 2.6 + (i % 2 == 0 ? -1.4 : 1.4);
			vec2 way = vec2(cos(turn), sin(turn)) * (7.0 + 17.0 * hash(ivec2(i, 23))) * gone * min(big, 1.0);
			float drop = (1.1 + 2.2 * hash(ivec2(i, 37))) * big * smoothstep(0.0, 0.35, hurt);
			color = over(color, paint * 1.15, cover_of(length(p - vec2(tip, box.y * 0.5) - way) - drop, pixel) * step(0.01, hurt));
		}
	}

	if (fire > 0.0) {
		float within = smoothstep(-8.0, 6.0, p.x) * smoothstep(8.0, -4.0, p.x - max(tip, 8.0));
		float heat = tongues(p.x, max(-p.y + 2.5, 0.0), 17.0 * min(big, 1.0) * fire) * within * step(p.y, 2.5);
		float halo = pow(clamp(1.0 - max(outside, 0.0) / 20.0, 0.0, 1.0), 3.0) * 0.3 * fire * within * mix(0.2, 1.0, step(0.0, outside));
		color = vec4(color.rgb + spirit_fire(heat) + flame * halo, max(color.a, smoothstep(0.0, 0.7, heat) * 0.7));
	}
	color = strapped(color, p, box, iron, pixel);
	COLOR = color * COLOR.a;
}
