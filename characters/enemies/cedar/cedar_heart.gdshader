shader_type spatial;
render_mode cull_disabled;

uniform vec3 hot : source_color = vec3(1.0, 0.8, 0.36);
uniform vec3 warm : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 ring : source_color = vec3(0.42, 0.09, 0.015);
uniform vec3 bark : source_color = vec3(0.34, 0.19, 0.11);
uniform vec3 leaf : source_color = vec3(0.24, 0.42, 0.11);
uniform float energy = 1.5;
instance uniform float beat = 0.0;

varying vec3 place;

void vertex() {
	place = VERTEX;
	VERTEX *= 1.0 + 0.17 * max(beat, 0.0) * UV.x;
}

float crack(vec2 at, float turn, float wide) {
	vec2 way = vec2(sin(turn), cos(turn));
	float along = dot(at, way);
	float off = abs(dot(at, vec2(way.y, -way.x)) + 0.008 * sin(along * 55.0 + turn * 4.0));
	float left = wide * clamp(1.15 - along * 7.0, 0.0, 1.0);
	return step(0.0, along) * (1.0 - smoothstep(left * 0.45, left + 0.0005, off));
}

void fragment() {
	float glow = max(1.0 + 0.85 * beat, 0.0);
	if (UV.y > 2.5) {
		ALBEDO = leaf;
		EMISSION = leaf * 0.12 * glow;
	} else if (UV.y > 1.0) {
		float away = UV.y - 1.0;
		float grain = 0.7 + 0.3 * sin(atan(place.y, place.x) * 13.0 + 1.5 * sin(place.x * 40.0) + away * 9.0);
		ALBEDO = bark * grain;
		EMISSION = warm * glow * grain * (0.04 + 0.16 * exp(-away * 4.0));
	} else {
		float wave = UV.y + 0.02 * sin(atan(place.x, place.y) * 5.0) + 0.012 * sin(place.x * 60.0);
		float line = smoothstep(0.55, 0.9, sin(wave * 31.0) * 0.5 + 0.5) * smoothstep(0.24, 0.34, wave);
		float core = 1.0 - smoothstep(0.24, 0.42, wave);
		float split = max(crack(place.xy, 0.75, 0.016), max(crack(place.xy, 2.3, 0.013), max(crack(place.xy, 3.6, 0.017), crack(place.xy, 5.2, 0.015))));
		vec3 wood = mix(mix(warm, hot, 0.3), warm, smoothstep(0.3, 0.95, wave)) * mix(0.95, 0.5, wave);
		vec3 color = mix(mix(wood, ring, line * 0.85), hot * 1.5, max(core, split));
		ALBEDO = color * 0.4;
		EMISSION = color * energy * glow;
	}
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
