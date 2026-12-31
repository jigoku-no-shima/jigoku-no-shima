shader_type canvas_item;

uniform float bright = 1.5;
uniform float shown = 0.38;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float light = dot(picture.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(min(0.22 + light * bright, 1.0)), picture.a * shown);
}
