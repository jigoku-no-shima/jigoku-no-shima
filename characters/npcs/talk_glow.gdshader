// Soft white outline drawn around an NPC the player is asked to talk to.
// The mesh is drawn again a little larger with only its back faces showing,
// so just a thin rim peeks out around the body's silhouette.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// 0 is off, 1 is fully shown
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// Outline thickness in metres
uniform float width = 0.018;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = glow_color.rgb;
	ALPHA = glow_color.a * strength;
}
