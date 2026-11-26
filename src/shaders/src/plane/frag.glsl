#version 460

layout(location = 0) in vec3 aNormals;
layout(location = 1) in vec3 aNormalsModel;
layout(location = 2) in vec3 aModelPos;

layout(std140, set = 3, binding = 0) uniform Light {
    vec3  sunDir;     // direction TO the sun, normalized
    float ambient;
    vec3  sunColor;
    float _p;
};

layout(std140, set = 3, binding = 1) uniform Terrain {
    float waterHeight;
    float rockSlant;
    float _p1;
    float _p2;
};

layout(location = 0) out vec4 outColor;

void main() {
    vec3 n = normalize(aNormalsModel);
    float ndl = max(dot(normalize(aNormals), sunDir), 0.0);
    
    // grass
    vec3 albedo = vec3(0.31, 0.55, 0.26);
    
    if (aModelPos.y < waterHeight) {
        // Water
        albedo = vec3(0.12, 0.31, 0.47);
    }
    else if (n.y < cos(rockSlant)) {
        // Rock
        albedo = vec3(0.48, 0.45, 0.40);
    }

    outColor = vec4(albedo * (sunColor * ndl + ambient), 1.0);
}

