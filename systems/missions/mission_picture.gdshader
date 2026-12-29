shader_type canvas_item;

#include "res://ui/hud/ink.gdshaderinc"

uniform sampler2D painted : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 size = vec2(500.0, 120.0);
uniform float ragged = 1.0;

void fragment() {
	vec2 p = UV * size;
	vec2 at = abs(p - size * 0.5) - size * 0.5;
	float rough = noise(vec2(p.x * 0.03, sign(p.y - size.y * 0.5) * 9.0 + 20.0)) * 9.0 + noise(vec2(p.x * 0.17, sign(p.y - size.y * 0.5) * 5.0 + 50.0)) * 4.0;
	rough *= ragged;
	float bristle = noise(vec2(sign(p.x - size.x * 0.5) * 7.0 + 20.0, p.y * 0.12)) * 0.6 + noise(vec2(sign(p.x - size.x * 0.5) * 3.0 + 40.0, p.y * 0.5)) * 0.4;
	float seen = smoothstep(0.0, 3.0, -at.y - rough) * smoothstep(0.0, 5.0, -at.x - bristle * bristle * 60.0 * ragged);
	float bare = smoothstep(0.55, 0.75, noise(vec2(p.x * 0.04, p.y * 0.55))) * smoothstep(-90.0 * ragged, -10.0 * ragged, at.x);
	COLOR = vec4(textureLod(painted, SCREEN_UV, 0.0).rgb, seen * (1.0 - bare * 0.85) * COLOR.a);
}
