shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 foam : source_color = vec3(0.66, 0.74, 0.71);
uniform float pace = 0.8;

void fragment() {
	vec2 at = vec2(UV.x * 2.0 - 1.0, UV.y);
	vec2 flow = vec2(at.x * 0.45, at.y * 0.8 - TIME * pace);
	float broad = texture(sea_noise, flow * 0.42).g;
	float fine = texture(sea_noise, flow * 1.1 + 0.3).g;
	float ragged = (broad - 0.5) * 0.3 + (fine - 0.5) * 0.18;
	float down = smoothstep(0.16, 1.0, at.y);
	float open = 0.3 + 0.36 * down;
	float wide = mix(0.07, 0.15, down);
	float arms = smoothstep(wide, wide * 0.25, abs(abs(at.x + ragged * 0.4) - open)) * step(0.14, at.y);
	float bow = smoothstep(0.06, 0.01, abs(length((at - vec2(0.0, 0.17)) * vec2(0.42, 1.0)) - 0.1 + ragged * 0.12)) * smoothstep(0.22, 0.1, at.y);
	float churn = smoothstep(open, open * 0.3, abs(at.x)) * smoothstep(0.16, 0.24, at.y) * smoothstep(0.6, 0.25, at.y) * 0.5;
	float thick = max(max(arms, bow), churn);
	float white = smoothstep(0.56, 0.8, fine * 0.65 + broad * 0.35 + thick * 0.24 - down * 0.12) * smoothstep(0.05, 0.5, thick);
	ALPHA = white * smoothstep(1.0, 0.45, at.y) * smoothstep(1.0, 0.75, abs(at.x)) * smoothstep(0.0, 0.05, at.y) * 0.6;
	ALBEDO = foam * mix(0.82, 1.0, fine);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
