shader_type fog;

uniform sampler3D noise_tex : repeat_enable;   
uniform float coverage : hint_range(0.0, 1.0) = 0.0;
uniform float density : hint_range(0.0, 8.0) = 0.6;
uniform float noise_scale = 0.04;              
uniform vec3 wind = vec3(0.02, 0.004, 0.01);   
uniform vec4 cloud_color : source_color = vec4(0.75, 0.72, 0.75, 1.0);
uniform vec4 glow_color : source_color = vec4(0.35, 0.03, 0.02, 1.0); 
uniform float glow_strength = 0.15;

void fog() {
	vec3 p = WORLD_POSITION * noise_scale + wind * TIME;
	float n = texture(noise_tex, p).r;

	float t = 1.0 - coverage;
	float cloud = smoothstep(t, t + 0.2, n);

	vec3 e = abs(UVW * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.6, 1.0, max(e.x, max(e.y, e.z)));

	DENSITY = cloud * edge * density;
	ALBEDO = cloud_color.rgb;
	EMISSION = glow_color.rgb * glow_strength * cloud;
}