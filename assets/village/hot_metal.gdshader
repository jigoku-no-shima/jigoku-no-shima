shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float scale : hint_range(0.0, 1.0) = 1.0;
uniform float from = 0.0;
uniform float to = 0.5;
uniform vec3 crust : source_color = vec3(0.075, 0.062, 0.062);
uniform vec3 low : source_color = vec3(0.55, 0.05, 0.02);
uniform vec3 mid : source_color = vec3(1.0, 0.27, 0.04);
uniform vec3 high : source_color = vec3(1.0, 0.66, 0.22);

varying float along;
varying float across;

void vertex() {
	along = clamp((VERTEX.y - from) / (to - from), 0.0, 1.0);
	across = VERTEX.x;
}

void fragment() {
	float blade = smoothstep(0.0, 0.06, along);
	float wave = 0.035 * sin(across * 90.0 + along * 21.0) + 0.02 * sin(along * 57.0);
	float hot = heat * mix(0.35, 1.0, smoothstep(0.02, 0.5, along + wave)) * mix(1.0, 0.86, smoothstep(0.85, 1.0, along));
	vec3 glow = mix(low, mid, smoothstep(0.3, 0.62, hot));
	glow = mix(glow, high, smoothstep(0.66, 0.98, hot));
	float lit = smoothstep(0.1, 0.34, hot);
	ALBEDO = crust * (1.0 - 0.7 * lit);
	EMISSION = glow * lit * mix(0.7, 1.7, hot);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	ALPHA = blade * max(scale * 0.86, lit);
}
