uniform vec3 sun_way = vec3(0.0, 0.7, 0.7);
uniform vec3 moon_way = vec3(0.0, -0.7, -0.7);
uniform vec3 air_top = vec3(0.1, 0.25, 0.6);
uniform vec3 air_low = vec3(0.5, 0.7, 0.85);
uniform vec3 air_glow = vec3(0.0);
uniform vec3 sun_look = vec3(1.0);
uniform vec3 moon_look = vec3(0.0);
uniform vec3 cloud_lit = vec3(1.0);
uniform vec3 cloud_dark = vec3(0.5, 0.6, 0.75);
uniform vec4 mood_top = vec4(0.0);
uniform vec4 mood_low = vec4(0.0);
uniform float cloud_drift = 0.0;
uniform float stars = 0.0;
uniform float air_energy = 1.0;
uniform bool has_clouds = false;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

vec3 cloud_layer(vec3 color, vec2 uv, float high) {
	vec2 other = vec2(fract(uv.x), uv.y);
	vec2 wrapped = vec2(fract(uv.x + 0.5) - 0.5, uv.y);
	vec2 dx = abs(dFdx(wrapped.x)) < abs(dFdx(other.x)) ? dFdx(wrapped) : dFdx(other);
	vec2 dy = abs(dFdy(wrapped.x)) < abs(dFdy(other.x)) ? dFdy(wrapped) : dFdy(other);
	vec4 puff = textureGrad(clouds, uv, dx, dy);
	return mix(color, mix(cloud_dark, cloud_lit, smoothstep(0.25, 0.7, puff.b)), puff.a * (1.0 - mood_top.a));
}

vec3 mirrored(vec3 way) {
	float high = max(way.y, 0.02);
	float fade = 1.0 - exp(-high * 3.4);
	vec3 color = mix(air_low, air_top, fade);
	vec2 flat_way = way.xz / max(length(way.xz), 0.0001);
	vec2 flat_sun = sun_way.xz / max(length(sun_way.xz), 0.0001);
	color += air_glow * pow(dot(flat_way, flat_sun) * 0.5 + 0.5, 4.0) * exp(-high * 5.0);
	color = mix(color, mix(mood_low.rgb, mood_top.rgb, fade), mood_top.a);
	if (has_clouds) {
		float across = atan(way.x, -way.z) / TAU;
		float tall = asin(clamp(high, 0.0, 1.0));
		float near = 0.5 - (tall - 0.13) / 0.36 * 0.5;
		float above = 0.5 - (tall - 0.24) / 0.72 * 0.5;
		if (near > 0.004 && near < 0.496) {
			color = cloud_layer(color, vec2(across * 2.0 + cloud_drift * 0.75, near), high);
		}
		if (above > 0.004 && above < 0.496) {
			color = cloud_layer(color, vec2(across + 0.6 + cloud_drift, above), high);
		}
	}
	color += sun_look * (smoothstep(0.9965, 0.9975, dot(way, sun_way)) * 1.6 + 0.35 * pow(max(dot(way, sun_way), 0.0), 60.0)) * smoothstep(-0.02, 0.05, sun_way.y);
	color += moon_look * (smoothstep(0.9964, 0.9972, dot(way, moon_way)) * 0.9 + 0.12 * pow(max(dot(way, moon_way), 0.0), 40.0)) * smoothstep(-0.02, 0.05, moon_way.y);
	return color * air_energy;
}
