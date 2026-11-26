pub const Vertex = extern struct {
    x: f32,
    y: f32,
    z: f32,
    nx: f32,
    ny: f32,
    nz: f32,
};

pub fn new(x: f32, y: f32, z: f32) Vertex {
    return .{ .x = x, .y = y, .z = z, .nx = 0, .ny = 0, .nz = 0 };
}
