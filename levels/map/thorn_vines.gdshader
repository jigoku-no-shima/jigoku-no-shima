shader_type spatial;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.5, 1.0, 0.3);
uniform vec3 hot : source_color = vec3(0.9, 1.0, 0.72);
uniform vec3 middle;
uniform vec3 along = vec3(1.0, 0.0, 0.0);
uniform float sap = 0.0;
uniform float strain = 0.0;
uniform float peel = 0.0;
uniform float knot = 0.0;

const float PEEL_LENGTH = 0.45;
const float ROOT_LAG = 0.6;
const float CURL = 2.3;

varying vec3 tint;
varying vec3 spot;
varying float vine;
varying float gone;

vec3 turned(vec3 v, vec3 axis, float angle) {
	return v * cos(angle) + cross(axis, v) * sin(angle) + axis * dot(axis, v) * (1.0 - cos(angle));
}

void vertex() {
	float far = UV.y;
	float pulled = clamp((peel - UV.x) / PEEL_LENGTH, 0.0, 1.0);
	gone = clamp(pulled * (1.0 + ROOT_LAG) - ROOT_LAG * (1.0 - far), 0.0, 1.0);
	float shrink = gone * gone * (3.0 - 2.0 * gone);
	vine = COLOR.a;
	tint = COLOR.rgb * COLOR.rgb;
	spot = VERTEX;
	float held = strain * (1.0 - gone);
	float shiver = sin(TIME * 31.0 + UV2.x * 40.0) * 0.007 - 0.045;
	float angle = (CURL * shrink * far + shiver * held * far) * vine;
	vec3 axis = normalize(cross(along * UV2.y, vec3(0.0, 1.0, 0.0)));
	VERTEX = CUSTOM0.xyz + turned(VERTEX - CUSTOM0.xyz, axis, angle) * (1.0 - shrink);
	NORMAL = turned(NORMAL, axis, angle);
}

void fragment() {
	float behind = sap * 1.25 - UV.y;
	float wet = smoothstep(0.0, 0.12, behind);
	float head = wet * exp(-max(behind, 0.0) * 8.0);
	float beat = pow(0.5 + 0.5 * sin(UV.y * 16.0 - TIME * 4.0 + UV2.x * 6.28), 3.0);
	float facet = 0.35 + 0.65 * clamp(dot(NORMAL, normalize(vec3(0.2, 0.8, 0.55))), 0.0, 1.0);
	float crack = 1.0 - smoothstep(0.02, 0.07, abs(noise3(spot * 1.5) - 0.5));
	float flow = (wet * (0.05 + 0.4 * beat) + head) * mix(crack * 0.5, 1.0, vine);
	vec3 off = spot - middle;
	float core = knot * exp(-dot(off, off) * 0.4) * mix(crack, 1.0, vine);
	float tip = smoothstep(0.0, 0.25, gone) * (1.0 - smoothstep(0.7, 1.0, gone)) * mix(crack, 0.8, vine);
	float bright = (flow + core + tip) * facet;
	ALBEDO = tint;
	ROUGHNESS = 0.9;
	EMISSION = mix(color, hot, clamp(head + core * 0.6 + tip * 0.4, 0.0, 1.0)) * bright;
}
