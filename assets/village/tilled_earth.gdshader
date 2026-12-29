shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

uniform sampler2D state : filter_linear, repeat_disable;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 fresh : source_color = vec3(0.25, 0.155, 0.095);
uniform vec3 dried : source_color = vec3(0.4, 0.275, 0.165);
uniform vec2 size = vec2(4.6, 0.7);
uniform float now = 0.0;
uniform float stays = 14.0;
uniform float heals = 55.0;

varying vec3 place;
varying float age;
varying float open;

float height(vec2 at) {
	vec4 earth = textureLod(state, at, 0.0);
	return earth.r * (1.0 - smoothstep(stays, heals, now - earth.b));
}

void vertex() {
	vec4 earth = textureLod(state, UV, 0.0);
	vec2 texel = 1.0 / vec2(textureSize(state, 0));
	float h = height(UV);
	float dx = height(UV + vec2(texel.x, 0.0)) - height(UV - vec2(texel.x, 0.0));
	float dy = height(UV + vec2(0.0, texel.y)) - height(UV - vec2(0.0, texel.y));
	NORMAL = normalize(vec3(-dx / (2.0 * texel.x * size.x), 1.0, -dy / (2.0 * texel.y * size.y)));
	VERTEX.y += h;
	age = now - earth.b;
	open = earth.g * (1.0 - smoothstep(stays * 1.4, heals * 1.02, age));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 picture = texture(paint, place.xz / 1.1).rgb;
	float shade = dot(picture, vec3(0.333));
	float wet = 1.0 - smoothstep(1.0, 30.0, age);
	ALBEDO = mix(dried, fresh, wet) * mix(0.55, 1.55, smoothstep(0.12, 0.55, shade));
	ROUGHNESS = mix(1.0, 0.85, wet);
	SPECULAR = 0.15;
	ALPHA = smoothstep(0.18, 0.5, open + (shade - 0.35) * 0.35);
}
