uniform vec3 sun_way = vec3(0.0, 0.7, 0.7);
uniform vec3 moon_way = vec3(0.0, -0.7, -0.7);
uniform vec3 air_top = vec3(0.1, 0.25, 0.6);
uniform vec3 air_low = vec3(0.5, 0.7, 0.85);
uniform vec3 air_glow = vec3(0.0);
uniform vec3 air_across = vec3(0.0);
uniform vec3 sun_look = vec3(1.0);
uniform vec3 moon_look = vec3(0.0);
uniform vec4 mood_top = vec4(0.0);
uniform vec4 mood_low = vec4(0.0);

vec3 mood_sky(vec3 color) {
	return color * mix(vec3(1.0), vec3(0.46, 0.5, 0.58), smoothstep(0.05, -0.2, sun_way.y));
}

vec3 air(vec3 way) {
	float high = max(way.y, 0.0);
	vec3 color = mix(air_low, air_top, 1.0 - exp(-high * 3.4));
	vec2 flat_way = way.xz / max(length(way.xz), 0.0001);
	vec2 flat_sun = sun_way.xz / max(length(sun_way.xz), 0.0001);
	float toward = dot(flat_way, flat_sun) * 0.5 + 0.5;
	color += air_glow * pow(toward, 4.0) * exp(-high * 5.0);
	color += air_glow * 0.55 * exp((dot(way, sun_way) - 1.0) * 14.0);
	color += air_across * pow(1.0 - toward, 2.0) * exp(-abs(high - 0.16) * 9.0) * smoothstep(0.0, 0.1, high);
	color += moon_look * 0.05 * exp((dot(way, moon_way) - 1.0) * 26.0);
	vec3 mood = mix(mood_low.rgb, mood_top.rgb, 1.0 - exp(-high * 3.4));
	return mix(color, mood_sky(mood), mood_top.a);
}
