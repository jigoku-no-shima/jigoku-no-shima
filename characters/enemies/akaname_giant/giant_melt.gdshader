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
uniform vec3 half_way = vec3(1.0, 0.0, 0.0);
uniform float tall = 1.4;
uniform float reach = 1.1;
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
		vec3 from_middle = base - ground;
		vec3 out_way = from_middle - half_way * clamp(dot(from_middle, half_way) / max(dot(half_way, half_way), 0.0001), -1.0, 1.0);
		float lumps = noise3(at * vec3(1.9, 0.6, 1.9));
		float sag = smoothstep(0.0, 0.8, melt + (lumps - 0.5) * 0.16);
		float roof = tall * mix(1.1, 0.09, sag) * (0.75 + 0.5 * lumps) * (1.0 - 0.3 * smoothstep(0.0, 1.1, length(out_way)) * sag);
		float low = high / pow(1.0 + pow(max(high, 0.0) / roof, 2.5), 0.4);
		low = mix(high, low, smoothstep(0.0, 0.14, melt));
		gone = clamp(1.0 - low / max(high, 0.02), 0.0, 1.0);
		float sink = smoothstep(0.66, 1.0, melt);
		vec3 spread = out_way * (1.0 + 0.55 * gone * (1.0 - 0.5 * sink));
		spread *= mix(1.0, min(reach / max(length(spread), 0.01), 1.0), smoothstep(0.35, 0.8, melt));
		at = base - out_way + spread + up * (low - (0.12 + 0.15 * tall) * sink);
		side = normalize(mix(side, up, gone * 0.75));
	}
	spot = at;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(side, 0.0)).xyz);
}

void fragment() {
	if (melt > 0.99 && eye < 0.5) {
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
	float creep = noise3(spot * vec3(2.4, 1.1, 2.4) + vec3(0.0, melt * 2.0, 0.0)) * 0.75 + noise3(spot * 5.3 + 11.0) * 0.25;
	float coat = smoothstep(creep, creep + 0.12, max(gone * 1.25, melt * 1.3) - 0.05) * (1.0 - eye);
	vec3 slime = mix(filth.rgb, filth_light.rgb, smoothstep(0.5, 0.62, noise3(spot * 3.5)));
	ALBEDO = mix(paint.rgb * mix(1.0, 0.82, film), slime, coat);
	ROUGHNESS = mix(mix(0.85, 0.18, clamp(wet * 0.45 + film * 0.6, 0.0, 1.0)), 0.4, coat);
	SPECULAR = mix(mix(0.2, 0.55, max(wet, eye)), 0.25, coat);
	EMISSION = paint.rgb * clamp((paint.r - paint.b) * 1.6, 0.0, 1.0) * COLOR.g * 2.2;
}
