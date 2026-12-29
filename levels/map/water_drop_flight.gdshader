shader_type particles;

uniform float fall = 8.0;
uniform float stretch = 0.42;

void start() {
	CUSTOM.x = length(TRANSFORM[0].xyz);
	CUSTOM.y = 0.0;
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	if (CUSTOM.y >= 1.0) {
		ACTIVE = false;
	}
	VELOCITY.y -= fall * DELTA;
	float size = CUSTOM.x * smoothstep(1.0, 0.6, CUSTOM.y);
	vec3 along = normalize(VELOCITY + vec3(0.001, 0.0, 0.0));
	vec3 side = normalize(cross(along, vec3(0.31, 0.2, 0.93)));
	TRANSFORM[0].xyz = side * size;
	TRANSFORM[1].xyz = along * size * (1.0 + length(VELOCITY) * stretch);
	TRANSFORM[2].xyz = cross(side, along) * size;
}
