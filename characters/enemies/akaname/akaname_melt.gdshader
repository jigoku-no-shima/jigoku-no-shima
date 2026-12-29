shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bump = 1.6;
uniform float wet_look = 0.9;
uniform float run_speed = 0.05;
uniform float melt : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ground;
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec3 eye_0;
uniform vec3 eye_1;
uniform vec3 eye_spot_0;
uniform vec3 eye_spot_1;
uniform float eye_size = 1.0;
uniform mat3 eye_turn_0;
uniform mat3 eye_turn_1;
uniform vec4 filth : source_color = vec4(0.33, 0.38, 0.09, 1.0);
uniform vec4 filth_light : source_color = vec4(0.50, 0.55, 0.17, 1.0);

varying float gone;
varying float eye;
varying vec3 spot;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 side = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	eye = step(0.2, COLOR.g);
	float high = dot(at - ground, up);
	float grain = noise3(at * 3.2);
	float runs = noise2(vec2(atan(at.z - ground.z, at.x - ground.x) * 3.0, 4.0));
	float late = 0.16 * grain + 0.26 * clamp(high / 0.6, 0.0, 1.0);
	gone = smoothstep(late, late + 0.56, melt);
	if (eye > 0.5) {
		gone = 0.0;
		bool left = distance(at, eye_0) < distance(at, eye_1);
		mat3 turn = eye_turn_1;
		if (left) {
			turn = eye_turn_0;
		}
		at = (left ? eye_spot_0 : eye_spot_1) + turn * (at - (left ? eye_0 : eye_1)) * eye_size;
		side = turn * side;
	} else {
		vec3 base = at - up * high;
		vec3 out_way = base - ground;
		float slump = smoothstep(0.0, 0.7, gone);
		high = mix(high, -0.06, gone * gone * (3.0 - 2.0 * gone));
		high += 0.05 * sin(gone * 3.14159) * (runs - 0.4);
		at = base + up * high - out_way * 0.12 * gone + normalize(out_way + vec3(0.0001)) * 0.16 * slump * (1.0 - gone) * runs;
		side = normalize(mix(side, up, gone * 0.7));
	}
	spot = at;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(side, 0.0)).xyz);
}

void fragment() {
	if (gone > 0.985) {
		discard;
	}
	vec4 paint = texture(picture, UV);
	vec2 texel = 1.0 / vec2(textureSize(picture, 0));
	float slope_x = texture(picture, UV + vec2(texel.x, 0.0)).a - texture(picture, UV - vec2(texel.x, 0.0)).a;
	float slope_y = texture(picture, UV + vec2(0.0, texel.y)).a - texture(picture, UV - vec2(0.0, texel.y)).a;
	NORMAL_MAP = normalize(vec3(-slope_x * bump, slope_y * bump, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0 - gone * 0.8;

	float wet = max(COLOR.r * wet_look, smoothstep(0.0, 0.3, melt)) * (1.0 - eye);
	float film = smoothstep(0.35, 0.75, noise2(UV2 * vec2(38.0, 13.0) + vec2(0.0, TIME * run_speed * 13.0))) * wet;
	float creep = noise3(spot * vec3(7.0, 3.0, 7.0) + vec3(0.0, melt * 5.0, 0.0));
	float coat = smoothstep(creep, creep + 0.12, max(gone * 1.5, melt * 1.15) - 0.05) * (1.0 - eye);
	vec3 slime = mix(filth.rgb, filth_light.rgb, smoothstep(0.5, 0.62, noise3(spot * 9.0)));
	ALBEDO = mix(paint.rgb * mix(1.0, 0.82, film), slime, coat);
	ROUGHNESS = mix(mix(0.85, 0.18, clamp(wet * 0.45 + film * 0.6, 0.0, 1.0)), 0.4, coat);
	SPECULAR = mix(mix(0.2, 0.55, max(wet, eye)), 0.25, coat);
	EMISSION = paint.rgb * clamp((paint.r - paint.b) * 1.6, 0.0, 1.0) * COLOR.g * 2.2;
}
