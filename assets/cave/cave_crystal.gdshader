shader_type spatial;

uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.1, 0.05, 0.24);
uniform vec3 body : source_color = vec3(0.4, 0.22, 0.85);
uniform vec3 bright : source_color = vec3(0.78, 0.66, 1.0);
uniform float shine = 1.0;

varying vec3 spot;
varying vec3 eye;
varying vec3 side;
varying flat vec4 axis;
varying flat vec4 root;
varying flat float tone;

void vertex() {
	spot = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	side = NORMAL;
	axis = CUSTOM0;
	root = CUSTOM1;
	tone = UV.y;
}

void fragment() {
	vec3 up = normalize(axis.xyz);
	vec3 u = normalize(cross(up, abs(up.z) < 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0)));
	vec3 v = cross(up, u);
	float chance = axis.w * 6.283;
	float size = root.w;
	vec3 facet = normalize(side);
	vec3 look = normalize(spot - eye);
	vec3 ray = refract(look, facet, 0.66);
	vec3 from = (spot - root.xyz) / size;
	vec3 at = vec3(dot(from, u), dot(from, v), dot(from, up));
	vec3 go = vec3(dot(ray, u), dot(ray, v), dot(ray, up));
	float flat_go = max(dot(go.xy, go.xy), 0.02);
	float mid = -dot(at.xy, go.xy) / flat_go;
	float reach = sqrt(max(0.86 - dot(at.xy, at.xy) + mid * mid * flat_go, 0.02) / flat_go);
	float far = clamp(mid + reach, 0.15, 5.0);
	mid = clamp(mid, 0.0, far);
	vec3 near_axis = at + go * mid;
	vec3 back = at + go * far;
	float rise = UV.x;
	float middle = rise + go.z * mid * size * (rise / max(at.z * size, 0.02));

	float core = 1.0 - smoothstep(0.0, 0.85, length(near_axis.xy));
	float gather = 0.25 + 0.95 * exp(-pow((middle - 0.24) / 0.3, 2.0)) + 0.4 * smoothstep(0.55, 1.0, middle);

	vec2 slip = vec2(axis.w * 7.3, axis.w * 3.1);
	vec3 one = at + go * far * 0.3;
	vec3 two = at + go * far * 0.65;
	vec3 mist = texture(paint, vec2(one.x + one.y * 0.6, one.z * 0.55) * 0.2 + slip).rgb;
	vec3 mist_deep = texture(paint, vec2(two.y - two.x * 0.5, two.z * 0.5) * 0.16 + slip.yx).rgb;
	float cloud = mist.r * 0.55 + mist_deep.r * 0.6;
	float crack = mist.g * 0.55 + mist_deep.g * 0.35;

	float veil = 0.0;
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		float turn = chance + n * 2.3;
		vec3 plane = normalize(vec3(cos(turn), sin(turn), 0.75 + 0.5 * sin(turn * 3.0)));
		float height = (0.18 + 0.27 * n + 0.12 * sin(chance * 5.0 + n)) * at.z / max(rise, 0.03);
		float slope = dot(plane, go);
		float hit = dot(plane, vec3(0.0, 0.0, height) - at) / (abs(slope) < 0.05 ? 0.05 : slope);
		vec3 where = at + go * hit;
		float inside = step(0.0, hit) * step(hit, far);
		float torn = texture(paint, where.xy * 0.23 + slip + n * 0.31).r;
		veil += inside * smoothstep(0.42, 0.62, torn) * (0.35 + 0.65 * torn) * (1.0 - 0.6 * smoothstep(0.4, 1.0, length(where.xy)));
	}

	float around = fract((atan(back.y, back.x) + chance) / 1.0472);
	float ridge = 1.0 - smoothstep(0.02, 0.09, min(around, 1.0 - around));
	float back_tone = fract(sin(floor((atan(back.y, back.x) + chance) / 1.0472) * 2.4 + chance) * 4.7);

	float edge = UV2.x / size;
	float soft = fwidth(edge);
	float rim = max(UV2.y, 1.0 - smoothstep(0.015, 0.06 + soft, edge + (mist.r - 0.5) * 0.05));
	rim *= mix(1.0, 0.45, smoothstep(0.03, 0.15, soft));
	float gaze = pow(1.0 - clamp(-dot(look, facet), 0.0, 1.0), 3.0);
	float root_dark = smoothstep(0.02, 0.22, rise);

	float light = core * gather * (0.12 + 1.0 * cloud) + 0.1 * cloud + 0.16 * back_tone * gather;
	light *= mix(0.72, 1.2, tone);
	vec3 glow = mix(deep, body, smoothstep(0.12, 0.75, light)) * (0.16 + 1.0 * light);
	glow = mix(glow, bright * 1.1, clamp(pow(light * 0.85, 3.4), 0.0, 0.75));
	glow += body * veil * 0.26 * (0.4 + gather) + bright * crack * 0.22 * (0.3 + gather);
	glow += mix(body, bright, 0.4) * ridge * 0.12 * (0.4 + gather);
	glow += mix(body, bright, 0.65) * (rim * 0.22 + gaze * 0.14);
	glow *= mix(0.22, 1.0, root_dark);

	float frost = clamp(smoothstep(0.55, 0.8, mist.r) * 0.35 + (1.0 - root_dark) * 0.7 + rim * 0.25, 0.0, 1.0);
	ALBEDO = mix(deep * 0.5, mix(body, bright, 0.3) * 0.16, frost);
	ROUGHNESS = mix(0.2, 0.62, frost);
	SPECULAR = 0.65;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(u * (mist.r - 0.5) + v * (cloud - 0.55), 0.0)).xyz * 0.1);
	EMISSION = glow * shine;
}
