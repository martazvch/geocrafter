#version 460

layout(location = 0) in vec3 aPosition;
layout(location = 1) in vec3 aNormals;

layout(std140, set = 1, binding = 0) uniform UniformCamera {
    mat4 mvp;
    mat4 model;
};

layout(location = 0) out vec3 vNormals;
layout(location = 1) out vec3 vNormalsModel;
layout(location = 2) out vec3 vModelPos;

void main() {
    vNormals = mat3(model) * aNormals;
    vNormalsModel = aNormals;
    gl_Position = mvp * vec4(aPosition, 1.0f);
    vModelPos = aPosition;
}

