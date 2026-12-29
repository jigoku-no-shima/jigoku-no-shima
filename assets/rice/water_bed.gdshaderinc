uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 wet_ground : source_color = vec3(0.075, 0.06, 0.04);
uniform float wet_band = 0.07;

float water_over(vec2 screen, mat4 unproject, mat4 view_to_world, float level) {
	vec4 seen = unproject * vec4(screen * 2.0 - 1.0, texture(depth_texture, screen).r, 1.0);
	return level - (view_to_world * vec4(seen.xyz / seen.w, 1.0)).y;
}
