shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"
#include "res://cine/kit/night_air.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float clock = 0.0;
uniform float amount = 1.0;
uniform float radius = 45.0;
uniform float slant = 0.3;
uniform float shift = 0.0;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float turn = atan(place.z, place.x) / TAU + 0.5;
	float height = place.y * radius;
	float round_way = turn * 90.0;
	float fine = 0.0;
	float veil = 0.0;
	for (int i = 0; i < 2; i++) {
		float x = i == 0 ? round_way : round_way - 90.0;
		float share = i == 0 ? 1.0 - smoothstep(80.0, 90.0, round_way) : smoothstep(80.0, 90.0, round_way);
		if (share <= 0.0) {
			continue;
		}
		x += height * slant * 0.2 + shift * 31.0;
		fine += noise(vec2(x * 6.0, height * 0.06 + clock * 1.9)) * noise(vec2(x * 2.3 + 40.0, height * 0.03 + clock * 1.2)) * share;
		veil += noise(vec2(x * 0.22 - clock * 0.22, height * 0.012 + shift * 9.0)) * share;
	}
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = VERTEX.z - back.z / max(back.w, 0.0000001);
	float body = smoothstep(0.35, 0.8, veil) * (0.35 + 0.65 * smoothstep(0.12, 0.5, fine));
	vec3 look = normalize(vec3(place.x, abs(place.y) * 0.4, place.z));
	ALBEDO = air(look) * 1.35 + vec3(0.015, 0.025, 0.04);
	ALPHA = body * amount * 0.55 * smoothstep(-1.0, -0.25, place.y) * (1.0 - smoothstep(0.4, 1.4, place.y)) * smoothstep(0.0, 8.0, gap);
}
