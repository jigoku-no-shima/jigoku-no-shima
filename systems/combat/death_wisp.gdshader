shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

const int STEPS = 28;

uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float side = 1.0;
uniform float phase = 0.0;
uniform vec3 pale : source_color = vec3(0.97, 0.96, 0.93);
uniform vec3 shade : source_color = vec3(0.6, 0.62, 0.68);

void vertex() {
	vec3 toward = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z) + vec3(0.0, 0.0, 0.0001));
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), toward));
	mat4 facing = mat4(vec4(across * length(MODEL_MATRIX[0].xyz), 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(toward, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

vec2 strand(float along) {
	float climb = min(along / 0.6, 1.0);
	vec2 at = vec2(0.13 * sin(climb * 5.2 + phase + age * 2.6) * climb, mix(0.06, 0.68, climb));
	if (along > 0.6) {
		float turn = (along - 0.6) / 0.4;
		float angle = turn * 5.6;
		float wide = 0.17 * (1.0 - 0.62 * turn);
		at += vec2(0.17 - cos(angle) * wide, sin(angle) * wide * 1.1);
	}
	return at;
}

void fragment() {
	vec2 at = vec2((UV.x - 0.5) * side, 1.0 - UV.y);
	float grown = smoothstep(0.0, 0.42, age);
	float gone = smoothstep(0.3, 1.0, age);
	float cover = 0.0;
	float light = 0.5;
	float streak = 1.0;
	vec2 last = strand(gone * 0.9);
	for (int i = 1; i <= STEPS; i++) {
		float share = float(i) / float(STEPS);
		float along = mix(gone * 0.9, max(grown, gone * 0.9), share);
		vec2 next = strand(along);
		vec2 way = next - last;
		vec2 off = at - last;
		float near = clamp(dot(off, way) / max(dot(way, way), 0.000001), 0.0, 1.0);
		vec2 out_of = off - way * near;
		float thick = mix(0.12, 0.03, along) * sin(3.1416 * clamp(share * 0.86 + 0.08, 0.0, 1.0)) * (1.0 - 0.55 * gone);
		float here = 1.0 - smoothstep(0.0, thick, length(out_of));
		if (here > cover) {
			cover = here;
			streak = 0.72 + 0.28 * sin(along * 26.0 + dot(out_of, vec2(1.0, -1.0)) / max(thick, 0.001) * 2.6 - age * 7.0);
			light = 0.5 + 0.5 * clamp((out_of.y - out_of.x) / max(thick, 0.001), -1.0, 1.0);
		}
		last = next;
	}
	float edge = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x) * smoothstep(0.0, 0.05, UV.y);
	ALBEDO = mix(shade, pale, smoothstep(0.15, 0.6, light));
	ALPHA = smoothstep(0.0, 0.8, cover) * streak * edge * 0.62 * smoothstep(0.02, 0.16, age) * (1.0 - smoothstep(0.45, 1.0, age));
}
