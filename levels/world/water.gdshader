shader_type spatial;

render_mode blend_mix, depth_draw_opaque, cull_back;

// ================================
// WATER
// ================================

uniform vec3 water_blue : source_color = vec3(0.05, 0.35, 0.75);
uniform vec3 light_blue : source_color = vec3(0.12, 0.60, 0.90);
uniform vec3 foam_color : source_color = vec3(0.75, 0.95, 1.0);

uniform float water_speed = 0.7;
uniform float water_scale = 5.0;
uniform float current_speed = 0.45;

// ================================
// JELLYFISH
// ================================

uniform vec3 jelly_blue : source_color = vec3(0.25, 0.85, 1.0);
uniform vec3 jelly_pink : source_color = vec3(1.0, 0.35, 0.70);
uniform vec3 jelly_purple : source_color = vec3(0.65, 0.30, 1.0);


float random(vec2 p) {
	return fract(
		sin(dot(p, vec2(12.9898, 78.233))) *
		43758.5453
	);
}


// ================================
// JELLYFISH SHAPE
// ================================

float make_jelly(vec2 p, float size, float pulse) {

	p /= size;

	p.x *= 1.0 + pulse * 0.08;
	p.y *= 1.0 - pulse * 0.05;

	// Bell
	float bell = 1.0 - smoothstep(
		0.22,
		0.28,
		length(vec2(p.x, p.y * 1.4))
	);

	bell *= step(-0.05, p.y);

	// Tentacles
	float t1 = 1.0 - smoothstep(
		0.025,
		0.045,
		abs(p.x + 0.10 + sin(p.y * 18.0) * 0.025)
	);

	float t2 = 1.0 - smoothstep(
		0.025,
		0.045,
		abs(p.x + sin(p.y * 16.0 + 1.5) * 0.025)
	);

	float t3 = 1.0 - smoothstep(
		0.025,
		0.045,
		abs(p.x - 0.10 + sin(p.y * 20.0 + 3.0) * 0.025)
	);

	float tentacle_area =
		step(p.y, 0.0) *
		step(-0.55, p.y);

	float tentacles =
		max(t1, max(t2, t3)) *
		tentacle_area;

	return max(bell, tentacles);
}


void fragment() {

	// ================================
	// MOVING CURRENT
	// ================================

	vec2 current_pos = VERTEX.xz;

	// Push the visual pattern diagonally
	current_pos.x += TIME * current_speed;
	current_pos.y += TIME * current_speed * 0.35;


	// ================================
	// BLOCKY WATER
	// ================================

	vec2 pos =
		floor(current_pos * water_scale) /
		water_scale;

	float wave1 =
		sin(
			(pos.x + pos.y) * 3.0 +
			TIME * water_speed
		);

	float wave2 =
		sin(
			(pos.x - pos.y) * 2.0 -
			TIME * water_speed * 0.6
		);

	float pattern =
		(wave1 + wave2) * 0.25 + 0.5;

	pattern =
		floor(pattern * 4.0) / 4.0;

	vec3 final_color =
		mix(
			water_blue,
			light_blue,
			pattern
		);


	// ================================
	// CURRENT STREAKS
	// ================================

	float current_line =
		sin(
			current_pos.x * 2.0 +
			current_pos.y * 5.0
		);

	current_line =
		smoothstep(
			0.82,
			1.0,
			current_line
		);

	final_color =
		mix(
			final_color,
			light_blue,
			current_line * 0.25
		);


	// ================================
	// JELLYFISH
	// ================================

	vec2 world = VERTEX.xz;

	float cell_size = 5.0;

	vec2 cell =
		floor(world / cell_size);

	vec2 local =
		mod(world, cell_size) -
		cell_size * 0.5;

	float rnd = random(cell);

	float jelly_speed =
		mix(
			0.10,
			0.30,
			random(cell + vec2(3.0))
		);

	local.x += TIME * jelly_speed;

	local.y +=
		sin(
			TIME * 0.5 +
			rnd * 6.28
		) * 0.35;

	local.x =
		mod(
			local.x + cell_size * 0.5,
			cell_size
		) -
		cell_size * 0.5;

	float jelly_size =
		mix(
			0.7,
			1.3,
			random(cell + vec2(7.0))
		);

	float pulse =
		sin(
			TIME * 2.0 +
			rnd * 6.28
		);

	float jelly =
		make_jelly(
			local,
			jelly_size,
			pulse
		);


	vec3 jelly_color;

	if (rnd < 0.33) {
		jelly_color = jelly_blue;
	}
	else if (rnd < 0.66) {
		jelly_color = jelly_pink;
	}
	else {
		jelly_color = jelly_purple;
	}

	final_color =
		mix(
			final_color,
			jelly_color,
			jelly * 0.45
		);


	// ================================
	// RANDOM SPLASH / FOAM PATCHES
	// ================================

	vec2 splash_world =
		VERTEX.xz +
		vec2(
			TIME * 0.35,
			TIME * 0.12
		);

	vec2 splash_cell =
		floor(splash_world / 3.0);

	vec2 splash_local =
		fract(splash_world / 3.0) -
		0.5;

	float splash_random =
		random(splash_cell);

	float splash_distance =
		length(splash_local);

	// Ring shape
	float splash =
		smoothstep(
			0.28,
			0.22,
			splash_distance
		);

	splash -=
		smoothstep(
			0.17,
			0.12,
			splash_distance
		);

	// Only some cells create splashes
	splash *=
		step(0.78, splash_random);

	// Make splash pulse
	float splash_pulse =
		sin(
			TIME * 3.0 +
			splash_random * 10.0
		) * 0.5 + 0.5;

	splash *= splash_pulse;

	final_color =
		mix(
			final_color,
			foam_color,
			splash * 0.75
		);


	// ================================
	// FINAL
	// ================================

	ALBEDO = final_color;

	// Slight glow from jellyfish
	EMISSION =
		jelly_color *
		jelly *
		0.12;

	ROUGHNESS = 0.32;
	SPECULAR = 0.65;

	ALPHA = 0.90;
}