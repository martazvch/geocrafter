#version 460

layout(location = 0) in vec3 a_position;
layout(location = 1) in vec3 a_normals;

layout(std140, set = 1, binding = 0) uniform UniformCamera {
    mat4 mvp;
    mat4 model;
};

void main() {
    gl_Position = mvp * vec4(a_position, 1.0f);
}
