shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec3 dark : source_color = vec3(0.1, 0.03, 0.012);
uniform vec3 lit : source_color = vec3(0.8, 0.24, 0.05);
instance uniform float beat = 0.0;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float away = length(place.xy) * 2.0;
	float turn = atan(place.x, place.y);
	float fold = 0.5 + 0.5 * sin(turn * 17.0 + 2.0 * sin(turn * 5.0) + away * 3.0);
	ALBEDO = mix(dark, lit, (1.0 - smoothstep(0.1, 1.0, away)) * mix(0.35, 1.0, fold) * clamp(0.35 + 0.5 * beat, 0.0, 1.2));
}
