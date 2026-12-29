shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bump = 1.8;
uniform vec4 ember : source_color = vec4(1.0, 0.36, 0.07, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.75, 0.3, 1.0);
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float glow = 0.5;
uniform float warning_glow = 5.0;
uniform float eye_glow = 2.5;
instance uniform float flare = 0.0;

void fragment() {
	vec4 paint = texture(picture, UV);
	vec2 texel = 1.0 / vec2(textureSize(picture, 0));
	float slope_x = texture(picture, UV + vec2(texel.x, 0.0)).a - texture(picture, UV - vec2(texel.x, 0.0)).a;
	float slope_y = texture(picture, UV + vec2(0.0, texel.y)).a - texture(picture, UV - vec2(0.0, texel.y)).a;
	NORMAL_MAP = normalize(vec3(-slope_x * bump, slope_y * bump, 1.0)) * 0.5 + 0.5;
	float beat = 0.8 + 0.2 * sin(TIME * 2.4 + MODEL_MATRIX[3].x * 3.0);
	float lit = max(flare, 0.0);
	float alive = 1.0 + min(flare, 0.0);
	float veins = abs(layered_noise(UV2 * 13.0) - 0.5);
	float skin = smoothstep(0.012, 0.05, veins);
	float coals = 0.45 + 1.1 * noise2(UV2 * 17.0 + vec2(0.0, -TIME * 0.8));
	float power = (glow * beat + warning_glow * lit * lit) * alive;
	float mask = COLOR.a * COLOR.a;
	float shine = mask * power * coals * mix(1.0, 0.45 + 0.55 * skin, step(0.02, COLOR.a) * step(COLOR.a, 0.99));
	float eye = step(0.99, COLOR.a);
	shine *= 1.0 - eye;
	ALBEDO = paint.rgb * mix(1.0, 0.55 + 0.45 * skin, step(0.05, COLOR.a));
	ROUGHNESS = mix(dry_roughness, 0.2, COLOR.r);
	EMISSION = mix(ember.rgb, core.rgb, clamp(shine * 0.3, 0.0, 1.0)) * shine + paint.rgb * eye * eye_glow * alive * (1.0 + lit * 2.0);
}
