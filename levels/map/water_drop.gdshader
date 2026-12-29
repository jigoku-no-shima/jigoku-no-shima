shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, specular_disabled;

uniform float rim : hint_range(0.0, 1.0) = 0.75;

void vertex() {
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 flight = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xy;
	float wide = length(MODEL_MATRIX[0].xyz);
	float far = length(flight);
	vec2 along = far > 0.0001 ? flight / far : vec2(0.0, 1.0);
	VERTEX = middle + vec3(along * VERTEX.y * max(far, wide) + vec2(along.y, -along.x) * VERTEX.x * wide, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.6));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	at.x *= 1.0 + 0.35 * max(at.y, 0.0);
	float out_from = length(at);
	float glint = smoothstep(0.34, 0.08, length(at - vec2(-0.3, -0.35)));
	vec3 water = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(water, vec3(1.0), 0.18 * smoothstep(0.4, 0.9, out_from) + 0.65 * glint);
	BACKLIGHT = water * 0.5;
	ROUGHNESS = 1.0;
	float near = smoothstep(0.35, 0.9, -VERTEX.z);
	ALPHA = smoothstep(1.0, 0.8, out_from) * max(mix(COLOR.a, max(COLOR.a, rim), smoothstep(0.35, 0.85, out_from)), glint) * near;
}
