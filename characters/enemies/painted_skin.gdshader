shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bump = 1.5;
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.85;
uniform float wet_look : hint_range(0.0, 1.0) = 0.0;
uniform float run_speed = 0.0;
uniform float glow = 2.2;
uniform float flare_gain = 3.0;
uniform float cut : hint_range(0.0, 1.0) = 0.0;
instance uniform float flare = 0.0;

void fragment() {
	vec4 paint = texture(picture, UV);
	if (paint.a < cut) {
		discard;
	}
	vec2 texel = 1.0 / vec2(textureSize(picture, 0));
	float slope_x = texture(picture, UV + vec2(texel.x, 0.0)).a - texture(picture, UV - vec2(texel.x, 0.0)).a;
	float slope_y = texture(picture, UV + vec2(0.0, texel.y)).a - texture(picture, UV - vec2(0.0, texel.y)).a;
	NORMAL_MAP = normalize(vec3(-slope_x * bump, slope_y * bump, 1.0)) * 0.5 + 0.5;

	float wet = COLOR.r * wet_look;
	float film = smoothstep(0.35, 0.75, noise2(UV2 * vec2(38.0, 13.0) + vec2(0.0, TIME * run_speed * 13.0))) * wet;
	ALBEDO = paint.rgb * mix(1.0, 0.82, film);
	ROUGHNESS = mix(dry_roughness, 0.18, clamp(wet * 0.45 + film * 0.6, 0.0, 1.0));
	SPECULAR = mix(0.2, 0.55, wet);
	EMISSION = paint.rgb * clamp((paint.r - paint.b) * 1.6, 0.0, 1.0) * COLOR.g * glow * (1.0 + flare * flare_gain);
}
