shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, shadows_disabled;

uniform float wet_left = 0.0;
uniform float wet_right = 0.0;
uniform float flow = 0.0;
uniform float swell = 0.0032;
uniform float far = 0.0;
uniform float covered = 0.0;

varying float bead;
varying float shown;

float beads(float along, float side) {
	float at = fract(along * 1.0 - flow + side);
	float drop = smoothstep(0.0, 0.05, at) * (1.0 - smoothstep(0.05, 0.3, at));
	return drop;
}

void vertex() {
	float side = VERTEX.x > 0.0 ? 0.0 : 0.47;
	float outer = abs(VERTEX.x) > 0.0425 ? 0.31 : 0.0;
	float wet = VERTEX.x > 0.0 ? wet_left : wet_right;
	float dome = sqrt(max(1.0 - UV.x * UV.x, 0.0));
	bead = beads(1.0 - UV.y, side + outer);
	float pool = 1.0 - smoothstep(0.0, 0.14, UV.y);
	shown = wet;
	VERTEX.x += sign(VERTEX.x) * UV.x * far * 0.0045;
	shown *= mix(1.0, smoothstep(0.42, 0.56, UV.y), covered);
	VERTEX += NORMAL * dome * (0.0007 + 0.001 * far + swell * max(bead, pool * 0.45)) * smoothstep(0.0, 0.3, shown);
}

void fragment() {
	float edge = 1.0 - abs(UV.x);
	float thin = mix(0.42, 0.0, bead);
	float body = smoothstep(thin, thin + 0.22, edge);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glint = smoothstep(0.0, 1.0, bead) * smoothstep(0.35, 0.75, edge);
	float tail = 1.0 - smoothstep(0.93, 1.0, UV.y);
	ALBEDO = mix(vec3(0.42, 0.68, 0.9), vec3(0.93, 0.98, 1.0), max(glint, pow(1.0 - face, 2.0)));
	EMISSION = vec3(0.35, 0.5, 0.6) * (0.12 + 0.25 * glint + 0.35 * far);
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	ALPHA = body * tail * smoothstep(0.0, 0.35, shown * (1.0 - UV.y * 0.65)) * mix(0.72, 0.95, max(bead, 1.0 - smoothstep(0.0, 0.14, UV.y)));
}
