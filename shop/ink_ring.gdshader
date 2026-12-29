shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/hud/ink.gdshaderinc"

uniform vec2 size = vec2(230.0, 160.0);
uniform vec3 paint : source_color = vec3(0.52, 0.6, 0.66);
uniform float strength : hint_range(0.0, 1.0) = 0.34;
uniform float reach = 62.0;
uniform float begin = 2.1;

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float pixel = fwidth(p.y);
	float turn = mod(atan(p.y, p.x) - begin + TAU * 2.0, TAU) / TAU;
	float loop_x = turn * 26.0;
	float away = length(p * vec2(1.0, 1.04)) - reach + 5.0 * turn + (noise(vec2(loop_x * 0.35, 3.0)) - 0.5) * 5.0;
	float wide = mix(9.0, 3.0, smoothstep(0.1, 0.95, turn)) * smoothstep(0.0, 0.035, turn) * smoothstep(1.0, 0.93, turn);
	float edge = abs(away) - wide + (noise(vec2(loop_x * 1.6, away * 0.5 + 20.0)) - 0.5) * 2.4;
	float hairs = noise(vec2(loop_x * 0.8, away * 1.15 + 50.0));
	float dry = mix(1.0, smoothstep(0.3, 0.62, hairs), smoothstep(0.25, 0.85, turn));
	float ink = clamp(0.5 - edge / (pixel * 1.5), 0.0, 1.0) * dry * step(0.01, wide);
	float wash = smoothstep(reach + 6.0, 0.0, length(p)) * 0.1;
	float amount = max(ink * strength * mix(1.0, 0.7, turn), wash);
	COLOR = vec4(paint * amount, amount) * COLOR.a;
}
