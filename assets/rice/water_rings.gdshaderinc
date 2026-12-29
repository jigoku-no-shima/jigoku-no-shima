uniform vec4 ripples[12];
uniform vec4 splash = vec4(0.0);

vec3 rings_at(vec2 at, float tear) {
	vec2 slope = vec2(0.0);
	float white = 0.0;
	for (int i = 0; i < 12; i++) {
		if (ripples[i].w > 0.0) {
			vec2 way = at - ripples[i].xy;
			float gap = length(way);
			float off = gap - ripples[i].z;
			float band = exp(-off * off * 90.0) * ripples[i].w;
			slope += way / (gap + 0.02) * sin(off * 24.0) * band * 0.5;
			white = max(white, smoothstep(0.07 * ripples[i].w + 0.02, 0.01, abs(off + (tear - 0.5) * 0.1)) * smoothstep(0.3, 0.6, tear + ripples[i].w * 0.3) * ripples[i].w * 0.55);
		}
	}
	if (splash.w > 0.0) {
		vec2 way = at - splash.xy;
		float gap = length(way) + (tear - 0.5) * 0.35;
		float off = gap - splash.z;
		slope += way / (gap + 0.05) * sin(off * 11.0) * exp(-off * off * 14.0) * splash.w * 0.7;
		float body = smoothstep(splash.z + 0.12, splash.z - 0.05, gap) * smoothstep(splash.z * 0.35, splash.z * 0.85, gap + splash.w * splash.z * 0.8);
		white = max(white, body * smoothstep(1.0 - splash.w * 0.9, 1.1 - splash.w * 0.9, tear + 0.3));
	}
	return vec3(slope, white);
}
