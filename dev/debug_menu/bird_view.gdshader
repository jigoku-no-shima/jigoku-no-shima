shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 back : source_color;
uniform vec4 left;
uniform vec4 right;
uniform float spare = 0.6;
uniform bool real = false;
uniform int count = 0;
uniform vec4 pieces[256];
uniform sampler2D ground : filter_nearest, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec4 spot = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	vec3 near = spot.xyz / spot.w;
	float away = length(near);
	if (abs(away - texture(ground, SCREEN_UV).r) > 0.15 + away * 0.004) {
		discard;
	}
	vec3 place = (INV_VIEW_MATRIX * vec4(near, 1.0)).xyz;
	bool drawn = !real && max(dot(left.xyz, place) - left.w, dot(right.xyz, place) - right.w) < spare;
	for (int i = 0; i < count && !drawn; i++) {
		drawn = all(greaterThanEqual(place.xz, pieces[i].xy)) && all(lessThanEqual(place.xz, pieces[i].zw));
	}
	if (drawn) {
		discard;
	}
	ALBEDO = back;
}
