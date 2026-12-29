shader_type spatial;
render_mode cull_disabled;

#include "res://assets/paint/strokes.gdshaderinc"

uniform float shine = 1.3;
uniform float swing_speed = 0.9;

varying flat float lit;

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
	vec3 place = MODEL_MATRIX[3].xyz;
	float swings = step(0.001, dot(abs(UV2), vec2(1.0)));
	float phase = TIME * swing_speed + place.x * 0.7 + place.z * 0.9;
	VERTEX.xz += UV2 * COLOR.a * (sin(phase) + 0.4 * sin(phase * 2.3)) * swings;
	lit = 1.0 - swings;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec3 bump;
	float plain = clamp(COLOR.a * lit * 1.5, 0.0, 1.0);
	ALBEDO = mix(stroke_over(paint, bump), paint, plain);
	NORMAL = normalize(NORMAL + bump * (1.0 - plain));
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	EMISSION = paint * COLOR.a * lit * shine;
}
