uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform float moss_level = -9.0;
uniform float moss_climb = 0.0;
uniform vec3 moss_dark : source_color = vec3(0.1, 0.21, 0.07);
uniform vec3 moss_light : source_color = vec3(0.3, 0.47, 0.17);

vec3 mossy(vec3 paint, vec3 place, float up, float high, float brush) {
	if (moss_level < -5.0) {
		return paint;
	}
	float blot = texture(blots, place.xz * 0.21 + place.y * vec2(0.13, 0.17)).r;
	float fine = texture(blots, place.xz * 0.9 + place.y * vec2(0.6, 0.75)).r;
	float cover = up + moss_level + (high - 0.5) * moss_climb + (blot - 0.5) * 1.5 + (fine - 0.5) * 0.7;
	vec3 green = mix(moss_dark, moss_light, clamp((brush + fine - 1.0) * 1.1 + 0.4 + up * 0.15, 0.0, 1.0));
	paint = mix(paint, paint * vec3(0.62, 0.72, 0.5), smoothstep(-0.35, 0.0, cover));
	return mix(paint, green, smoothstep(-0.05, 0.16, cover));
}
