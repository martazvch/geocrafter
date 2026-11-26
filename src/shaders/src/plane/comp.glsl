#version 460

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

struct Vertex {
    float x, y, z;
    float nx, ny, nz;
};

layout(std430, set = 1, binding = 0) writeonly buffer Vertices {
    Vertex verts[];
};

layout(std140, set = 2, binding = 0) uniform Params {
    uint quads;
    uint side;
    float amplitude;
    float frequency;
};

// 3D value noise (hash from Inigo Quilez)
float hash(vec2 p) {
    p = fract(p * 0.3183099 + 0.1);
    p *= 17.0;
    return fract(p.x * p.y * (p.x + p.y));
}

float noise(vec2 x) {
    vec2 i = floor(x);
    vec2 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i + vec2(0, 0)), hash(i + vec2(1, 0)), f.x),
            mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Fractal sum of 5 octaves
float fbm(vec2 p) {
    float a = 0.5;
    float s = 0.0;
    for (int k = 0; k < 5; k++) {
        s += a * noise(p);
        p *= 2.0;
        a *= 0.5;
    }
    return s - 0.5;
}

float height(float xf, float yf) {
    return amplitude * fbm(vec2(xf, yf) * frequency);
}

void main() {
    uint x = gl_GlobalInvocationID.x;
    uint y = gl_GlobalInvocationID.y;

    // The dispatch is rounded up to whole 8x8 groups: ignore the extra threads
    if (x >= side || y >= side) return;

    // Grid coordinates mapped to [-1, 1]
    float xf = float(x) / float(quads) * 2.0 - 1.0;
    float zf = float(y) / float(quads) * 2.0 - 1.0;

    float eps = 0.1;
    float h = height(xf, zf);
    float hl = height(xf - eps, zf);
    float hr = height(xf + eps, zf);
    float hu = height(xf,       zf + eps);
    float hd = height(xf,       zf - eps);
    vec3 n = normalize(vec3(hl - hr, 2.0 * eps, hd - hu));

    vec3 pos = vec3(xf, h, zf);
    uint i = y * side + x;
    verts[i] = Vertex(pos.x, pos.y, pos.z, n.x, n.y, n.z);
}

