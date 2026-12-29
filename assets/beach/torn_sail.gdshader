shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/wind.gdshaderinc"

uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.68, 0.6, 0.46);
uniform vec3 stripe : source_color = vec3(0.42, 0.13, 0.2);
uniform vec3 dirt : source_color = vec3(0.42, 0.34, 0.24);
uniform vec2 band = vec2(0.4, 0.56);
uniform vec4 patch = vec4(0.7, 0.24, 0.22, 0.2);
uniform bool hang = false;

void vertex() {
	float force = wind_force(MODEL_MATRIX[3].xz, TIME);
	if (hang) {
		float wave = sin(TIME * 2.6 - UV.y * 3.0 + UV.x * 2.0) + 0.4 * sin(TIME * 5.3 - UV.y * 6.0 + UV.x * 7.0);
		VERTEX += NORMAL * UV2.x * force * (0.1 + 0.12 * wave);
	} else {
		float wave = sin(TIME * 4.2 - VERTEX.x * 3.5 - abs(VERTEX.z) * 5.0) + 0.5 * sin(TIME * 6.7 + VERTEX.x * 5.0);
		VERTEX.y += UV2.x * force * (0.09 + 0.08 * wave);
	}
}

void fragment() {
	float broad = texture(blots, UV * 0.55).r;
	float brush = texture(blots, UV * vec2(2.6, 0.7) + 0.37).r;
	float ragged = (brush - 0.5) * 0.05;
	float edge = 0.012 + fwidth(UV.y);
	float inside = smoothstep(band.x, band.x + edge, UV.y + ragged) * (1.0 - smoothstep(band.y, band.y + edge, UV.y + ragged));
	vec3 paint = mix(tint, stripe, inside * mix(0.75, 1.0, broad));
	vec2 off = abs(UV - patch.xy) - patch.zw * 0.5;
	float out_of = max(off.x, off.y);
	paint = mix(paint, mix(tint, dirt, 0.75), 1.0 - smoothstep(-0.004, 0.004, out_of));
	paint *= 1.0 - 0.45 * (1.0 - smoothstep(0.004, 0.012, abs(out_of + 0.012)));
	paint = mix(paint, dirt * 0.8, (1.0 - smoothstep(0.0, 0.16, UV2.y + (broad - 0.5) * 0.12)) * 0.7);
	paint *= mix(0.72, 1.18, smoothstep(0.2, 0.8, broad)) * mix(0.9, 1.08, brush);
	ALBEDO = paint * mix(vec3(1.0), texture(weave, UV / 0.7).rgb * 4.0, 0.35);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
