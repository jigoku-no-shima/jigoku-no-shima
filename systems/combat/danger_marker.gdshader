shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D area : filter_linear, repeat_disable, hint_default_black;
uniform vec4 base : source_color = vec4(1.0, 0.07, 0.03, 0.4);
uniform vec4 fill : source_color = vec4(1.0, 0.07, 0.03, 0.85);
uniform vec2 filled = vec2(1.0);
uniform vec2 from = vec2(0.5);
uniform float nearer = 0.18;
uniform vec2 lane = vec2(0.0);
uniform float rim = 0.09;
uniform float inside_alpha = 0.3;
uniform float covered = 0.0;

float shape(vec2 at, vec2 size) {
	if (size.x <= 0.0) {
		return texture(area, at).a;
	}
	float edge = min(min(at.x, 1.0 - at.x) * size.x, min(at.y, 1.0 - at.y) * size.y);
	return mix(inside_alpha, 1.0, smoothstep(rim + 0.02, rim - 0.02, edge)) * smoothstep(0.0, 0.03, edge);
}

void vertex() {
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= max(1.0 - nearer / length(seen), 0.5);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	float under = shape(UV, lane) * base.a;
	vec2 at = (UV - from) / max(filled, vec2(0.001)) + from;
	float inside = step(0.0, min(min(at.x, at.y), min(1.0 - at.x, 1.0 - at.y)));
	float over = shape(at, lane * filled) * inside * fill.a;
	ALPHA = over + under * (1.0 - over);
	if (UV.y * lane.y < covered) {
		discard;
	}
	ALBEDO = (fill.rgb * over + base.rgb * under * (1.0 - over)) / max(ALPHA, 0.001);
}
