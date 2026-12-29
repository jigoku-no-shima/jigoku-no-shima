uniform mat4 to_head = mat4(1.0);
uniform vec2 eye_open = vec2(1.0);

const vec2 EYE_MIDDLE = vec2(0.0525, 2.663);
const vec2 EYE_HALF = vec2(0.0255, 0.013);
const vec2 EYE_TILT = vec2(0.921, 0.3894);
const float IRIS = 0.0105;
const vec3 EYE_INK = vec3(0.007, 0.003, 0.0044);
const vec3 EYE_BALL = vec3(1.0, 0.617, 0.174);
const vec3 EYE_AMBER = vec3(1.0, 0.434, 0.0212);
const vec3 EYE_DEEP = vec3(0.552, 0.0887, 0.0044);

vec4 enma_eye(vec3 at, float cover) {
	float allowed = clamp((1.0 - cover) * 2.5, 0.0, 1.0) * step(0.0, at.z);
	float open = at.x > 0.0 ? eye_open.x : eye_open.y;
	vec2 off = vec2(abs(at.x), at.y) - EYE_MIDDLE;
	vec2 eye = vec2(dot(off, EYE_TILT), off.y * EYE_TILT.x - off.x * EYE_TILT.y) / EYE_HALF;
	float soft = clamp(length(fwidth(at.xy)) * 0.7 / EYE_HALF.y, 0.02, 0.5);
	float wide = abs(eye.x);
	float around = wide / 1.2;
	vec2 bend = max(1.0 - pow(vec2(wide, around), vec2(4.0)), 0.0);
	vec2 bowl = pow(max(1.0 - vec2(wide * wide, around * around), 0.0), vec2(0.7));
	vec2 meet = -0.55 * bowl;
	float lifted = min(open, 1.0);
	float below = smoothstep(0.0, 0.5, open);
	vec2 upper = mix(meet, 0.34 * bend, lifted) + 0.6 * max(open - 1.0, 0.0) * bend;
	vec2 lower = mix(meet, -bowl, below);
	float inside = smoothstep(-soft, soft, upper.x - eye.y) * smoothstep(-soft, soft, eye.y - lower.x) * smoothstep(0.02, 0.14, open) * (1.0 - smoothstep(0.94, 1.0, wide));
	float line = smoothstep(-soft, soft, upper.y + mix(0.36, 0.62, lifted) * bend.y - eye.y) * smoothstep(-soft, soft, eye.y - lower.y + 0.1) * step(around, 1.0);
	float ring = length((eye + vec2(0.14, 0.22)) * EYE_HALF) / IRIS;
	float rim = soft * EYE_HALF.y / IRIS;
	vec3 color = mix(EYE_BALL, EYE_INK, 0.75 * (1.0 - smoothstep(1.13 - rim, 1.13 + rim, ring)));
	color = mix(color, mix(EYE_AMBER, EYE_DEEP, smoothstep(-0.5, 0.5, eye.y)), 1.0 - smoothstep(0.94 - rim, 0.94 + rim, ring));
	color = mix(color, EYE_INK, 1.0 - smoothstep(0.42 - rim, 0.42 + rim, ring));
	color *= 1.0 - 0.7 * smoothstep(upper.x - 0.4, upper.x - 0.12, eye.y);
	return vec4(mix(EYE_INK, color, inside), max(line, inside) * allowed);
}
