shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec4 tint : source_color = vec4(0.72, 0.72, 0.7, 1.0);
uniform float brightness = 1.0;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float thickness = 2.2;
uniform vec3 calm_place = vec3(0.0);
uniform float calm_size = 3.0;
uniform vec3 seen_place = vec3(0.0);
uniform float seen = 1.0;
uniform sampler3D lumps : filter_linear, repeat_enable;

const int STEPS = 3;
const float DEEP = 1.5;

varying vec3 place;
varying float turn;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	mat4 upright = mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)) * scale.x, 0.0), vec4(0.0, scale.y, 0.0, 0.0), vec4(INV_VIEW_MATRIX[2].xyz, 0.0), MODEL_MATRIX[3]);
	place = (upright * vec4(VERTEX, 1.0)).xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * upright;
	turn = INSTANCE_CUSTOM.x * 0.001 + float(INSTANCE_ID % 97) * 3.7;
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	float deep = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, deep, 1.0);
	float room = clamp((VERTEX.z - behind.z / behind.w) / 0.9, 0.0, 1.0);
	float near = smoothstep(1.6, 5.0, -VERTEX.z);
	float calm = mix(0.12, 1.0, smoothstep(calm_size * 0.6, calm_size * 1.7, distance(place.xz, calm_place.xz)));
	vec3 him = (VIEW_MATRIX * vec4(seen_place, 1.0)).xyz;
	float aside = length(cross(normalize(VERTEX), him));
	float before = smoothstep(-3.0, -1.2, VERTEX.z - him.z);
	float hides = before * (1.0 - smoothstep(1.5, 3.4, aside)) * seen;
	float most = COLOR.a * room * near * calm * amount * (1.0 - 0.97 * hides);
	float body = 0.0;
	float cloud = 0.0;
	if (most > 0.004 && dot(from_middle, from_middle) < 1.0) {
		vec3 way = normalize(place - CAMERA_POSITION_WORLD);
		for (int i = 0; i < STEPS; i++) {
			float along = (float(i) + 0.5) / float(STEPS) * 2.0 - 1.0;
			vec3 at = place + way * along * DEEP;
			float lump = textureLod(lumps, at * 0.055 + vec3(TIME * 0.012, turn * 0.13, 0.0), 0.0).r * 0.6 + textureLod(lumps, at.zxy * 0.15 - vec3(turn * 0.17, 0.0, TIME * 0.02), 0.0).r * 0.4;
			cloud += lump;
			body += (1.0 - smoothstep(0.15, 1.0, length(vec3(from_middle, along * 0.8)))) * smoothstep(0.2, 0.75, lump);
		}
	}
	ALBEDO = tint.rgb * brightness * mix(0.86, 1.05, cloud / float(STEPS));
	ALPHA = min(body / float(STEPS) * thickness, 1.0) * most;
}
