shader_type spatial;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.22, 1.2, 1.18);
uniform float glow_energy = 1.6;
uniform vec3 dry_light : source_color = vec3(0.72, 0.42, 0.17);
uniform vec3 dry_dark : source_color = vec3(0.2, 0.1, 0.05);
instance uniform float wither : hint_range(0.0, 1.0) = 0.0;
instance uniform float heart = 1.0;
instance uniform float vein = 0.0;
instance uniform float vein_height = 0.0;

varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 bark = texture(paint, UV).rgb;
	vec3 broad = textureLod(paint, UV, 4.0).rgb;
	float green = smoothstep(0.0, 0.2, (broad.g - max(broad.r * 0.94, broad.b)) / max(broad.g, 0.01));
	float light = clamp(dot(bark, vec3(0.3, 0.6, 0.1)) * 7.0, 0.0, 1.0);
	float share = smoothstep(0.0, 0.35, wither * 1.35 - (1.0 - clamp(dot(broad, vec3(2.1, 4.2, 0.7)), 0.0, 1.0)) * 0.35);
	ALBEDO = mix(bark, mix(dry_dark, dry_light, light), green * share) * tint;
	vec3 lit = texture(glow, UV).rgb;
	float crack = smoothstep(0.12, 0.4, lit.r - lit.b);
	EMISSION = lit * glow_energy * mix(1.0, heart, crack);
	if (vein > 0.0) {
		float groove = 1.0 - smoothstep(0.04, 0.2, dot(bark, vec3(0.3, 0.6, 0.1)) / max(dot(broad, vec3(0.3, 0.6, 0.1)), 0.02) * 0.17);
		float below = vein_height - height;
		float reach = smoothstep(-0.35, 0.0, below) * exp(-max(below, 0.0) * 0.75);
		EMISSION += vec3(1.0, 0.46, 0.1) * (0.04 + 0.95 * groove) * reach * vein;
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
