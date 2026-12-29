shader_type canvas_item;
render_mode blend_add;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.3);

float rays(float angle, float turn) {
	float spokes = (angle / TAU + 0.5) * 14.0;
	float lane = floor(spokes);
	float across = fract(spokes) - 0.5;
	float strength = hash(ivec2(int(lane), 5)) * (0.7 + 0.3 * sin(TIME * 0.9 + lane * 2.3 + turn));
	return smoothstep(0.5, 0.0, abs(across)) * strength;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p);
	float fade = clamp(1.0 - away, 0.0, 1.0);
	float angle = atan(p.y, p.x);
	float beams = rays(mod(angle + TIME * 0.12 + PI, TAU) - PI, 0.0) * fade * fade * smoothstep(0.05, 0.4, away);
	float breath = 0.94 + 0.06 * sin(TIME * 1.8);
	float soft = fade * fade * (3.0 - 2.0 * fade) * 0.62 * breath;
	COLOR = vec4(gold * (soft + beams * 0.75) * COLOR.a, 1.0);
}
