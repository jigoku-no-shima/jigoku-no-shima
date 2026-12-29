shader_type canvas_item;

#include "res://ui/hud/ink.gdshaderinc"

uniform vec2 size = vec2(1152.0, 648.0);
uniform float cover : hint_range(0.0, 1.0) = 1.0;
uniform float ring : hint_range(0.0, 1.0) = 1.0;
uniform vec3 deep : source_color = vec3(0.022, 0.018, 0.024);
uniform vec3 smoke : source_color = vec3(0.1, 0.055, 0.06);
uniform vec3 blood : source_color = vec3(0.42, 0.02, 0.03);

float cloud(vec2 p) {
	float sum = 0.0;
	float share = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += share * noise(p);
		p = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 2.03 + 17.0;
		share *= 0.5;
	}
	return sum / 0.9375;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float pixel = fwidth(p.y);
	float drift = TIME * 0.05;
	float wisp = cloud(p * vec2(0.0045, 0.008) + vec2(drift, 20.0 - drift * 0.6));
	vec3 color = mix(deep, smoke, smoothstep(0.42, 0.85, wisp));

	float radius = 282.0;
	float away = length(p * vec2(0.94, 1.0)) - radius;
	float turn = fract(atan(p.y, p.x) / TAU + 0.62);
	float body = mix(30.0, 9.0, smoothstep(0.0, 0.95, turn));
	float hair = noise(vec2((away + 200.0) * 0.55, turn * 5.0)) * 0.6 + noise(vec2((away + 200.0) * 0.2, turn * 9.0 + 30.0)) * 0.4;
	float rough = (noise(vec2(turn * 70.0, 4.0)) - 0.5) * 7.0;
	float stroke = cover_of(abs(away + rough) - body, pixel * 2.0);
	float dry = smoothstep(0.25, 1.0, turn);
	stroke *= 1.0 - smoothstep(0.62 - dry * 0.36, 0.72 - dry * 0.3, hair) * (0.35 + 0.65 * dry);
	stroke *= smoothstep(0.0, 0.012, ring * 0.93 - turn + (hair - 0.5) * 0.05);
	stroke *= smoothstep(0.0, 0.006, turn - 0.004 - hair * hair * 0.05);
	color = mix(color, blood * (0.55 + 0.7 * hair), stroke * 0.85);
	color += blood * 0.35 * exp(-pow(away / 90.0, 2.0)) * ring;
	color *= 1.0 - 0.6 * smoothstep(0.55, 1.15, length(UV - 0.5) * 1.5);

	float edge = 1.0 - max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0;
	float drips = noise(vec2(p.x * 0.012, 3.0)) * 0.3 + noise(vec2(p.x * 0.05, 8.0)) * 0.12;
	float bleed = cover * 1.9 - (edge * 0.75 + cloud(p * 0.011) * 0.5 + (UV.y - 0.5) * 0.35 - drips * (1.0 - UV.y) + 0.22);
	float ink = cover >= 1.0 ? 1.0 : smoothstep(0.0, 0.05, bleed) * step(0.001, cover);
	COLOR = vec4(mix(vec3(0.004), color, cover >= 1.0 ? 1.0 : smoothstep(0.05, 0.3, bleed)), ink);
}
