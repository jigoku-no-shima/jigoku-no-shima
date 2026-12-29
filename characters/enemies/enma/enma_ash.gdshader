shader_type spatial;
render_mode cull_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://characters/enemies/enma/enma_eyes.gdshaderinc"

uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap;
uniform float painted : hint_range(0.0, 1.0) = 1.0;
uniform float foot = 0.0;
uniform float tall = 4.6;
uniform vec3 middle;
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform float burn = 0.0;
uniform float gone = 0.0;

varying vec3 place;
varying vec3 face;

float crumbled(vec3 at) {
	float high = clamp((at.y - foot) / tall, 0.0, 1.0);
	float lee = clamp(dot(at - middle, wind) * 0.28 + 0.5, 0.0, 1.0);
	return gone * 1.45 - (1.0 - high) * 0.78 - lee * 0.34;
}

void vertex() {
	face = (to_head * vec4(VERTEX, 1.0)).xyz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = smoothstep(-0.16, 0.12, crumbled(place)) * step(0.001, gone);
	vec3 drift = (wind * 0.5 + vec3(0.0, 0.18, 0.0)) * loose * (0.4 + noise3(place * 2.6));
	VERTEX += inverse(mat3(MODEL_MATRIX)) * drift;
}

void fragment() {
	float coarse = noise3(place * 1.7);
	float fine = noise3(place * 6.5);
	float dust = noise3(place * 19.0);
	float left = 0.34 * (coarse * 0.45 + fine * 0.35 + dust * 0.2) + 0.02 - crumbled(place);
	if (gone > 0.001 && left < 0.0) {
		discard;
	}
	float high = (place.y - foot) / tall;
	float ago = burn * 1.5 - high - (coarse - 0.5) * 0.3 - (fine - 0.5) * 0.12;
	float on = step(0.001, burn);
	vec4 own = texture(skin, UV);
	vec4 eye = enma_eye(face, own.a);
	vec3 base = mix(COLOR.rgb, mix(own.rgb, eye.rgb, eye.a), painted);
	vec3 lit = base * mix(0.5, 0.75, painted);
	float char_ = smoothstep(-0.05, 0.05, ago) * on;
	float pale = smoothstep(0.12, 0.42, ago + (dust - 0.5) * 0.12) * on;
	float light = dot(base, vec3(0.34));
	vec3 coal = vec3(0.03, 0.024, 0.026) + base * 0.08;
	vec3 ash = vec3(0.43, 0.4, 0.395) * mix(0.42, 1.2, smoothstep(0.02, 0.26, light)) * mix(0.82, 1.08, fine);
	vec3 burned = mix(coal, ash, pale);
	float front = exp(-pow(ago / 0.042, 2.0)) * on;
	float crack = (1.0 - smoothstep(0.0, 0.045, abs(noise3(place * 4.2) - 0.5))) * char_ * (1.0 - smoothstep(0.3, 0.75, ago));
	float edge = (1.0 - smoothstep(0.0, 0.05, left)) * step(0.001, gone);
	float inside = FRONT_FACING ? 0.0 : 1.0;
	ALBEDO = mix(base, burned, char_) * mix(1.0, 0.4, inside);
	EMISSION = lit * (1.0 - char_) + burned * 0.12 * char_ + mix(vec3(1.0, 0.2, 0.025), vec3(1.0, 0.6, 0.18), front * front) * (front * 1.15 + crack * 1.1 + edge * 1.1) + vec3(0.8, 0.16, 0.03) * inside * char_ * 0.5 * (1.0 - smoothstep(0.5, 0.95, ago));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
}
