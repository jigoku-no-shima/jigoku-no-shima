shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://ui/travel/spirit_fire.gdshaderinc"
#include "res://cine/kit/night_air.gdshaderinc"

uniform float clock = 0.0;
uniform float amount = 1.0;
uniform vec3 eye;
uniform vec3 fall = vec3(5.0, -17.0, 2.0);
uniform vec3 room = vec3(16.0, 12.0, 16.0);
uniform float width = 0.011;
uniform float shutter = 0.042;
uniform float strength = 0.55;
uniform int first = 0;

varying float across;
varying float along;
varying flat vec4 tint;

void vertex() {
	int index = INSTANCE_ID + first;
	vec3 home = vec3(hash(ivec2(index, 3)), hash(ivec2(index, 59)), hash(ivec2(index, 401))) * room;
	float pace = mix(0.85, 1.2, hash(ivec2(index, 877)));
	vec3 way = fall * pace;
	vec3 at = mod(home + way * clock - eye + room * 0.5, room) - room * 0.5;
	vec3 tail = -way * shutter * mix(0.7, 1.35, hash(ivec2(index, 1201)));
	vec3 rel = at + tail * VERTEX.y;
	float dist = length(rel);
	vec3 side = normalize(cross(tail, rel));
	float pixel = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(width, pixel * 1.3);
	across = VERTEX.x;
	along = VERTEX.y;
	vec3 far = abs(at) / (room * 0.5);
	float inside = 1.0 - smoothstep(0.75, 1.0, max(far.x, max(far.y, far.z)));
	float shown = step(hash(ivec2(index, 2203)), amount);
	tint.a = inside * shown * strength * min(width / wide * 1.6, 1.0) * smoothstep(0.7, 2.0, length(at));
	vec3 look = normalize(vec3(rel.x, abs(rel.y) * 0.5, rel.z));
	tint.rgb = air(look) * 1.5 + vec3(0.05, 0.07, 0.1);
	VERTEX = (VIEW_MATRIX * vec4(eye + rel + side * across * wide * 0.5 * shown, 1.0)).xyz;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * (1.0 - across * across) * smoothstep(0.0, 0.15, along) * (1.0 - along * 0.85);
}
