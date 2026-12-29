shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 color : source_color = vec3(0.15, 0.45, 1.0);
uniform vec3 hot : source_color = vec3(0.7, 0.9, 1.0);
uniform vec3 source = vec3(0.0);
uniform float radius = 0.0;
uniform float width = 1.6;
uniform float strength = 1.0;

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).x;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	seen.xyz /= seen.w;
	vec3 spot = (INV_VIEW_MATRIX * vec4(seen.xyz, 1.0)).xyz;
	vec3 face = normalize(cross(dFdx(seen.xyz), dFdy(seen.xyz)) + vec3(0.0, 0.0, 0.000001));
	vec3 way = (VIEW_MATRIX * vec4(source - spot, 0.0)).xyz;
	float away = length(way);
	float facing = 0.35 + 0.65 * abs(dot(face, way / max(away, 0.001)));
	float behind = radius - away;
	float glow = smoothstep(-0.12, 0.0, behind) * (1.0 - smoothstep(0.0, width, behind));
	float line = smoothstep(-0.12, 0.0, behind) * (1.0 - smoothstep(0.04, 0.22, behind));
	ALBEDO = (color * glow * glow * glow * 0.4 + mix(color, hot, 0.5) * line * 0.6) * facing * strength;
}
