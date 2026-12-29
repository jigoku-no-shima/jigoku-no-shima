uniform sampler3D lumps : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest;

const int SMOKE_STEPS = 4;

struct Smoke {
	float amount;
	vec3 front;
};

float smoke_lumps(vec3 at) {
	return textureLod(lumps, at, 0.0).r * 0.65 + textureLod(lumps, at.yzx * 2.3 + 0.37, 0.0).r * 0.35;
}

float ray_end(vec2 screen, mat4 unproject) {
	vec4 behind = unproject * vec4(screen * 2.0 - 1.0, textureLod(scene_depth, screen, 0.0).r, 1.0);
	return length(behind.xyz / behind.w);
}

Smoke march(vec3 way, vec3 middle, float radius, float stop, mat3 to_world, vec3 shift, float raggedness) {
	Smoke smoke = Smoke(0.0, vec3(0.0));
	float along = dot(way, middle);
	float inside = along * along - dot(middle, middle) + radius * radius;
	if (inside <= 0.0) {
		return smoke;
	}
	float from = max(along - sqrt(inside), 0.05);
	float pace = (min(along + sqrt(inside), stop) - from) / float(SMOKE_STEPS);
	if (pace <= 0.0) {
		return smoke;
	}
	float seen = 0.0;
	for (int i = 0; i < SMOKE_STEPS; i++) {
		vec3 at = to_world * (way * (from + pace * (float(i) + 0.5)) - middle) / radius;
		float thick = clamp((1.0 - length(at)) * 2.2 - smoke_lumps(at * 0.22 + shift) * raggedness, 0.0, 1.0);
		float share = exp(-smoke.amount * 1.6) * thick;
		smoke.front += at * share;
		seen += share;
		smoke.amount += thick * pace / radius;
	}
	smoke.front /= max(seen, 0.0001);
	return smoke;
}
