shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform vec2 size = vec2(320.0, 80.0);
uniform float line = 52.0;
uniform float clock = -1.0;

void fragment() {
	float now = clock < 0.0 ? TIME : clock;
	vec2 p = UV * size - vec2(size.x * 0.5, line);
	float pixel = fwidth(p.y);

	float along = abs(p.x) / 116.0;
	float bend = (noise(vec2(p.x * 0.03, 4.0)) - 0.5) * 2.4;
	float thick = 1.9 * sqrt(max(1.0 - along * along, 0.0)) * (0.55 + 0.7 * noise(vec2(p.x * 0.09, 8.0)));
	float ink = clamp((thick - abs(p.y - bend)) / pixel + 0.5, 0.0, 1.0) * step(along, 1.0);
	float dry = smoothstep(0.25, 1.0, along + (p.x > 0.0 ? 0.12 : 0.0));
	ink *= 1.0 - dry * smoothstep(0.35, 0.6, noise(vec2(p.x * 0.16, p.y * 1.3 + 2.0)));
	ink *= 0.8;

	float tall = 21.0 + 5.0 * noise(vec2(now * 1.4, 1.0));
	float rise = (3.0 - p.y) / tall;
	float up = clamp(rise, 0.0, 1.0);
	float sway = (noise(vec2(up * 1.5 - now * 1.3, 3.0)) - 0.5) * 9.0 * up;
	float flicker = noise(vec2(p.x * 0.25, p.y * 0.14 + now * 2.6)) * 0.5 + 0.75;
	float width = 11.0 * smoothstep(-0.1, 0.24, rise) * pow(1.0 - up, 0.72) * flicker;
	float heat = min((1.0 - abs(p.x - sway) / max(width, 0.001)) * 1.45, 1.05 - up * 0.45) * clamp(width / pixel, 0.0, 1.0);
	float halo = pow(clamp(1.0 - length((p - vec2(0.0, -6.0)) * vec2(0.55, 1.0)) / 24.0, 0.0, 1.0), 2.0) * 0.34;
	vec3 glow = spirit_fire(heat) + flame * halo;
	float cover = max(smoothstep(0.0, 0.7, heat) * 0.8, halo * 0.3);

	for (int i = 0; i < 3; i++) {
		float life = fract(now * 0.22 + float(i) * 0.37);
		vec2 at = vec2(sin(now * 0.9 + float(i) * 2.6) * (3.0 + life * 9.0), -8.0 - life * 34.0);
		float spark = clamp((1.5 * (1.0 - life) - length(p - at)) / 1.2 + 0.5, 0.0, 1.0) * smoothstep(0.0, 0.2, life) * (1.0 - life);
		glow += mix(flame, core, 0.5) * spark;
	}

	vec3 stroke = mix(vec3(1.0), mix(flame, core, 0.6), clamp(1.3 - abs(p.x) / 34.0, 0.0, 1.0)) * ink;
	float over = 1.0 - smoothstep(0.1, 0.5, heat);
	COLOR = vec4(glow + stroke * over, max(cover, ink * over)) * COLOR.a;
}
