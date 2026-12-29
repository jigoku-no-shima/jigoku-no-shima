shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.74, 0.3);
uniform vec3 hot : source_color = vec3(1.0, 0.92, 0.66);
uniform float strength = 1.0;
uniform float cover : hint_range(0.0, 1.0) = 0.35;
uniform float size = 0.5;
uniform float ring = 0.15;

varying float near;

float beams(float turn, float d, float count, float seed) {
	float x = fract(turn) * count;
	float i = floor(x);
	float n = hash2(vec2(i, seed));
	float side = abs(fract(x) - 0.5) / count * TAU * d;
	float along = (d - ring) / (mix(0.5, 1.0, n) * (size * 0.96 - ring));
	float wide = mix(0.007, 0.016, n) * (1.0 + along);
	float pulse = 0.7 + 0.3 * sin(TIME * (0.6 + n) + n * 40.0);
	return smoothstep(wide, wide * 0.35, side) * smoothstep(0.0, 0.1, along) * pow(1.0 - clamp(along, 0.0, 1.0), 1.4) * pulse;
}

void vertex() {
	near = smoothstep(0.5, 1.3, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * size;
	float d = length(p);
	float turn = atan(p.y, p.x + 0.00001) / TAU + 0.5;
	float rays = beams(turn + TIME * 0.012, d, 16.0, 3.0) + beams(turn - TIME * 0.008, d, 11.0, 7.0) * 0.7;
	float soft = exp(-abs(d - ring) * 18.0) * 0.28 * (1.0 - smoothstep(ring, size * 0.95, d));
	float shape = min(rays * 0.75 + soft, 1.0) * near;
	ALBEDO = mix(color, hot, clamp(rays * (1.0 - d / size), 0.0, 1.0)) * shape * strength;
	ALPHA = shape * cover;
}
