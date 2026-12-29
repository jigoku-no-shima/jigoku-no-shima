shader_type canvas_item;
render_mode blend_add;

#include "res://ui/travel/spirit_fire.gdshaderinc"

const int STEPS = 28;

uniform vec2 size = vec2(580.0, 410.0);
uniform vec2 from;
uniform vec2 to;
uniform float lift = 40.0;
uniform float reach : hint_range(0.0, 1.0) = 0.0;
uniform float flare : hint_range(0.0, 1.0) = 0.0;

vec2 on_path(float t) {
	vec2 top = (from + to) * 0.5 - vec2(0.0, lift * 2.0);
	return mix(mix(from, top, t), mix(top, to, t), t);
}

void fragment() {
	vec2 p = UV * size;
	float near = 1000.0;
	float round_near = 1000.0;
	float along = 0.0;
	vec2 last = from;
	for (int i = 1; i <= STEPS; i++) {
		float t = reach * float(i) / float(STEPS);
		vec2 next = on_path(t);
		vec2 way = next - last;
		float part = clamp(dot(p - last, way) / max(dot(way, way), 0.001), 0.0, 1.0);
		vec2 off = p - last - way * part;
		round_near = min(round_near, length(off));
		off.y *= off.y < 0.0 ? 0.42 : 1.5;
		float far = length(off);
		if (far < near) {
			near = far;
			along = reach * (float(i - 1) + part) / float(STEPS);
		}
		last = next;
	}
	float run = along * distance(from, to);
	float lick = noise(vec2(p.x * 0.13 - TIME * 0.5, p.y * 0.09 + TIME * 2.6)) * 0.65 + noise(vec2(p.x * 0.26, p.y * 0.2 + TIME * 4.2)) * 0.35;
	float pulse = pow(0.5 + 0.5 * sin(run * 0.13 - TIME * 5.0), 6.0);
	float head = exp(-pow((reach - along) * distance(from, to) / 9.0, 2.0)) * (1.0 - step(0.999, reach));
	float width = (3.4 + pulse * 2.8 + head * 5.0 + flare * 5.0) * smoothstep(-0.02, 0.06, along) * step(0.001, reach);
	float heat = 1.0 - near / max(width * (0.55 + lick * 1.25), 0.001);
	float halo = exp(-round_near / (4.0 + width)) * step(0.001, reach);
	vec3 color = spirit_fire(heat);
	color += flame * halo * (0.16 + 0.22 * pulse + 0.3 * head + 0.3 * flare);
	COLOR = vec4(color * COLOR.a, 1.0);
}
