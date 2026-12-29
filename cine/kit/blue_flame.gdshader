shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float clock = 0.0;
uniform float strength = 1.0;
uniform vec3 lean = vec3(0.0);

varying vec2 spot;
varying float side;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), cross(to_cam, right), 0.6));
	spot = VERTEX.xy;
	side = dot(lean, right);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(origin + (right * spot.x + up * spot.y) * size, 1.0)).xyz;
}

float layered(vec2 p) {
	return (noise(p) + noise(p * 2.0 + 7.0) * 0.5 + noise(p * 4.0 + 19.0) * 0.25) / 1.75;
}

float tongue(vec2 p, float tall, float wide, float mark) {
	float h = clamp(p.y / tall, 0.0, 1.0);
	float x = p.x + side * h * h;
	x += (layered(vec2(p.x * 1.8 + mark, p.y * 1.5 - clock * 1.5)) - 0.5) * 0.75 * h * (wide / 0.3);
	x += sin(clock * 3.1 + mark + h * 3.0) * 0.05 * h;
	float body = wide * pow(h, 0.42) * pow(1.0 - h, 1.15) * 2.25;
	float f = 1.0 - abs(x) / max(body, 0.001);
	f += (layered(vec2(x * 4.6 + mark * 3.0, p.y * 2.5 - clock * 2.9)) - 0.5) * mix(0.4, 2.3, h);
	f -= (1.0 - smoothstep(0.0, 0.035, h)) * 0.9 + smoothstep(0.72, 1.0, h) * 2.5;
	return f;
}

void fragment() {
	float power = clamp(strength, 0.0, 1.0);
	vec2 p = spot - vec2(0.0, -0.38);
	float tall = mix(0.35, 1.3, power);
	float f = tongue(p, tall, mix(0.12, 0.31, power), 3.0);
	float heart = f;
	f = max(f, tongue(p - vec2(-0.19, 0.03) * power, tall * 0.58, 0.14 * power + 0.03, 21.0) - 0.05);
	f = max(f, tongue(p - vec2(0.2, 0.05) * power, tall * 0.66, 0.14 * power + 0.03, 47.0) - 0.05);
	float h = clamp(p.y / tall, 0.0, 1.0);
	float soft = clamp(fwidth(f), 0.03, 0.2);
	float outer = smoothstep(0.0, soft, f);
	float middle = smoothstep(0.26, 0.26 + soft, f - h * 0.12 - pow(1.0 - smoothstep(0.0, 0.12, h), 2.0) * 0.5);
	float inner = smoothstep(0.42, 0.42 + soft, mix(heart, f, 0.35) - h * 0.45 - pow(1.0 - smoothstep(0.0, 0.3, h), 2.0) * 0.6);
	vec3 fire = spirit_fire(outer * 0.36 + middle * 0.3 + inner * 0.34) * mix(1.15, 1.45, inner);
	float away = length((spot - vec2(0.0, -0.05)) / vec2(1.45, 1.45));
	float halo = max(1.0 - away * away, 0.0);
	halo = halo * halo * halo * (0.3 + 0.03 * sin(clock * 7.0));
	float seen = smoothstep(0.0, 0.08, strength);
	ALBEDO = (fire * outer + mix(fringe, flame, halo * 2.0) * halo * (1.0 - outer)) * seen;
	ALPHA = outer * seen * 0.92;
}
