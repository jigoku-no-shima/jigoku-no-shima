shader_type spatial;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 head_up = vec3(0.0, 1.0, 0.0);
uniform float cry = 0.0;
uniform float mouth = 0.0;
uniform float wail = 0.0;
uniform float shiver = 0.0;

const vec4 BROW = vec4(0.257, 0.756, 0.28, 0.788);
const vec3 SKIN = vec3(0.871, 0.539, 0.337);
const vec3 INSIDE = vec3(0.13, 0.018, 0.02);
const vec3 TONGUE = vec3(0.55, 0.12, 0.11);
const vec3 LINE = vec3(0.028, 0.012, 0.01);
const vec3 RED = vec3(0.78, 0.24, 0.17);

void vertex() {
	if (UV.x > BROW.x && UV.x < BROW.z && UV.y > BROW.y && UV.y < BROW.w) {
		float inner = 1.0 - (UV.y - BROW.y) / (BROW.w - BROW.y);
		VERTEX += head_up * cry * mix(-0.0045, 0.0055, inner);
	}
	if (UV.x < 0.508 && UV.y > 0.7 && UV.y < 0.752) {
		VERTEX -= NORMAL * 0.005;
	}
}

float spot(vec2 at, vec2 middle, vec2 size) {
	return 1.0 - smoothstep(0.35, 1.0, length((at - middle) / size));
}

void fragment() {
	vec3 color = texture(paint, UV).rgb;
	vec2 at = vec2((UV.x - 0.255) / 2.637, (UV.y + 0.156) / 1.439);
	if (UV.x < 0.508 && UV.y > 0.525 && UV.y < 0.75 && cry + mouth > 0.001) {
		float side = abs(at.x);
		float red = max(spot(vec2(side, at.y), vec2(0.036, 0.516), vec2(0.024, 0.012)), 0.7 * spot(at, vec2(0.0, 0.527), vec2(0.012, 0.009)));
		color = mix(color, color * RED * 1.35, red * cry * 0.6);
		float open = smoothstep(0.0, 0.25, mouth);
		float cover = (1.0 - smoothstep(0.8, 1.0, length((at - vec2(0.0, 0.5065)) / vec2(0.0195, 0.0085)))) * open;
		color = mix(color, SKIN, cover);
		float wide = mix(0.0115, 0.0185, wail) * mix(0.7, 1.0, mouth);
		float tall = 0.0016 + 0.0155 * mouth * mix(0.42, 1.0, wail);
		float x = at.x / wide;
		float wave = 0.00045 * sin(at.x * 620.0 + shiver * 5.0) * mouth;
		float top = 0.5092 - 0.0042 * x * x + wave;
		float bottom = top - tall * sqrt(max(1.0 - x * x, 0.0)) * (1.0 - 0.18 * cos(x * 3.1));
		float soft = fwidth(at.y) + 0.0002;
		float across = 1.0 - smoothstep(1.0 - 0.08, 1.0, abs(x));
		float within = smoothstep(-soft, soft, top - at.y) * smoothstep(-soft, soft, at.y - bottom) * across;
		float rim = smoothstep(-soft, soft, top + 0.001 - at.y) * smoothstep(-soft, soft, at.y - bottom + 0.001) * (1.0 - smoothstep(1.0, 1.1, abs(x)));
		float lump = smoothstep(0.0, soft * 2.0, bottom + tall * 0.42 - 0.002 * x * x - at.y);
		color = mix(color, LINE, rim * open);
		color = mix(color, mix(INSIDE, TONGUE, lump), within * open);
	}
	ALBEDO = color;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
