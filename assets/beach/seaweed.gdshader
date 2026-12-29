shader_type spatial;
render_mode cull_disabled;

uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.19, 0.25, 0.08);
uniform vec3 light : source_color = vec3(0.4, 0.49, 0.17);
uniform vec3 dry : source_color = vec3(0.62, 0.47, 0.2);

void fragment() {
	float across = abs(UV.x);
	float broad = texture(blots, vec2(UV.x * 0.12, UV.y * 0.9) + UV2.x * 7.0).r;
	vec3 paint = mix(dark, light, clamp(0.3 + (broad - 0.5) * 0.9, 0.0, 1.0));
	paint = mix(paint, light * 1.3, smoothstep(0.55, 0.85, across) * 0.75);
	paint = mix(paint, dry, smoothstep(0.86, 0.97, UV2.y + (broad - 0.5) * 0.08));
	ALBEDO = paint * mix(0.88, 1.12, UV2.x);
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
}
