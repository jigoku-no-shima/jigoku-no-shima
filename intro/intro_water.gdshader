shader_type spatial;

uniform vec4 water_color : source_color = vec4(0.03, 0.20, 0.55, 0.92);
uniform float speed = 0.18;
uniform float scale = 3.5;
uniform float strength = 0.035;

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = world_pos.xz;

    float r1 = sin((p.x + TIME * speed) * scale);
    float r2 = sin((p.y - TIME * speed * 0.65) * (scale * 0.8));

    float ripple = (r1 + r2) * 0.5;

    ALBEDO = water_color.rgb + ripple * strength;
    ALPHA = water_color.a;
    ROUGHNESS = 0.4;
    METALLIC = 0.0;
}