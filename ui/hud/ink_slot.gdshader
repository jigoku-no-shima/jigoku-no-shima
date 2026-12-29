shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/hud/ink.gdshaderinc"

instance uniform vec2 box = vec2(52.0, 52.0);
instance uniform vec4 wash : source_color = vec4(0.047, 0.047, 0.059, 0.6);
instance uniform float line : hint_range(0.0, 1.0) = 0.3;
instance uniform float fire : hint_range(0.0, 2.0) = 0.0;
instance uniform float seed = 0.0;

void fragment() {
	float chosen = min(fire, 1.0);
	vec2 p = UV * (box + PAD * 2.0) - PAD - box * 0.5;
	float pixel = fwidth(p.y);
	vec2 rough = vec2(noise(vec2(p.y * 0.1 + seed, sign(p.x) * 11.0 + 20.0)), noise(vec2(p.x * 0.1 + seed, sign(p.y) * 17.0 + 60.0)));
	vec2 fine = vec2(noise(vec2(p.y * 0.42 + seed, 5.0)), noise(vec2(p.x * 0.42 + seed, 9.0)));
	vec2 past = abs(p) - box * 0.5 + 5.0 - (rough * 3.2 + fine * 0.8 - 2.0);
	float away = length(max(past, 0.0)) + min(max(past.x, past.y), 0.0) - 5.0;

	float pool = smoothstep(-11.0, 0.0, away);
	vec4 color = vec4(0.0, 0.0, 0.0, 1.0) * smoothstep(4.0, 0.0, away) * 0.22;
	color = over(color, wash.rgb, cover_of(away, pixel) * mix(wash.a, 1.0, pool * 0.45));

	float thick = (0.35 + 1.25 * noise(p * 0.055 + seed)) * (1.0 + 0.7 * chosen);
	float dry = smoothstep(0.2, 0.62, noise(p * 0.3 + seed + 40.0));
	float stroke = abs(away + 1.4) - thick;
	color = over(color, vec3(1.0), cover_of(stroke, pixel) * mix(line * mix(0.35, 1.0, dry), 1.0, chosen));

	if (fire > 0.0) {
		float top = -p.y - box.y * 0.5;
		float within = smoothstep(4.0, -5.0, abs(p.x) - box.x * 0.5);
		float up = max(top + 1.5, 0.0) + max(away, 0.0) * smoothstep(1.5, -1.5, top);
		float covers = max(cover_of(stroke + pixel, pixel), smoothstep(-1.4, -0.5, away));
		float heat = tongues(p.x + seed * 40.0, up, 16.0 * fire) * within * smoothstep(-9.0, -1.0, top) * smoothstep(-4.0, -0.5, away) * covers;
		float halo = pow(clamp(1.0 - max(away, 0.0) / 18.0, 0.0, 1.0), 3.0) * 0.42 * fire * step(0.0, away) + 0.2 * chosen * smoothstep(-14.0, 0.0, away) * step(away, 0.0);
		color = vec4(color.rgb + spirit_fire(heat) + flame * halo, max(color.a, smoothstep(0.0, 0.7, heat) * 0.7));
	}
	COLOR = color * COLOR.a;
}
