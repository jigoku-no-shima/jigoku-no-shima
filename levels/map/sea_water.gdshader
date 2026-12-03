shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D floor_depth : filter_linear, repeat_disable;
uniform float floor_depth_range = 2.0;
uniform float calm_depth = 0.3;
uniform float full_depth = 1.2;

uniform vec3 shallow_color : source_color = vec3(0.41, 0.82, 0.85);
uniform vec3 deep_color : source_color = vec3(0.05, 0.3, 0.56);
uniform vec3 crest_color : source_color = vec3(0.45, 0.85, 0.92);
uniform vec3 rim_color : source_color = vec3(0.75, 0.9, 1.0);
uniform float deep_depth = 1.3;
uniform float shallow_alpha = 0.55;
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
uniform float foam_width = 0.14;
uniform float foam_speed = 0.6;
uniform float whitecaps = 0.8;
uniform float wave_height = 0.55;
uniform float wave_speed = 1.0;
uniform float wave_scale = 1.0;
uniform float crest_sharpness = 2.2;
uniform vec2 near_center = vec2(256.0, 256.0);
uniform float near_half = 356.0;
uniform bool far_plane = false;
uniform vec2 map_min = vec2(0.0, 0.0);
uniform vec2 map_max = vec2(512.0, 512.0);

varying vec3 world_pos;
varying float crest;

float swell(vec2 p, vec2 dir, float len, float spd, float t) {
	return sin(dot(p, normalize(dir)) * 6.2831 / len - t * spd);
}

float waves(vec2 p) {
	float t = TIME * wave_speed;
	vec2 q = p * wave_scale;
	float w = swell(q, vec2(1.0, 0.35), 26.0, 1.0, t) * 0.4;
	w += swell(q, vec2(0.6, 1.0), 17.0, 1.35, t) * 0.27;
	w += swell(q, vec2(-0.4, 1.0), 11.0, 1.8, t) * 0.18;
	w += swell(q, vec2(1.0, -0.8), 7.0, 2.3, t) * 0.15;
	return w * 0.5 + 0.5;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crest = 0.0;
	if (!far_plane) {
		float edge = max(abs(world_pos.x - near_center.x), abs(world_pos.z - near_center.y));
		float keep = 1.0 - smoothstep(near_half - 40.0, near_half - 4.0, edge);
		vec2 uv = (world_pos.xz - map_min) / (map_max - map_min);
		float sea_floor = floor_depth_range;
		if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) {
			sea_floor = textureLod(floor_depth, uv, 0.0).r * floor_depth_range;
		}
		keep *= smoothstep(calm_depth, full_depth, sea_floor);
		crest = pow(clamp(waves(world_pos.xz), 0.0, 1.0), crest_sharpness) * keep;
		float h = crest * wave_height;
		VERTEX.y += h;
		world_pos.y += h;
	}
}

void fragment() {
	if (far_plane && max(abs(world_pos.x - near_center.x), abs(world_pos.z - near_center.y)) < near_half) {
		discard;
	}
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	view.xyz /= view.w;
	vec3 floor_pos = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float depth = max(world_pos.y - floor_pos.y, 0.0);
	vec2 out2 = max(map_min - world_pos.xz, world_pos.xz - map_max);
	float off_map = smoothstep(-60.0, 0.0, max(out2.x, out2.y));
	if (raw < 0.000001 || far_plane) {
		off_map = 1.0;
	}
	float still_depth = mix(depth, deep_depth * 2.0, off_map);

	vec3 col = mix(shallow_color, deep_color, smoothstep(0.0, deep_depth, still_depth));
	col = mix(col * 0.62, crest_color, crest * 0.7);

	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, rim_color, rim * 0.25);

	float pulse = sin(TIME * foam_speed + world_pos.x * 0.21 + world_pos.z * 0.17) * 0.5 + 0.5;
	float band = foam_width * (0.65 + 0.35 * pulse) * (1.0 - off_map);
	float foam = 1.0 - smoothstep(band * 0.7, band + 0.001, depth);
	float streak = sin(world_pos.x * 0.9 + world_pos.z * 0.55 + TIME * 0.8) * sin(world_pos.z * 1.3 - world_pos.x * 0.4 - TIME * 0.6);
	float cap = smoothstep(0.66, 0.86, crest + streak * 0.1) * whitecaps;
	foam = max(foam, cap);

	ALBEDO = mix(col, foam_color, foam);
	ALPHA = mix(mix(shallow_alpha, 1.0, smoothstep(0.0, 0.8, still_depth)), 1.0, foam);
	NORMAL = n;
	ROUGHNESS = mix(0.08, 0.9, foam);
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
