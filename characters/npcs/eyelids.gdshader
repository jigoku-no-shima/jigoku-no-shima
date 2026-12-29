shader_type spatial;

uniform vec4 eye_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform sampler2D eye_paint : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 lid_color : source_color = vec4(0.79, 0.59, 0.44, 1.0);
uniform vec3 eye_center;
uniform vec3 eye_up = vec3(0.0, 1.0, 0.0);
uniform float lid_top = 0.0;
uniform float lid_low = 0.0;
uniform vec2 paint_rows = vec2(0.0);
uniform float reach = 0.78;
uniform vec4 lash_color : source_color = vec4(0.11, 0.08, 0.07, 1.0);
uniform float lash = 0.07;
uniform float squeeze = 0.0;
uniform vec4 eye_box = vec4(0.0);
uniform float eye_apart = 0.0;

float stroke(vec2 at, vec2 from, vec2 to, float thick) {
	vec2 way = to - from;
	float along = clamp(dot(at - from, way) / dot(way, way), 0.0, 1.0);
	return length(at - from - way * along) - thick * (1.0 - 0.75 * along);
}

float shut_line(vec2 at) {
	float x = clamp(at.x, -0.9, 0.86);
	float low = 0.2 + 0.24 * x - 0.2 * x * x;
	float line = length(at - vec2(x, low)) - 0.125 * (1.0 - 0.5 * x * x);
	line = min(line, stroke(at, vec2(0.7, 0.2), vec2(0.98, 0.56), 0.09));
	line = min(line, stroke(at, vec2(0.36, 0.34), vec2(0.62, 0.7), 0.08));
	line = min(line, stroke(at, vec2(-0.95, -0.12), vec2(-0.45, -0.3), 0.06));
	return line;
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = clamp(dot(world - eye_center, eye_up), 0.0, 1.0);
	if (paint_rows.y > paint_rows.x) {
		height = clamp((paint_rows.y - UV.y) / (paint_rows.y - paint_rows.x), 0.001, 0.999);
	}
	float closed = max(step(1.0 - lid_top * reach, height), step(height, lid_low));
	float line = step(0.02, lid_top) * step(1.0 - lid_top * reach - lash, height);
	vec3 open = mix(eye_color.rgb * texture(eye_paint, UV).rgb, lash_color.rgb, line);
	ALBEDO = mix(open, lid_color.rgb, closed);
	if (squeeze > 0.0 && eye_box.z > 0.0) {
		vec2 at = vec2(eye_apart - abs(UV.x - eye_box.x), UV.y - eye_box.y) / eye_box.zw;
		float lid = max(step(at.y * 0.5 + 0.5, squeeze), step(0.99, squeeze));
		float line = 1.0 - smoothstep(-fwidth(at.y), fwidth(at.y), shut_line(at));
		ALBEDO = mix(ALBEDO, mix(lid_color.rgb, lash_color.rgb, line * smoothstep(0.75, 1.0, squeeze)), lid);
		closed = max(closed, lid);
	}
	ROUGHNESS = 0.8;
	SPECULAR = mix(0.5, 0.2, closed);
}
