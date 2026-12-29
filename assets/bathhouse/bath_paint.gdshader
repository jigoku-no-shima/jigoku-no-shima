shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/wind.gdshaderinc"
#include "res://assets/paint/strokes.gdshaderinc"

instance uniform float veil : hint_range(0.0, 1.0) = 0.0;

const float DOTS[16] = { 0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34 };

varying vec3 paint;

void vertex() {
	mat3 frame = stroke_frame(CUSTOM0);
	mat3 seen = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * frame;
	stroke_spot = VERTEX * frame + stroke_start(CUSTOM0);
	stroke_side = NORMAL * frame;
	stroke_along = normalize(seen[0]);
	stroke_across = normalize(seen[1]);
	stroke_out = normalize(seen[2]);
	stroke_kind = stroke_mark(CUSTOM0);
	stroke_edge = CUSTOM1;
	paint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	float loose = COLOR.a;
	if (loose > 0.004) {
		vec2 root = MODEL_MATRIX[3].xz;
		vec3 way = vec3(UV2.x, UV.y, UV2.y);
		float phase = dot(root, vec2(0.71, 1.13)) + UV.x * 1.7;
		float push = wind_force(root, TIME) * loose * (0.45 * sin(TIME * 1.7 + phase) + 0.2 * sin(TIME * 4.3 - loose * 2.6 + phase * 2.0));
		VERTEX += way * push;
		VERTEX.y += dot(way, way) * push * push * 0.4;
	}
}

void fragment() {
	if (veil > 0.0) {
		ivec2 dot_at = ivec2(FRAGCOORD.xy) & ivec2(3);
		if (veil > DOTS[dot_at.x + dot_at.y * 4]) {
			discard;
		}
	}
	vec3 bump;
	ALBEDO = stroke_over(paint, bump);
	NORMAL = normalize(NORMAL + bump);
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
