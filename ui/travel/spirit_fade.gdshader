shader_type canvas_item;

#include "res://ui/travel/spirit_fire.gdshaderinc"

void fragment() {
	float wide = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = (UV - 0.5) * vec2(wide, 1.0);
	float away = length(p);
	float corner = length(vec2(wide, 1.0)) * 0.5;
	float hole = mix(corner + 0.3, -0.35, COLOR.a);
	float lick = noise(p * vec2(9.0, 5.0) + vec2(TIME * 0.6, TIME * 5.0)) * 0.55 + noise(p * vec2(20.0, 10.0) + vec2(0.0, TIME * 9.0)) * 0.3 + noise(p * vec2(42.0, 22.0) + vec2(0.0, TIME * 15.0)) * 0.15;
	float edge = away - hole + (lick - 0.5) * 0.34;
	float dark = smoothstep(0.0, 0.05, edge);
	float heat = smoothstep(-0.07, 0.0, edge) * (1.0 - smoothstep(0.0, 0.16, edge));
	vec3 color = fringe * heat + flame * heat * heat * 1.1 + core * pow(heat, 5.0) * 0.9;
	color *= smoothstep(1.0, 0.85, COLOR.a);
	COLOR = vec4(color, max(dark, smoothstep(0.0, 0.7, heat)));
}
