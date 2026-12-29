shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://assets/vfx/flame.gdshaderinc"
#include "res://assets/wind/wind.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
instance uniform vec3 smoulder : source_color = vec3(0.4, 0.05, 0.02);
instance uniform vec3 body : source_color = vec3(0.9, 0.29, 0.05);
instance uniform vec3 heart : source_color = vec3(1.0, 0.74, 0.34);
instance uniform int tongues = 5;
instance uniform vec2 bed = vec2(0.12, 0.12);
instance uniform float thick = 0.13;
instance uniform float speed = 1.0;
instance uniform float wind = 0.0;
instance uniform float glow = 0.12;
instance uniform float strength = 1.0;
instance uniform float own_seed = -1.0;

varying vec2 spot;
varying flat float seed;
varying flat float kin;
varying flat float tall;
varying flat float far_back;
varying flat float lean;
varying flat float soft;
varying flat float glows;
varying flat float near_by;

vec3 stand(int i, int count) {
	float ring = i == 0 ? 0.0 : sqrt(float(i) / float(max(count - 1, 1)));
	float turn = float(i) * 2.4 + 0.6;
	return vec3(cos(turn) * ring * bed.x, ring, sin(turn) * ring * bed.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	float away = distance(CAMERA_POSITION_WORLD, origin);
	vec3 to_cam = (CAMERA_POSITION_WORLD - origin) / max(away, 0.001);
	near_by = 1.0 - smoothstep(FAR_FROM, FAR_TO, away);
	vec3 right = normalize(vec3(to_cam.z, 0.0, -to_cam.x) + vec3(0.0001, 0.0, 0.0));
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), cross(to_cam, right), 0.3));
	kin = own_seed < 0.0 ? fract(dot(origin, vec3(0.37, 0.11, 0.73))) * 40.0 : own_seed;
	lean = dot(vec3(WIND_WAY.x, 0.0, WIND_WAY.y), right) * wind_force(origin.xz, TIME) * wind;
	int count = clamp(tongues, 1, MOST_TONGUES);
	vec3 at = origin;
	glows = INSTANCE_ID == 0 ? 1.0 : 0.0;
	soft = size * 0.09;
	seed = kin;
	tall = 1.0;
	far_back = 0.0;
	if (INSTANCE_ID == 0) {
		glows = 0.001 + smoothstep(8.0, FAR_TO, away);
		spot = VERTEX.xy * 2.0;
		soft = size * 0.35;
		at += vec3(0.0, 0.34 * size, 0.0) + (right * spot.x + cross(to_cam, right) * spot.y) * size * 0.6;
	} else if (INSTANCE_ID > count) {
		at = vec3(0.0);
	} else {
		int pick = 0;
		for (int i = 0; i < count; i++) {
			float mine = dot(mat3(MODEL_MATRIX) * (stand(i, count) * vec3(1.0, 0.0, 1.0)), to_cam) + float(i) * 0.00001;
			int behind = 0;
			for (int k = 0; k < count; k++) {
				behind += dot(mat3(MODEL_MATRIX) * (stand(k, count) * vec3(1.0, 0.0, 1.0)), to_cam) + float(k) * 0.00001 < mine ? 1 : 0;
			}
			pick = behind == INSTANCE_ID - 1 ? i : pick;
		}
		vec3 foot = stand(pick, count);
		seed = kin + float(pick) * 7.3;
		tall = mix(0.86, 0.4, foot.y) + (noise2(vec2(TIME * speed * 1.5, seed)) - 0.4) * mix(0.3, 0.5, foot.y);
		tall *= pick < FAR_TONGUES ? 1.0 : near_by;
		float v = VERTEX.y + 0.5;
		spot = vec2(VERTEX.x * (thick * 3.0 + tall * 0.5), v * tall);
		vec3 place = mat3(MODEL_MATRIX) * vec3(foot.x, 0.0, foot.z);
		far_back = clamp(0.5 - 0.5 * dot(place, to_cam) / (max(bed.x, bed.y) * size), 0.0, 1.0);
		at += place * (1.0 - 0.55 * v * tall) + (right * spot.x + up * spot.y) * size;
	}
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	float touch = 1.0;
	if (near_by > 0.0) {
		vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
		touch = smoothstep(0.0, 1.0, (VERTEX.z - seen.z / seen.w) / soft);
	}
	if (glows > 0.0) {
		float halo = max(1.0 - dot(spot, spot), 0.0);
		ALBEDO = body * halo * halo * halo * glow * glows * strength * touch;
		ALPHA = 0.0;
	} else {
		vec2 p = vec2(spot.x - lean * 0.5 * spot.y * spot.y, spot.y);
		vec4 fire = paint_tongue(p, tall, thick * mix(1.35, 1.0, near_by), seed, kin, TIME * speed, far_back, smoulder, body, heart) * touch * strength;
		ALBEDO = fire.rgb;
		ALPHA = fire.a;
	}
}
