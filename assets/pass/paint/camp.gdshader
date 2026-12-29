shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/wind.gdshaderinc"
#include "res://assets/wind/cloth_push.gdshaderinc"
#include "res://assets/paint/strokes.gdshaderinc"

uniform float stroke_size = 1.9;

varying vec3 paint;

void vertex() {
	mat3 frame = stroke_frame(CUSTOM0);
	mat3 seen = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * frame;
	stroke_spot = (VERTEX * frame + stroke_start(CUSTOM0)) / stroke_size;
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
		if (abs(UV.y) < 0.006 && dot(way, wind_along(MODEL_MATRIX)) < 0.0) {
			way = -way;
		}
		float force = wind_force(root, TIME);
		float phase = dot(root, vec2(0.71, 1.13));
		float side = UV.x;
		float wave = sin(TIME * 6.4 - loose * 2.6 + side * 4.0 + phase);
		float push = force * loose * (0.6 + 0.3 * sin(TIME * 2.3 + phase + side * 2.0) + 0.45 * wave * loose);
		float reach = length(way) * push;
		VERTEX += way * push + shoved(VERTEX, MODEL_MATRIX, loose * 0.95, 0.25);
		VERTEX.y += reach * reach * 0.2;
	}
}

void fragment() {
	vec3 bump;
	ALBEDO = stroke_over(paint, bump);
	NORMAL = normalize(NORMAL + bump);
	ROUGHNESS = 0.95;
}
