shader_type spatial;

uniform vec3 grass_color : source_color = vec3(0.60, 0.53, 0.25);
uniform vec3 dirt_color : source_color = vec3(0.32, 0.24, 0.14);

float random(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    vec2 p = floor(VERTEX.xz * 5.0);
    float noise = random(p);

    ALBEDO = mix(dirt_color, grass_color, noise);
    ROUGHNESS = 0.9;
}


//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
