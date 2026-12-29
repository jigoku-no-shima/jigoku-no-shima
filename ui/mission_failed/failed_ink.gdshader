shader_type canvas_item;

#include "res://ui/hud/ink.gdshaderinc"

uniform sampler2D world : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 size = vec2(1152.0, 648.0);
uniform float drain : hint_range(0.0, 1.0) = 1.0;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;
uniform float part : hint_range(0.0, 1.0) = 1.0;
uniform float half_height = 205.0;
uniform vec3 ink_color : source_color = vec3(0.035, 0.036, 0.046);
uniform vec3 cold : source_color = vec3(0.72, 0.79, 0.86);

void fragment() {
	vec2 p = (UV - 0.5) * size;
	p.y += p.x * 0.035;
	float pixel = fwidth(p.y);

	vec3 seen = textureLod(world, SCREEN_UV, 1.5 * drain * part).rgb;
	float grey = dot(seen, vec3(0.3, 0.59, 0.11));
	vec3 pale = mix(vec3(grey), grey * cold, 0.8) * mix(0.75, 0.34, part);
	vec3 color = mix(seen, pale, drain);

	float side = p.y < 0.0 ? 3.0 : 47.0;
	float half_now = mix(size.y * 0.72, half_height, part);
	float wave = 26.0 * (noise(vec2(p.x * 0.004, side)) - 0.5) + 15.0 * (noise(vec2(p.x * 0.021, side + 9.0)) - 0.5) + 6.0 * (noise(vec2(p.x * 0.12, side)) - 0.5);
	float away = abs(p.y) - half_now + wave;
	float hair = noise(vec2(p.x * 0.006 + 3.0, p.y * 0.16)) * 0.55 + noise(vec2(p.x * 0.011 + 30.0, p.y * 0.6)) * 0.45;
	float ink = cover_of(away, pixel * 1.5);
	float rim = smoothstep(-75.0, -4.0, away);
	float dry = smoothstep(0.1, 0.5, p.x / size.x) * 0.6 + rim * 0.55;
	ink *= 1.0 - smoothstep(0.6, 0.78, hair) * clamp(dry, 0.0, 0.85) * part;

	float front = mix(-size.x * 0.5 - 160.0, size.x * 0.5 + 240.0, sweep) - hair * 200.0;
	ink *= clamp((front - p.x) / 6.0, 0.0, 1.0);

	float strands = smoothstep(0.35, 0.8, noise(vec2(p.x * 0.004 + 60.0, p.y * 0.09)));
	color = mix(color, ink_color * (0.8 + 0.9 * strands * (0.4 + rim)), ink * 0.985);

	float ash_at = noise(vec2(p.x * 0.11, p.y * 0.11 + TIME * 1.1)) * noise(vec2(p.x * 0.05 + TIME * 0.35, p.y * 0.05 + 70.0));
	color += cold * smoothstep(0.62, 0.7, ash_at) * 0.22 * part * (1.0 - ink);
	COLOR = vec4(color, 1.0);
}
