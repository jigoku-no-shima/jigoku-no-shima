instance uniform vec4 shove = vec4(0.0);

vec3 shoved(vec3 spot, mat4 model, float slack, float rise) {
	if (shove.w == 0.0 || slack <= 0.0) {
		return vec3(0.0);
	}
	float gap = distance((model * vec4(spot, 1.0)).xz, shove.xz);
	float far = shove.w * slack * (1.0 - smoothstep(0.3, 0.95, gap));
	return vec3(0.0, rise * (slack - sqrt(max(slack * slack - far * far, 0.0))), far);
}
