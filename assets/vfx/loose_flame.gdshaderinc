#include "res://assets/vfx/flame.gdshaderinc"

uniform vec3 edge : source_color = vec3(0.4, 0.05, 0.02);
uniform vec3 body : source_color = vec3(0.9, 0.29, 0.05);
uniform vec3 core : source_color = vec3(1.0, 0.74, 0.34);
uniform float width = 0.22;
uniform float speed = 1.0;
uniform float brightness = 1.0;

const float BASE = -0.3;
const float TALL = 0.74;
const float BIGGER = 1.2;

varying vec2 spot;
varying flat float seed;
varying flat float away;

void vertex() {
	spot = vec2(VERTEX.x, VERTEX.y - BASE) / (TALL * BIGGER);
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = float(INSTANCE_ID) * 7.3;
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	away = length(to_cam);
	vec3 face = normalize(vec3(to_cam.x + 0.0001, 0.0, to_cam.z));
	vec3 right = vec3(face.z, 0.0, -face.x);
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), cross(to_cam / max(away, 0.001), right), 0.3));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * length(MODEL_MATRIX[0].xyz), 0.0), vec4(up * length(MODEL_MATRIX[1].xyz), 0.0), vec4(face, 0.0), vec4(origin, 1.0));
}

vec4 loose_flame(float time) {
	float t = time * speed;
	float thick = width;
	float live = noise2(vec2(t * 1.5, seed));
	vec4 front = paint_tongue(spot, 0.8 + 0.1 * live, thick, seed, seed, t, 0.0, edge, body, core);
	if (away < FAR_TO) {
		float side = fract(seed * 0.37) > 0.5 ? 1.0 : -1.0;
		vec4 behind = paint_tongue(spot + vec2(thick * 1.1 * side, 0.0), 0.75 - 0.25 * live, thick * 0.8, seed + 41.0, seed, t, 0.6, edge, body, core);
		front += behind * (1.0 - front.a);
	}
	return front * vec4(vec3(brightness), 1.0);
}
