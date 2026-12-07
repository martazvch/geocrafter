const m = @import("math");

pos: m.Vec3,
yaw: f32,
pitch: f32,
pivot: m.Vec3,
dir: m.Vec3,
fov: f32,
distance: f32,
view: m.Mat4,
proj: m.Mat4,
aspect: f32,
vp_h: u32,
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
        .dir = .zero,
        .fov = m.d2r(60),
        .distance = 5,
        .view = .identity,
        .proj = .identity,
        .aspect = 0,
        .vp_h = win_h,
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

pub fn pan(self: *Self, dx: f32, dy: f32) void {
    self.dirty = true;
    const vecs = self.toVec3();

    // Scale pan speed by distance so it feels consistent
    const world_per_pix = 2 * self.distance * @tan(self.fov / 2) / @as(f32, @floatFromInt(self.vp_h));
    const scale = self.distance * world_per_pix;
    self.pivot = self.pivot.add(vecs.right.scale(-dx * scale)).add(vecs.up.scale(dy * scale));
}

pub fn orbit(self: *Self) void {
    // 3D point from Euler angles
    const offset: m.Vec3 = .{
        .x = self.distance * @cos(self.pitch) * @cos(self.yaw),
        .y = self.distance * @sin(self.pitch),
        .z = self.distance * @cos(self.pitch) * @sin(self.yaw),
    };
    self.pos = self.pivot.add(offset);
    self.dir = self.pivot.sub(self.pos).normalize();
}

pub fn zoom(self: *Self, delta: f32) void {
    self.dirty = true;
    // Multiplying by 0.1 makes it logarithmic, and * distance slows down when we get close
    self.distance = @max(0.1, self.distance - delta * self.distance * 0.1);
}

pub fn resize(self: *Self, w: u32, h: u32) void {
    self.vp_h = h;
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

fn toVec3(self: Self) struct { right: m.Vec3, up: m.Vec3, forward: m.Vec3 } {
    const forward = self.dir;
    const right = forward.cross(UP).normalize();
    const up = right.cross(forward).normalize();

    return .{
        .right = .new(right.x, right.y, right.z),
        .up = .new(up.x, up.y, up.z),
        .forward = .new(forward.x, forward.y, forward.z),
    };
}
