#version 460

layout(location = 0) in vec3 aNormals;
layout(location = 1) in vec3 aNormalsModel;

layout(std140, set = 3, binding = 0) uniform Light {
    vec3  sunDir;     // direction TO the sun, normalized
    float ambient;
    vec3  sunColor;
    float _p;
};

layout(location = 0) out vec4 outColor;

void main() {
    vec3 n = normalize(aNormals);
    float ndl = max(dot(n, sunDir), 0.0);

    // float t = clamp(vWorldPos.y * 0.1 + 0.5, 0.0, 1.0);
    // vec3 albedo = mix(vec3(0.25, 0.45, 0.2), vec3(0.6, 0.55, 0.5), t);
    vec3 albedo = mix(vec3(0.25, 0.45, 0.2), vec3(0.6, 0.55, 0.5), clamp(n.y, 0.0, 1.0));
    
    // float slant = acos(dot(normalize(aNormalsModel), vec3(0, 1, 0)));
    // float slant = acos(dot(normalize(aNormalsModel), vec3(0, 1, 0)));

    albedo = vec3(0, 1, 0);
    // cos(radians(30.0))
    if (aNormalsModel.y < 0.8660254) {
        albedo = vec3(0, 0, 1);
    }

    // if (slant > 30*3.14159265/180) {
    //     albedo = vec3(0, 0, 1);
    // }

    outColor = vec4(albedo * (sunColor * ndl + ambient), 1.0);
    // outColor = vec4(aNormals * 0.5 + 0.5, 1.0);
}

