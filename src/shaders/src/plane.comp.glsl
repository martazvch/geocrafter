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
float hash(vec3 p) {
    p = fract(p * 0.3183099 + 0.1);
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
    vec3 i = floor(x);
    vec3 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
            mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
        mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
            mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
        f.z);
}

// Fractal sum of 5 octaves
float fbm(vec3 p) {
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
    return amplitude * fbm(vec3(xf, yf, 0.0) * frequency);
}

void main() {
    uint x = gl_GlobalInvocationID.x;
    uint y = gl_GlobalInvocationID.y;

    // The dispatch is rounded up to whole 8x8 groups: ignore the extra threads
    if (x >= side || y >= side) return;

    // Grid coordinates mapped to [-1, 1]
    float xf = float(x) / float(quads) * 2.0 - 1.0;
    float zf = float(y) / float(quads) * 2.0 - 1.0;

    float h = height(xf, zf);
    float hl = height(xf - 0.1, zf);
    float hr = height(xf + 0.1, zf);
    float hu = height(xf,       zf + 0.1);
    float hd = height(xf,       zf - 0.1);
    vec3 n = normalize(vec3(hl - hr, 2.0 * 0.1, hd - hu));

    vec3 pos = vec3(xf, h, zf);
    uint i = y * side + x;
    verts[i] = Vertex(pos.x, pos.y, pos.z, n.x, n.y, n.z);
}

