#version 460

layout(location = 0) out vec4 FragColor;

layout(std140, set = 3, binding = 0) uniform UniformBlock {
    float time;
};

void main() {
    float pulse = sin(time * 2.0) * 0.5 + 0.5; // range [0, 1]
    vec4 albedo = vec4(0.635, 0.64, 0.64, 1.0);
    FragColor = vec4(albedo.rgb * (0.8 + pulse * 0.5), albedo.a);
}
