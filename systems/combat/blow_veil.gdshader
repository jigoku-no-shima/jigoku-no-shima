shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float strength = 0.0;

void fragment() {
	float far = length((UV - vec2(0.5)) * vec2(1.25, 1.1));
	COLOR = vec4(tint.rgb * 0.12, smoothstep(0.18, 0.78, far) * strength);
}
