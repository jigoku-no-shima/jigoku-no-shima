shader_type canvas_item;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform vec3 high : source_color = vec3(1.0);
uniform vec3 deep : source_color = vec3(0.86, 0.87, 0.9);
uniform float tall = 44.0;
instance uniform float burnt : hint_range(0.0, 1.0) = 0.0;
instance uniform float hot : hint_range(0.0, 1.0) = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float grain = noise(at * 0.16) * 0.6 + noise(at * 0.45) * 0.4;
	float left = grain - (burnt * 1.3 - 0.15);
	float edge = smoothstep(0.16, 0.0, left) * step(0.001, burnt);
	vec3 letter = mix(high, deep, smoothstep(0.3, 0.85, at.y / tall));
	letter += flame * hot * (0.25 + 0.55 * noise(vec2(at.x * 0.06, at.y * 0.07 + TIME * 1.6)));
	COLOR.rgb = COLOR.rgb * letter + spirit_fire(edge);
	COLOR.a *= smoothstep(-0.02, 0.02, left);
}
