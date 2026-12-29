float paper_fibre(vec2 weave) {
	return noise2(weave * vec2(16.0, 90.0)) * 0.5 + noise2(weave * vec2(70.0, 20.0)) * 0.5;
}

vec3 paper_paint(vec2 weave, float fibre, float rim, float rule) {
	float stain = noise2(weave * vec2(3.1, 2.3) + 7.0);
	vec3 paper = vec3(0.66, 0.56, 0.38) * mix(0.9, 1.06, fibre) * mix(vec3(0.88, 0.80, 0.68), vec3(1.04), smoothstep(0.25, 0.6, stain));
	float border = smoothstep(0.012, 0.016, rim) * (1.0 - smoothstep(0.022, 0.026, rim));
	return mix(paper, vec3(0.42, 0.13, 0.08), max(border * 0.8, rule * 0.35));
}

float paper_rule(float u, float pitch) {
	return 1.0 - smoothstep(0.003, 0.006, abs(fract(u) - 0.5 - sign(fract(u) - 0.5) * 0.5) * pitch);
}

vec3 paper_cut(float fibre, float across) {
	return vec3(0.74, 0.64, 0.45) * mix(0.8, 1.1, fibre) * mix(1.0, 0.4, smoothstep(0.55, 1.0, abs(across * 2.0 - 1.0)));
}

vec3 paper_ink(float dry, float fibre) {
	return mix(vec3(0.045, 0.036, 0.04), vec3(0.085, 0.068, 0.062), dry * smoothstep(0.35, 0.8, fibre));
}
