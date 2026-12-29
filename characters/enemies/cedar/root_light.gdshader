shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;

uniform sampler2D roots : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 land = vec3(0.0);
uniform float side = 26.0;
uniform vec3 gold : source_color = vec3(1.0, 0.67, 0.1);
uniform vec3 hot : source_color = vec3(1.0, 0.88, 0.38);
uniform vec3 soil : source_color = vec3(0.1, 0.06, 0.035);
uniform vec2 waves[3];

const float LONGEST = 20.0;
const float ON_GROUND = 0.035;
const float FLATTEST = 0.12;
const float SOFT = 1.6;
const float MIST = 0.045;

varying float base;

float ground(vec2 at) {
	return land.z > 0.0 ? textureLod(heights, (at - land.xy + 0.5) / land.z, 0.0).r : base;
}

void vertex() {
	base = MODEL_MATRIX[3].y;
}

void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
	vec4 spot = INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0);
	float off = abs(spot.y - ground(spot.xz));
	mat3 home = transpose(mat3(MODEL_MATRIX));
	vec2 uv = (home * (spot.xyz - MODEL_MATRIX[3].xyz)).xz / side + 0.5;
	vec3 look = (INV_VIEW_MATRIX * vec4(normalize(seen.xyz), 0.0)).xyz;
	float away = length(seen.xyz / seen.w);
	float dot_size = 2.0 * away * SOFT / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) / side;
	vec2 ahead = normalize((home * look).xz);
	vec4 root = textureGrad(roots, uv, vec2(-ahead.y, ahead.x) * dot_size, ahead * dot_size / max(-look.y, FLATTEST));
	vec3 faces = normalize(cross(dFdy(spot.xyz), dFdx(spot.xyz)));
	float lies = smoothstep(0.6, 0.88, abs(faces.y));
	float along = root.g * LONGEST;
	float open = 0.0;
	float light = 0.0;
	for (int i = 0; i < 3; i++) {
		float behind = waves[i].x - along;
		open = max(open, waves[i].y * smoothstep(-0.35, 0.35, behind));
		float head = exp(-behind * behind * 0.9);
		float pulse = 0.8 + 0.2 * sin(along * 2.2 - TIME * 4.0);
		light = max(light, waves[i].y * smoothstep(-0.7, 0.15, behind) * (0.7 * pulse + 1.3 * head));
	}
	float seam = root.a * open * exp(-away * MIST * 1.5);
	vec3 shine = mix(gold, hot, root.r * root.r * 0.8) * root.r * light * 3.0 + gold * root.b * light * 0.5;
	float cover = 1.0 - (1.0 - seam * 0.9) * (1.0 - min(max(shine.r, shine.g) * 0.5, 1.0));
	ALBEDO = (shine + soil * soil * seam) / max(cover, 0.001);
	float far = ON_GROUND + away * 0.006;
	ALPHA = cover * lies * exp(-away * MIST) * (1.0 - smoothstep(far, far * 2.5, off));
}
