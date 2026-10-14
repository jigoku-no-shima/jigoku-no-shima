shader_type spatial;

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float min_height = -2.5;   
uniform float max_height = 11.0;   
uniform sampler2D noise_tex : filter_linear, repeat_enable;  
uniform float noise_scale = 0.08;
uniform float noise_strength = 0.3;  

uniform vec4 edge_color : source_color = vec4(1.0, 0.35, 0.05, 1.0);
uniform float edge_width = 0.05;
uniform float edge_glow = 6.0;

uniform vec4 sand_color : source_color = vec4(0.62, 0.55, 0.40, 1.0);
uniform vec4 grass_color : source_color = vec4(0.20, 0.30, 0.16, 1.0);
uniform vec4 rock_color : source_color = vec4(0.22, 0.19, 0.19, 1.0);
uniform float sand_line = 0.5;       

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	float h = clamp((local_pos.y - min_height) / (max_height - min_height), 0.0, 1.0);
	float n = texture(noise_tex, local_pos.xz * noise_scale).r;
	float t = mix(h, n, noise_strength);

	float p = progress * (1.0 + edge_width);
	if (t >= p) {
		discard;
	}
	float edge = 1.0 - smoothstep(0.0, edge_width, p - t);

	float slope = 1.0 - clamp(local_normal.y, 0.0, 1.0);
	vec3 col = mix(sand_color.rgb, grass_color.rgb, smoothstep(sand_line - 0.3, sand_line + 0.3, local_pos.y));
	col = mix(col, rock_color.rgb, smoothstep(0.3, 0.55, slope));
	col = mix(col, rock_color.rgb, smoothstep(0.7, 0.9, h));

	ALBEDO = col;
	ROUGHNESS = 0.95;
	EMISSION = edge_color.rgb * edge * edge_glow;
}