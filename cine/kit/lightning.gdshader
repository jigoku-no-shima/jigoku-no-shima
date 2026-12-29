shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 core : source_color = vec3(0.93, 0.97, 1.0);
uniform vec3 edge : source_color = vec3(0.32, 0.5, 1.0);
uniform float amount = 1.0;
uniform float halo = 0.0;
uniform float width = 2.0;

varying float across;
varying flat float power;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 look = at - CAMERA_POSITION_WORLD;
	vec3 side = normalize(cross(look, NORMAL));
	float pixel = 2.0 * length(look) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(width * UV.y, pixel * 1.6) * mix(1.0, 11.0, halo);
	across = UV.x;
	power = COLOR.r;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + side * UV.x * wide, 1.0);
}

void fragment() {
	float near = 1.0 - abs(across);
	vec3 color = mix(edge * 1.4, core * 2.2, smoothstep(0.3, 0.55, near)) * smoothstep(0.0, 0.25, near);
	vec3 glow = edge * near * near * near * 0.42;
	ALBEDO = mix(color, glow, halo) * amount * power;
}
