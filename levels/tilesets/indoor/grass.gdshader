shader_type spatial;

uniform vec3 grass_color : source_color = vec3(0.60, 0.53, 0.25);

void fragment() {
    ALBEDO = grass_color;
    ROUGHNESS = 1.0;
}
