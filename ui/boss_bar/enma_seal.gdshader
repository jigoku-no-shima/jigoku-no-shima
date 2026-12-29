shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/hud/ink.gdshaderinc"

uniform vec2 size = vec2(50.0);
uniform vec3 stain : source_color = vec3(0.66, 0.05, 0.04);
uniform vec3 cut : source_color = vec3(0.98, 0.86, 0.6);
instance uniform float burnt : hint_range(0.0, 1.0) = 0.0;
instance uniform float hot : hint_range(0.0, 1.0) = 0.0;

float stroke(vec2 p, vec2 from, vec2 to, float thick) {
	vec2 way = to - from;
	float part = clamp(dot(p - from, way) / dot(way, way), 0.0, 1.0);
	return length(p - from - way * part) - thick * (0.8 + 0.35 * part);
}

void fragment() {
	vec2 p = UV * (size + PAD * 2.0) - PAD - size * 0.5;
	float pixel = fwidth(UV.y) * (size.y + PAD * 2.0);
	vec2 worn = vec2(noise(vec2(p.y * 0.2, 3.0)), noise(vec2(p.x * 0.2, 7.0))) * 2.4;
	vec2 past = abs(p) - size * 0.5 + 6.0 + worn;
	float away = length(max(past, 0.0)) + min(max(past.x, past.y), 0.0) - 6.0;
	float sign_shape = min(min(stroke(p, vec2(-11.0, -11.5), vec2(11.0, -12.5), 2.3), stroke(p, vec2(-9.0, 0.5), vec2(9.0, -0.5), 2.1)), min(stroke(p, vec2(-13.5, 12.5), vec2(13.5, 11.5), 2.6), stroke(p, vec2(0.0, -12.0), vec2(0.0, 12.0), 2.3)));
	float frame = abs(away + 4.0) - 0.8;
	float grain = noise(p * 0.16 + 3.0) * 0.6 + noise(p * 0.45) * 0.4;
	float left = grain - (burnt * 1.3 - 0.15);
	float blot = smoothstep(0.18, 0.3, noise(p * 0.5 + 9.0));
	vec3 red = stain * (0.8 + 0.4 * grain) + flame * hot * (0.25 + 0.3 * sin(TIME * 4.0));
	vec4 color = vec4(0.0, 0.0, 0.0, 1.0) * smoothstep(4.0, 0.0, away) * 0.5;
	color = over(color, red, cover_of(away, pixel) * mix(0.82, 1.0, blot));
	color = over(color, cut, cover_of(min(sign_shape, frame), pixel) * mix(0.75, 1.0, blot));
	float glow = smoothstep(0.16, 0.0, left) * step(0.001, burnt) * cover_of(away, pixel);
	color = vec4(color.rgb + spirit_fire(glow), color.a) * smoothstep(-0.02, 0.02, left);
	color.rgb += flame * hot * pow(clamp(1.0 - max(away, 0.0) / 20.0, 0.0, 1.0), 3.0) * step(0.0, away) * 0.45 * (1.0 - burnt);
	COLOR = color * COLOR.a;
}
