shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
instance uniform float age : hint_range(0.0, 1.0) = 0.0;
instance uniform float power = 1.0;
instance uniform float turn = 0.0;

varying float up;
varying float around;

void vertex() {
	vec2 way = normalize(VERTEX.xz);
	up = VERTEX.y + 0.5;
	around = atan(way.y, way.x);
	float open = 1.0 - (1.0 - age) * (1.0 - age);
	float spikes = 0.62 + 0.24 * sin(around * 7.0 + turn) + 0.2 * sin(around * 12.0 - turn * 1.7);
	float tall = sin(PI * pow(age, 0.65)) * power * 0.9 * spikes;
	float wide = (mix(0.22, 0.74, open) + up * up * mix(0.05, 0.42, open)) * power;
	VERTEX = vec3(way.x * wide, up * tall - 0.06, way.y * wide);
	NORMAL = normalize(vec3(way.x, 0.7, way.y));
}

void fragment() {
	float tear = texture(sea_noise, vec2(around / TAU * 2.0, up * 0.22 + age * 0.12 + turn)).g;
	float gone = mix(-0.25, 1.05, age) * mix(0.72, 1.0, up);
	ALPHA = smoothstep(0.0, 0.07, tear - gone) * mix(0.95, 0.8, up);
	ALBEDO = foam_color * mix(vec3(0.7, 0.86, 0.93), vec3(1.0), smoothstep(0.2, 0.6, up + tear * 0.3));
	ROUGHNESS = 0.9;
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 plain = vec3(dot(LIGHT_COLOR, vec3(0.3, 0.55, 0.15)));
	DIFFUSE_LIGHT += (facing * 0.6 + 0.4) * ATTENUATION * mix(plain, LIGHT_COLOR, 0.6) / PI;
}
