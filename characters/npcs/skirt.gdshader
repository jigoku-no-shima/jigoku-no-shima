shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

const int SPOTS = 28;
const float STEP = 0.004;
// Shows cloth on top before cloth below it
const float IN_FRONT = 0.014;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform float roughness = 0.9;
uniform float shine = 0.25;
uniform vec4 cloth_area;
uniform vec4 over_area;
uniform vec3 waist;
uniform float length_down = 0.2;
uniform float leg = 0.024;
uniform float hip = 0.23;
uniform float hang = 0.3;
uniform float push = 1.0;
uniform mat4 to_body = mat4(1.0);
uniform mat4 from_body = mat4(1.0);
uniform vec3 spots[SPOTS];

varying float is_skirt;

bool within(vec2 uv, vec4 area) {
	return all(greaterThanEqual(uv, area.xy - 0.002)) && all(lessThanEqual(uv, area.zw + 0.002));
}

vec3 clear_of_legs(vec3 at, float gap) {
	float down = waist.y - at.y;
	if (down <= 0.0) {
		return at;
	}
	vec3 knees = (spots[5] + spots[19]) * 0.5;
	vec2 middle = knees.xz / max(hip - knees.y, 0.02) * max(hip - at.y, 0.0) * clamp(down / length_down, 0.0, 1.0) * hang;
	vec2 way = normalize(at.xz - middle + vec2(0.00001));
	vec2 across = vec2(way.y, -way.x);
	float belt = inversesqrt(dot(way / waist.xz, way / waist.xz));
	float out_by = dot(at.xz, way) - belt;
	float aside = dot(at.xz, across);
	float far = length(vec2(out_by, down));
	float angle = atan(out_by, down);
	float turn = 0.0;
	for (int i = 0; i < SPOTS; i++) {
		float ahead = dot(spots[i].xz, way);
		vec2 knee = vec2(ahead - belt, waist.y - spots[i].y);
		float reach = length(knee);
		float share = 1.0 - smoothstep(leg * 1.1, leg * 1.1 + 0.05, abs(dot(spots[i].xz, across) - aside));
		share *= 1.0 - smoothstep(length_down + leg * 0.8, length_down + leg * 1.8, reach);
		share *= smoothstep(-0.01, 0.02, ahead);
		if (share <= 0.0) {
			continue;
		}
		float over = atan(knee.x, knee.y) + asin(clamp((leg + gap) / max(reach, 0.0001), 0.0, 1.0));
		float below = mix(over, min(angle, over), 0.8);
		float first = min(far, reach);
		float rest = max(far - reach, 0.0);
		vec2 end = first * vec2(sin(over), cos(over)) + rest * vec2(sin(below), cos(below));
		turn = max(turn, (atan(end.x, end.y) - angle) * share);
	}
	angle += turn * push * smoothstep(0.0, 0.03, far);
	vec2 flat_at = way * (belt + far * sin(angle)) + across * aside;
	return vec3(flat_at.x, waist.y - far * cos(angle), flat_at.y);
}

void vertex() {
	bool over = within(UV, over_area);
	is_skirt = over || within(UV, cloth_area) ? 1.0 : 0.0;
	if (is_skirt > 0.5) {
		vec3 at = (to_body * vec4(VERTEX, 1.0)).xyz;
		float gap = over ? 0.012 : 0.006;
		// Lining of hem stays behind it
		if (!over && dot((mat3(to_body) * NORMAL).xz, normalize(at.xz)) < -0.3) {
			gap = -0.01;
		}
		vec3 moved = clear_of_legs(at, gap);
		if (distance(at, moved) > 0.0002) {
			vec3 along = normalize(mat3(to_body) * TANGENT);
			vec3 across = normalize(cross(mat3(to_body) * NORMAL, along));
			vec3 facing = cross(clear_of_legs(at + along * STEP, gap) - moved, clear_of_legs(at + across * STEP, gap) - moved);
			NORMAL = normalize(mat3(from_body) * facing);
			TANGENT = normalize(TANGENT - NORMAL * dot(NORMAL, TANGENT));
			BINORMAL = cross(NORMAL, TANGENT);
			VERTEX = (from_body * vec4(moved, 1.0)).xyz;
		}
		if (over) {
			vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
			VERTEX += normalize(eye - VERTEX) * IN_FRONT * smoothstep(-0.03, 0.0, waist.y - moved.y);
		}
	}
}

void fragment() {
	if (!FRONT_FACING && is_skirt < 0.5) {
		discard;
	}
	ALBEDO = texture(paint, UV).rgb * (FRONT_FACING ? 1.0 : 0.5);
	ROUGHNESS = roughness;
	SPECULAR = shine;
}
