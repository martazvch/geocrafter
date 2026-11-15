#version 460

// Generates the cube sphere vertices on the GPU, same layout as the CPU version.
// One thread = one vertex. Dispatch: ceil(side / 8) x ceil(side / 8) x 6 (z = cube face).
//
// SDL_GPU compute binding rules (SPIR-V):
//   read-only storage buffers/textures -> set 0
//   read-write storage buffers/textures -> set 1
//   uniform buffers                    -> set 2

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

// 7 plain floats = 28 bytes, same as the Zig extern struct.
// Do NOT use vec3 / vec4 here: std430 would pad them and the stride would be wrong.
struct Vertex {
    float x, y, z;
    float r, g, b, a;
};

layout(std430, set = 1, binding = 0) buffer Vertices {
    Vertex verts[];
};

layout(std140, set = 2, binding = 0) uniform Params {
    uint quads;
    uint side;       // quads + 1
    float amplitude; // height of the relief, relative to the radius
    float frequency; // noise scale on the unit sphere
};

const vec3 NORMALS[6] = vec3[6](
    vec3(0, 0, -1), // -Z
    vec3(1, 0, 0),  // +X
    vec3(0, -1, 0), // -Y
    vec3(0, 0, 1),  // +Z
    vec3(-1, 0, 0), // -X
    vec3(0, 1, 0)   // +Y
);

// 3D value noise (hash from Inigo Quilez).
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

// Fractal sum of 5 octaves, roughly centered on 0.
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

void main() {
    uint x = gl_GlobalInvocationID.x;
    uint y = gl_GlobalInvocationID.y;
    uint face = gl_GlobalInvocationID.z;

    // The dispatch is rounded up to whole 8x8 groups: ignore the extra threads.
    if (x >= side || y >= side) return;

    // Same face axes as the CPU code.
    vec3 n = NORMALS[face];
    vec3 u = n.yzx;
    vec3 v = cross(n, u);

    // Grid coordinates mapped to [-1, 1].
    float xf = float(x) / float(quads) * 2.0 - 1.0;
    float yf = float(y) / float(quads) * 2.0 - 1.0;

    // Point on the cube face, projected onto the unit sphere.
    vec3 dir = normalize(n + u * xf + v * yf);

    // Noise is sampled by 3D direction, never by 2D uv: no seams between faces.
    float h = fbm(dir * frequency);
    vec3 pos = dir * (1.0 + amplitude * h);

    // Same vertex order as the CPU version: face, then y, then x.
    uint i = face * side * side + y * side + x;
    verts[i] = Vertex(pos.x, pos.y, pos.z, xf, yf, float(face) / 6.0, 1.0);
}


