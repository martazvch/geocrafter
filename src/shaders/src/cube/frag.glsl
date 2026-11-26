#version 460

layout(location = 0) out vec4 FragColor;

layout(std140, set = 3, binding = 0) uniform UniformBlock {
    bool time;
};

void main() {
    FragColor = vec4(0.635, 0.64, 0.64, 1.0);
}
