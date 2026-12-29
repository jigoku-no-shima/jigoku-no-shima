shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 inner : source_color = vec3(0.45, 0.85, 1.0);
uniform vec3 outer : source_color = vec3(0.06, 0.3, 0.9);
uniform float size = 46.0;
uniform float grow_from = 350.0;
uniform float soft = 14.0;
uniform float power = 1.1;
uniform float squash = 1.0;
instance uniform float strength = 1.0;

void vertex() {
	vec3 center = (VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0)).xyz;
	float far = length(center);
	float wide = size * max(1.0, far / grow_from);
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.x * wide, VERTEX.y * wide * squash, 0.0), 1.0);
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec4 here = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, FRAGCOORD.z, 1.0);
	float gap = here.z / here.w - behind.z / behind.w;
	float edge = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	float wide = edge * edge;
	float hot = pow(edge, 9.0);
	ALBEDO = (outer * wide * wide * 0.8 + inner * hot * 1.6) * strength * power * clamp(gap / soft, 0.0, 1.0);
}
