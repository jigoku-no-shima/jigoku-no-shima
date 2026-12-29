shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 ink : source_color = vec3(0.93, 0.8, 0.52);
uniform float drawn : hint_range(0.0, 1.0) = 0.0;
uniform float gone : hint_range(0.0, 1.0) = 0.0;

const float TURNS = 1.6;

void vertex() {
	mat4 seen = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * seen;
}

void fragment() {
	vec2 at = (UV - 0.5) * vec2(2.0, -2.0);
	float round = length(at);
	float turn = atan(at.y, at.x) / TAU + 0.25;
	float near = 1.0;
	float along = 0.0;
	for (int i = 0; i < 3; i++) {
		float step_on = fract(turn) + float(i);
		if (step_on > TURNS) {
			break;
		}
		float gap = abs(round - (0.1 + 0.42 * step_on));
		if (gap < near) {
			near = gap;
			along = step_on / TURNS;
		}
	}
	float thick = 0.105 * sqrt(max(sin(PI * mix(0.12, 0.98, along)), 0.0));
	float line = 1.0 - smoothstep(thick - 0.03, thick + 0.01, near);
	float shown = 1.0 - smoothstep(drawn * 1.08 - 0.06, drawn * 1.08, along);
	ALBEDO = ink;
	ALPHA = line * shown * (1.0 - gone) * 0.95 * (1.0 - smoothstep(0.9, 0.99, round));
}
