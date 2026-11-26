#version 460

layout(location = 0) in vec3 a_position;
layout(location = 1) in vec3 a_normals;

void main() {
    gl_Position = vec4(a_position, 1.0f);
}
