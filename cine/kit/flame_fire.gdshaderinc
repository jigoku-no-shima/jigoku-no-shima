#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform vec3 turning_core : source_color;
uniform vec3 turning_flame : source_color;
uniform vec3 turning_fringe : source_color;
uniform vec3 red_core : source_color;
uniform vec3 red_flame : source_color;
uniform vec3 red_fringe : source_color;

vec3 mix_red(vec3 blue, vec3 turning, vec3 burnt, float red) {
	return red < 0.5 ? mix(blue, turning, red * 2.0) : mix(turning, burnt, red * 2.0 - 1.0);
}

vec3 turning_fire(float heat, float red) {
	return fire_ramp(heat, mix_red(core, turning_core, red_core, red), mix_red(flame, turning_flame, red_flame, red), mix_red(fringe, turning_fringe, red_fringe, red));
}
