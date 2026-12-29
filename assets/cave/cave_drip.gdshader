shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

instance uniform float fall : hint_range(1.0, 8.0) = 6.0;
instance uniform float period : hint_range(1.6, 12.0) = 3.4;
instance uniform float ring_size : hint_range(0.1, 1.0) = 0.42;

uniform vec3 water : source_color = vec3(0.62, 0.86, 0.92);
uniform float swell = 0.7;
uniform float ring_time = 0.85;

varying flat float strength;
varying vec2 flat_spot;
varying flat float part;

void vertex() {
	vec3 place = MODEL_MATRIX[3].xyz;
	float clock = mod(TIME + fract(place.x * 0.731 + place.z * 0.417) * period, period);
	float drop_time = sqrt(fall / 4.9);
	float falling = clock - swell;
	float landed = falling - drop_time;
	part = COLOR.a;
	flat_spot = VERTEX.xz;
	strength = 0.0;
	if (part < 0.37) {
		float grow = clamp(clock / swell, 0.0, 1.0);
		float speed = max(falling, 0.0) * 9.8;
		VERTEX *= vec3(1.0, 1.0 + speed * 0.12, 1.0) * grow * step(landed, 0.0);
		VERTEX.y += fall - 4.9 * max(falling, 0.0) * max(falling, 0.0);
		strength = 0.9;
	} else if (part < 0.62) {
		float age = landed / ring_time;
		VERTEX.xz *= ring_size * step(0.0, age) * step(age, 1.0) * 1.0;
		strength = clamp(age, 0.0, 1.0);
	} else {
		float age = max(landed, 0.0);
		vec2 way = normalize(VERTEX.xz + vec2(0.0001));
		VERTEX = (VERTEX - vec3(way.x * 0.012, 0.03, way.y * 0.012)) * step(0.0, landed) + vec3(way.x * age * 0.5, 0.03 + 1.5 * age - 4.9 * age * age, way.y * age * 0.5);
		VERTEX *= step(0.0, landed) * step(age, 0.32);
		strength = 0.8;
	}
}

void fragment() {
	ALBEDO = water * 0.55;
	ALPHA = strength;
	if (part > 0.37 && part < 0.62) {
		float far = length(flat_spot);
		float first = smoothstep(0.1, 0.02, abs(far - strength));
		float second = smoothstep(0.08, 0.02, abs(far - strength * 0.55)) * step(0.15, strength);
		ALPHA = (first + second * 0.6) * (1.0 - strength) * 0.75;
	}
}
