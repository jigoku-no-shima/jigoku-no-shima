shader_type canvas_item;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform vec2 middle = vec2(0.5);
uniform float open = 0.0;
uniform float dark = 0.0;

void fragment() {
	vec2 wide = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float away = length((SCREEN_UV - middle) * wide);
	float reach = open * open * 2.6 + 0.0001;
	float part = away / reach;
	float shut = (1.0 - exp(-part * part * 5.0)) * (1.0 - smoothstep(0.6, 1.0, open));
	COLOR = vec4(0.0, 0.0, 0.0, max(shut, dark));
}
