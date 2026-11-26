const m = @import("math");

pos: m.Vec3,
yaw: f32,
pitch: f32,
pivot: m.Vec3,
fov: f32,
distance: f32,
view: m.Mat4,
proj: m.Mat4,
aspect: f32,
dirty: bool,

const Self = @This();
const UP = m.Vec3.unitY;

pub fn init(win_w: u32, win_h: u32) Self {
    // We init yaw at -90 because angle is from +x axis (pointing to the right) to +z
    var self: Self = .{
        .pos = .zero,
        .yaw = m.d2r(-90),
        .pitch = m.d2r(20),
        .pivot = .zero,
        .fov = m.d2r(60),
        .distance = 5,
        .view = .identity,
        .proj = .identity,
        .aspect = 0,
        .dirty = true,
    };
    self.resize(win_w, win_h);

    return self;
}

pub fn mvp(self: *const Self) m.Mat4 {
    return self.view.mul(self.proj);
}

pub fn update(self: *Self) void {
    if (!self.dirty) return;

    self.dirty = false;
    self.orbit();
    self.view = .createLookAt(self.pos, self.pivot, UP);
    self.proj = .createPerspective(self.fov, self.aspect, 0.1, 100.0);
}

pub fn rotate(self: *Self, yaw: f32, pitch: f32) void {
    self.dirty = true;
    self.yaw += m.d2r(yaw);
    self.pitch += m.d2r(pitch);

    // One degree less to prevent breaking
    const pi2 = 3.14159265359 / 2.0 - 0.018;

    if (self.pitch > pi2) {
        self.pitch = pi2;
    } else if (self.pitch < -pi2) {
        self.pitch = -pi2;
    }
}

pub fn orbit(self: *Self) void {
    // 3D point from Euler angles
    const offset: m.Vec3 = .{
        .x = self.distance * @cos(self.pitch) * @cos(self.yaw),
        .y = self.distance * @sin(self.pitch),
        .z = self.distance * @cos(self.pitch) * @sin(self.yaw),
    };
    self.pos = self.pivot.add(offset);
}

fn dir(self: *Self) m.Vec3 {
    return self.pivot.sub(self.pos).normalize();
}

pub fn zoom(self: *Self, delta: f32) void {
    self.dirty = true;
    // Multiplying by 0.1 makes it logarithmic, and * distance slows down when we get close
    self.distance = @max(0.1, self.distance - delta * self.distance * 0.1);
}

pub fn resize(self: *Self, w: u32, h: u32) void {
    self.updateAspect(w, h);
    self.updateProj();
}

fn updateProj(self: *Self) void {
    self.proj = .createPerspective(self.fov, self.aspect, 0.1, 100.0);
}

fn updateAspect(self: *Self, w: u32, h: u32) void {
    const width: f32 = @floatFromInt(w);
    const height: f32 = @floatFromInt(h);
    self.aspect = width / height;
}
