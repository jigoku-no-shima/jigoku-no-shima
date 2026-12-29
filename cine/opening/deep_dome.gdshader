shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float clock = 0.0;
uniform float light = 1.0;
uniform float brightness = 1.0;
uniform float blue = 0.0;
uniform vec3 over : source_color = vec3(0.07, 0.24, 0.34);
uniform vec3 middle : source_color = vec3(0.012, 0.055, 0.115);
uniform vec3 under : source_color = vec3(0.002, 0.008, 0.022);
uniform vec3 rising : source_color = vec3(0.015, 0.16, 0.38);

varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.0000001;
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 color = mix(under, middle, smoothstep(-0.7, 0.1, d.y));
	float glow = pow(clamp(d.y * 0.5 + 0.5, 0.0, 1.0), 4.0) * light;
	color = mix(color, over, glow);
	vec2 around = normalize(d.xz + vec2(0.0001));
	float ray = noise(around * 5.0 + clock * 0.16) * noise(around * 12.0 + vec2(9.0, -clock * 0.21));
	color += over * smoothstep(0.2, 0.62, ray) * smoothstep(0.0, 0.75, d.y) * light * 0.9;
	float mist = noise(d.xy * 3.0 + vec2(0.0, clock * 0.05)) * 0.6 + noise(d.zy * 6.0 - vec2(0.0, clock * 0.08)) * 0.4;
	color *= 0.82 + 0.36 * floor(mist * 5.0 + 0.5) / 5.0;
	color += rising * blue * pow(clamp(-d.y * 0.5 + 0.5, 0.0, 1.0), 2.2);
	ALBEDO = color * brightness;
}
