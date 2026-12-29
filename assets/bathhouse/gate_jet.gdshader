shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.13, 0.22, 0.2);
uniform vec3 foam : source_color = vec3(0.52, 0.6, 0.58);
instance uniform float power : hint_range(0.0, 1.0) = 0.0;
instance uniform float layer = 0.0;

varying float along;
varying float side;

void vertex() {
	along = UV.y;
	side = UV.x * 2.0 - 1.0;
	float strong = power * (1.0 - layer * 0.35);
	float toss = textureLod(sea_noise, vec2(UV.x * 0.6 + layer * 0.37, along * 0.25 - TIME * 0.9), 0.0).g - 0.5;
	float gush = textureLod(sea_noise, vec2(layer * 0.5, TIME * 0.6), 0.0).g;
	float reach = mix(0.9, 3.9, strong) * (0.85 + 0.35 * gush) * (1.0 + toss * 0.5);
	float top = mix(0.14, 0.95, strong) - side * side * 0.28 * strong;
	VERTEX.x = side * (0.98 + 0.7 * along * along * strong);
	VERTEX.y = mix(top, -0.16, along * along) + 0.55 * strong * along * (1.0 - along) + toss * 0.6 * strong * along;
	VERTEX.z = along * reach - 0.05;
	NORMAL = normalize(vec3(side * 0.4 + toss, 1.0, 0.7 * along + toss));
}

void fragment() {
	float thread = texture(sea_noise, vec2(side * 1.25 + layer * 0.41, along * 0.36 - TIME * 1.1)).g;
	float tear = texture(sea_noise, vec2(side * 1.6 - layer * 0.23, along * 0.95 - TIME * 1.9)).r;
	float fray = smoothstep(1.0, 0.72, abs(side) + (thread - 0.5) * 0.35) * smoothstep(1.0, 0.75, along + (tear - 0.6) * 0.4);
	float holes = smoothstep(0.05, 0.65, tear + 0.35 - along * 0.65 + (1.0 - layer) * 0.1);
	float white = smoothstep(0.42, 1.05, thread * 0.62 + tear * 0.2 + along * 0.38);
	ALPHA = fray * mix(0.6, 0.92, white) * holes * smoothstep(0.0, 0.08, power);
	ALBEDO = mix(deep, foam, white) * mix(0.85, 1.0, thread);
	ROUGHNESS = 0.7;
	SPECULAR = 0.4;
	BACKLIGHT = vec3(0.25, 0.32, 0.3);
}
