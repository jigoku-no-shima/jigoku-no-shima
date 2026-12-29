shader_type canvas_item;

#include "res://ui/travel/spirit_fire.gdshaderinc"
#include "res://ui/travel/burn_open.gdshaderinc"

uniform vec2 size = vec2(580.0, 410.0);
uniform vec2 here;
uniform vec2 goal;
uniform float goal_light : hint_range(0.0, 1.0) = 0.0;
uniform vec4 clouds[5];
uniform float burns[5];
uniform int cloud_count = 0;
uniform float dim = 0.76;
uniform vec3 spirit : source_color = vec3(0.41, 0.82, 0.92);
uniform vec3 cloud_color : source_color = vec3(0.2, 0.235, 0.275);
uniform vec3 cloud_light : source_color = vec3(0.49, 0.55, 0.6);

float wisps(vec2 p, float drift) {
	vec2 at = p * vec2(0.016, 0.036) + vec2(drift, 20.0);
	float sum = 0.0;
	float share = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += share * noise(at);
		at = vec2(at.x * 0.8 - at.y * 0.6, at.x * 0.6 + at.y * 0.8) * 2.03 + vec2(drift * 0.6 + 20.0, 9.0);
		share *= 0.5;
	}
	return sum / 0.9375;
}

float hidden(vec2 p, out float heat) {
	float seen = 1.0;
	heat = 0.0;
	for (int i = 0; i < cloud_count; i++) {
		float far = length((p - clouds[i].xy) / clouds[i].zw);
		float cloud = smoothstep(0.0, 0.75, 1.0 - far);
		if (burns[i] > 0.0 && cloud > 0.0) {
			float burnt = burns[i] * 1.2 - far * 0.7 - wisps(p * vec2(2.6, 1.4), 0.0) * 0.45;
			heat = max(heat, smoothstep(0.02, 0.4, cloud) * (1.0 - smoothstep(0.0, 0.09, abs(burnt))));
			cloud *= 1.0 - smoothstep(-0.04, 0.02, burnt);
		}
		seen *= 1.0 - cloud;
	}
	return 1.0 - seen;
}

float glow(vec2 p, vec2 at, float radius) {
	float near = clamp(1.0 - distance(p, at) / radius, 0.0, 1.0);
	return near * near * (3.0 - 2.0 * near);
}

void fragment() {
	vec2 p = UV * size;
	vec4 paint = texture(TEXTURE, UV);
	float breath = 0.92 + 0.08 * sin(TIME * 2.1);
	float light = max(glow(p, here, 90.0) * 0.6, glow(p, goal, 120.0) * goal_light * breath);
	vec3 color = paint.rgb * (dim + light * 0.5);
	color += paint.rgb * spirit * light * 0.55;
	float heat;
	float cover = hidden(p, heat);
	if (cover > 0.0) {
		float wisp = wisps(p, TIME * 0.05);
		float lit = smoothstep(0.32, 0.72, wisp) * 0.75 + (wisp - wisps(p - vec2(3.0, 7.0), TIME * 0.05)) * 1.6;
		float thick = smoothstep(0.18, 0.62, cover * 1.15 + (wisp - 0.5) * 1.5 * min(cover * 3.0, 1.0));
		color = mix(color, mix(cloud_color, cloud_light, clamp(lit, 0.0, 1.0)), thick * 0.97);
	}
	if (heat > 0.0) {
		color += spirit_fire(heat * (0.55 + 0.45 * wisps(p * 3.0 + vec2(0.0, TIME * 22.0), 0.0)));
	}
	float edge;
	float shown = opened(p, size * 0.5, size, edge);
	COLOR = vec4(color + spirit_fire(edge), max(paint.a * shown, smoothstep(0.0, 0.5, edge)) * COLOR.a);
}
