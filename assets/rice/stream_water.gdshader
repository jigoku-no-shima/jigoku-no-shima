shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

#include "res://assets/rice/sky_mirror.gdshaderinc"
#include "res://assets/rice/water_bed.gdshaderinc"
#include "res://assets/rice/water_rings.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.06, 0.115, 0.1);
uniform vec3 shallow : source_color = vec3(0.16, 0.2, 0.14);
uniform vec3 foam : source_color = vec3(0.78, 0.84, 0.8);
uniform float murk : hint_range(0.0, 1.0) = 0.35;
uniform float mirror : hint_range(0.0, 1.0) = 0.6;
uniform float speed = 0.9;
uniform float streaks : hint_range(0.0, 1.0) = 0.5;
uniform float scum : hint_range(0.0, 1.0) = 0.0;
uniform vec3 scum_look : source_color = vec3(0.33, 0.35, 0.12);
instance uniform float front = 100000.0;
instance uniform float span = 8.0;
instance uniform vec2 tunnel = vec2(100000.0, 1.0);
instance uniform float fall_at = -10.0;
instance uniform float rush : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 covers = vec4(-100.0, -99.0, -100.0, -99.0);
instance uniform float widened = 1.0;
instance uniform vec4 ends = vec4(-20.0, -19.0, 200000.0, 199999.0);

varying vec3 world;
varying float run;
varying float steep;
varying float swell;
varying float face;

float finger(float wide, float along) {
	return 0.3 * wide * wide + 0.3 * sin(wide * 2.7 + TIME * 1.3 + along * 0.13) + 0.17 * sin(wide * 6.1 - TIME * 2.9) + 0.08 * sin(wide * 12.0 + TIME * 4.1);
}

float covered(float along) {
	float first = smoothstep(covers.x - 0.35, covers.x + 0.1, along) * smoothstep(covers.y + 0.5, covers.y, along);
	float second = smoothstep(covers.z - 0.35, covers.z + 0.1, along) * smoothstep(covers.w + 0.5, covers.w, along);
	return max(first, second);
}

vec2 wave_at(float behind, float wide, float along) {
	float b = behind - finger(wide, along);
	float lip = smoothstep(-0.2, 0.35, b) * exp(-max(b - 0.5, 0.0) * 0.9);
	float body = smoothstep(-0.1, 0.6, b) * exp(-max(b - 1.0, 0.0) * 0.17);
	float chop = 0.045 * sin(b * 2.6 - TIME * 3.0 + wide * 2.0) + 0.03 * sin(b * 4.7 - TIME * 5.0 + wide * 5.0);
	float high = lip * (0.15 + 0.06 * sin(wide * 4.3 + TIME * 5.0 + along * 0.7)) + body * (0.17 + chop);
	float edge = abs(wide) + 0.09 * sin(along * 1.9 + sign(wide) * 2.0) + 0.06 * sin(along * 4.3 - TIME * 1.6 + wide);
	high *= 1.0 - smoothstep(0.38, 0.95, edge);
	high *= 1.0 - 0.9 * covered(along);
	float since = behind + along - covers.x;
	high += 0.24 * exp(-abs(along - covers.x + 0.5) * 1.8) * smoothstep(0.0, 1.0, since) * exp(-max(since, 0.0) * 0.12) * (1.0 - smoothstep(0.7, 1.0, abs(wide)));
	return vec2(high - 0.42 * smoothstep(0.3, -0.25, b), lip);
}

void vertex() {
	run = UV.x;
	face = NORMAL.y;
	if (fall_at > 0.0) {
		float edge = UV.y * span * 2.0 - 1.0;
		VERTEX.z *= mix(0.84, 1.2, smoothstep(0.95, fall_at, run));
		VERTEX.y -= 0.05 * pow(abs(edge), 4.0) * smoothstep(0.95, 1.2, run);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	steep = smoothstep(0.1, 0.45, 1.0 - abs(NORMAL.y));
	float behind = front - run;
	swell = 0.0;
	if (behind < 16.0) {
		float wide = UV.y * span * 2.0 - 1.0;
		vec2 wave = wave_at(behind, wide, run);
		swell = wave.y;
		VERTEX.y += wave.x * smoothstep(16.0, 11.0, behind);
	}
	if (rush > 0.0 && run > 6.0 && run < 20.0) {
		VERTEX.y += rush * (1.0 - run / 20.0) * 0.09 * sin(run * 2.3 - TIME * 11.0 + sin(world.z * 4.0 + TIME * 5.0));
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float bank = UV.y * span * 2.0 - 1.0;
	float across = (bank * widened + 1.0) * 0.0625;
	float pace = TIME * speed;
	vec2 lazy = texture(sea_noise, vec2(run * 0.045 - pace * 0.02, across * 0.35)).ba - 0.5;
	vec2 bent = vec2(run, across * 7.0) + lazy * vec2(1.6, 1.1);
	float wide = texture(sea_noise, vec2(bent.x * 0.075 - pace * 0.075, bent.y * 0.16)).g;
	float thin = texture(sea_noise, vec2(bent.x * 0.19 - pace * 0.22, bent.y * 0.33 + 0.4)).g;
	float web = texture(sea_noise, world.xz * 0.43 - vec2(pace * 0.1, 0.0)).r;
	float fine = texture(sea_noise, world.xz * 0.9 + lazy * 0.3 - vec2(pace * 0.35, 0.0)).g;
	float tip = front - finger(bank, run) + 0.2 - 0.35 * texture(sea_noise, vec2(across * 6.0, TIME * 0.8)).g;
	if (run > tip || face < 0.05) {
		discard;
	}
	float behind = tip - run;
	float over = water_over(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, world.y);
	float ragged = (fine - 0.5) * 0.045;
	float under = steep > 0.3 || swell > 0.25 ? 1.0 : smoothstep(wet_band - 0.012, wet_band + 0.03, over + ragged);
	float depth = max(over - wet_band, 0.0);

	float head = max(smoothstep(0.62, 1.0, swell) * 0.85, smoothstep(0.55, 0.05, behind) * 0.95);
	float surge = smoothstep(13.0, 1.0, behind);
	float strands = texture(sea_noise, vec2(behind * 0.085 + TIME * 0.22, across * 3.4)).g * 0.6 + texture(sea_noise, vec2(behind * 0.26 + TIME * 0.4, across * 5.0 + 0.3)).r * 0.4;
	head = max(head, surge * 0.24);
	float churn = max(rush * smoothstep(21.0, 8.0, run) * smoothstep(5.5, 6.6, run), smoothstep(5.0, 1.5, run) * 0.32 * streaks);
	float line = smoothstep(0.6, 0.72, wide * 0.5 + thin * 0.5) * smoothstep(0.42, 0.6, fine) * streaks * 0.55;
	float lap = smoothstep(0.075, 0.0, depth) * smoothstep(0.52, 0.7, fine * 0.6 + thin * 0.4) * streaks;
	float foot = smoothstep(0.75, 0.05, abs(run - fall_at));
	float wild = max(max(head, churn), max(steep * 0.85, foot));
	float froth = max(max(line, lap), smoothstep(0.95 - wild * 0.72, 1.4 - wild * 0.72, web * 0.35 + thin * 0.45 + fine * 0.4) * 0.92);
	vec3 rings = rings_at(world.xz, fine);
	froth = max(froth, smoothstep(0.6 - surge * 0.09, 0.72 - surge * 0.07, strands) * smoothstep(0.0, 0.35, surge) * 0.85);
	froth = max(froth, smoothstep(0.16, 0.03, depth) * surge * smoothstep(0.3, 0.55, fine));
	froth = clamp(max(froth, rings.z), 0.0, 1.0) * under;
	float flood = smoothstep(16.0, 11.0, front - run);
	float shore = 1.0;
	if (flood > 0.0) {
		float reach = 0.76 + (texture(sea_noise, vec2(run * 0.13 + sign(bank) * 0.37, TIME * 0.05)).g - 0.5) * 0.9 + (fine - 0.5) * 0.3;
		shore = smoothstep(reach + 0.1, reach - 0.12, abs(bank)) * smoothstep(0.0, 0.14, over + (fine - 0.5) * 0.2);
		froth = max(froth, flood * smoothstep(0.98, 0.5, shore) * smoothstep(0.36, 0.56, fine * 0.55 + thin * 0.45) * 0.9);
	}

	vec2 slope = (vec2(wide, thin) - 0.5) * vec2(0.22, 0.3) + (vec2(fine, web - 0.2) - 0.5) * 0.1 * (1.0 + wild * 2.0) + rings.xy;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	float whole = front - run;
	if (whole < 16.0) {
		vec2 px = dFdx(world.xz);
		vec2 py = dFdy(world.xz);
		float rx = dFdx(run);
		float ry = dFdy(run);
		float det = px.x * py.y - px.y * py.x;
		vec2 down = vec2(rx * py.y - ry * px.y, ry * px.x - rx * py.x) / (abs(det) > 0.0000001 ? det : 0.0000001);
		down /= max(length(down), 0.0001);
		float lengthways = (wave_at(whole - 0.08, bank, run + 0.08).x - wave_at(whole + 0.08, bank, run - 0.08).x) / 0.16;
		float sideways = (wave_at(whole, bank + 0.06, run).x - wave_at(whole, bank - 0.06, run).x) / (0.12 * 1.4);
		vec2 tilt = down * lengthways + vec2(-down.y, down.x) * sideways;
		up = normalize(vec3(-slope.x * 1.4 - tilt.x, 1.0, -slope.y * 1.4 - tilt.y));
	}
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 back = reflect(-view, up);
	back.y = abs(back.y);
	float grazing = 1.0 - clamp(dot(view, up), 0.0, 1.0);
	float shine = mirror * (0.05 + 0.95 * pow(grazing, 3.5)) * (1.0 - froth) * under;

	vec3 color = mix(shallow, deep, smoothstep(0.02, 0.3, depth)) * (0.85 + 0.3 * smoothstep(0.35, 0.7, wide));
	float skin = scum > 0.0 ? smoothstep(1.0 - scum, 1.12 - scum, wide * 0.55 + fine * 0.3 + thin * 0.15 + smoothstep(0.12, 0.0, depth) * 0.1) * under : 0.0;
	color = mix(color, scum_look * (0.7 + 0.6 * fine), skin);
	color = mix(color, vec3(0.17, 0.34, 0.34) * (0.7 + 0.7 * strands), max(smoothstep(0.15, 0.8, swell) * 0.8, surge * 0.65));
	color = mix(color, foam * mix(0.55, 1.0, smoothstep(0.25, 0.75, fine * 0.6 + thin * 0.4)), froth);
	float body = mix(0.34 + murk * 0.5, 0.86 + murk * 0.12, smoothstep(0.0, 0.32, depth));
	body = max(max(body, froth), skin * 0.95);
	float film = smoothstep(-0.01, wet_band, over) * (0.6 + (fine - 0.5) * 0.5);
	float dark = smoothstep(0.0, 1.5, (run - tunnel.x) * tunnel.y);
	dark = max(dark, smoothstep(covers.z + 0.2, covers.z + 1.4, run) * smoothstep(covers.w + 0.1, covers.w - 1.1, run));
	float side = abs(bank * widened);
	float frayed = mix(1.0, smoothstep(1.0, 0.7, side + (thin - 0.5) * 0.5), max(steep, foot));
	float shown = mix(film, mix(body, 1.0, shine), under) * frayed;
	vec3 look = mix(wet_ground, color, under) * (1.0 - shine);
	vec3 gleam = mirrored(back) * shine;
	if (fall_at > 0.0) {
		float pour = smoothstep(0.9, 1.15, run);
		float ropes = texture(sea_noise, vec2(run * 0.22 - TIME * 0.5, bank * 0.42 + world.z * 0.13)).g * 0.6 + texture(sea_noise, vec2(run * 0.5 - TIME * 1.1, bank * 0.9 + 0.3)).g * 0.4;
		float white = smoothstep(0.52, 0.72, ropes + 0.1 * smoothstep(0.35, 0.0, abs(run - 1.25)) + 0.24 * smoothstep(0.55, 0.1, fall_at - run));
		float torn = smoothstep(1.0, 0.8, abs(bank) + (ropes - 0.5) * 0.7);
		shown = mix(shown, mix(0.8, 0.96, white) * torn, pour);
		look = mix(look, mix(vec3(0.2, 0.32, 0.32) * (0.65 + 0.9 * ropes), foam * 0.92, white), pour);
		gleam *= 1.0 - pour * 0.75;
	}
	vec2 near = clamp((run - ends.xz) / (ends.yw - ends.xz), 0.0, 1.0);
	near += near * (1.0 - near) * (thin - 0.5) * 3.0;
	shown *= smoothstep(0.0, 1.0, near.x) * smoothstep(0.0, 1.0, near.y);
	shown *= mix(1.0, shore, flood);
	ALPHA = max(shown, dark);
	ALBEDO = look * (1.0 - dark);
	EMISSION = gleam * (1.0 - dark);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}
