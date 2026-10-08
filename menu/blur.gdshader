shader_type canvas_item;

// Blur, darken, then fade color of what's drawn behind this rect
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur : hint_range(0.0, 6.0) = 3.0;
uniform float brightness : hint_range(0.0, 1.0) = 0.4;
uniform float saturation : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	// Mip levels alone look blocky, so average a 3x3 tent around each pixel
	vec2 texel = SCREEN_PIXEL_SIZE * exp2(blur);
	vec3 sum = vec3(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			float weight = float((2 - abs(x)) * (2 - abs(y)));
			sum += textureLod(screen_texture, SCREEN_UV + vec2(float(x), float(y)) * texel, blur).rgb * weight;
		}
	}
	vec3 color = sum / 16.0;
	float grey = dot(color, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(grey), color, saturation) * brightness, 1.0);
}
