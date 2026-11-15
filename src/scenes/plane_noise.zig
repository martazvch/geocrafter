const std = @import("std");
const Allocator = std.mem.Allocator;
const c = @import("c");
const utils = @import("../utils.zig");
const errify = utils.errify;
const oom = utils.oom;
const Error = utils.Error;
const App = @import("../App.zig");
const gfx = @import("../gfx.zig");
const Scene = @import("../Scene.zig");
const Camera = @import("../Camera.zig");
const m = @import("math");
const dvui = @import("dvui");
const Plane = @import("../geom/Plane.zig");
const Mesh = @import("../gfx/mesh.zig").Mesh;
const PlaneMesh = Mesh(Vertex);
const PlaneGen = @import("../gfx/PlaneGen.zig");

alloc: Allocator,
pipelines: gfx.pipeline.Pipelines,
mesh: PlaneMesh,
uniform: Uniform,
dirty: bool = false,
plane_gen: PlaneGen,

// Ui
quad_count: u32,
amplitude: f32 = 0.05,
frequency: f32 = 1.5,
rebuild: bool = false,
regen: bool = false,

const Self = @This();
const INIT_QUAD_COUNT = 1;

const Vertex = extern struct { x: f32, y: f32, z: f32, nx: f32, ny: f32, nz: f32 };

const Uniform = extern struct {
    mvp: m.Mat4 = .zero,
    model: m.Mat4 = .zero,
};

const LightUniform = extern struct {
    dir: m.Vec3,
    ambient: f32,
    color: m.Vec3,
    _p: f32 = 0,
};

comptime {
    std.debug.assert(@sizeOf(Uniform) % 16 == 0);
    std.debug.assert(@sizeOf(LightUniform) % 16 == 0);
}

pub fn init(alloc: Allocator, device: *c.SDL_GPUDevice, tex_format: c.SDL_GPUTextureFormat, depth_format: c.SDL_GPUTextureFormat) Error!Self {
    var pipelines = try gfx.pipeline.Pipelines.init(alloc, device, "plane", .{
        .tex_format = tex_format,
        .depth_format = depth_format,
        .cull_mode = c.SDL_GPU_CULLMODE_NONE,
        .vert_buffers = &.{
            .{ .pitch = @sizeOf(Vertex), .slot = 0, .input_rate = c.SDL_GPU_VERTEXINPUTRATE_VERTEX, .instance_step_rate = 0 },
        },
        .attrs = &.{
            .{ .buffer_slot = 0, .location = 0, .format = c.SDL_GPU_VERTEXELEMENTFORMAT_FLOAT3, .offset = 0 },
            .{ .buffer_slot = 0, .location = 1, .format = c.SDL_GPU_VERTEXELEMENTFORMAT_FLOAT3, .offset = 3 * @sizeOf(f32) },
        },
    });
    errdefer pipelines.deinit(device);

    var plane = Plane.init(alloc, INIT_QUAD_COUNT);
    defer plane.deinit(alloc);

    const cmd = try errify(c.SDL_AcquireGPUCommandBuffer(device));

    const plane_gen = try PlaneGen.init(
        device,
        @embedFile("../shaders/msl/plane.comp.msl"),
        c.SDL_GPU_SHADERFORMAT_MSL,
        "main0",
    );

    const mesh = try plane_gen.createMesh(
        Vertex,
        alloc,
        device,
        cmd,
        .{ .quads = INIT_QUAD_COUNT, .amplitude = 1, .frequency = 1 },
    );

    try errify(c.SDL_SubmitGPUCommandBuffer(cmd));

    return .{
        .alloc = alloc,
        .pipelines = pipelines,
        .mesh = mesh,
        .uniform = .{},
        .quad_count = INIT_QUAD_COUNT,
        .plane_gen = plane_gen,
    };
}

fn settings(self: *const Self) PlaneGen.Settings {
    return .{ .quads = self.quad_count, .amplitude = self.amplitude, .frequency = self.frequency };
}

fn update(s: *anyopaque, device: *c.SDL_GPUDevice, cmd: *c.SDL_GPUCommandBuffer, cam: *const Camera, state: Scene.State) Error!void {
    const self: *Self = @ptrCast(@alignCast(s));

    if (self.rebuild) {
        self.rebuild = false;
        self.regen = false;
        const new_mesh = try self.plane_gen.createMesh(Vertex, self.alloc, device, cmd, self.settings());
        self.mesh.deinit(device);
        self.mesh = new_mesh;
    } else if (self.regen) {
        self.regen = false;
        self.plane_gen.dispatch(cmd, self.mesh.vertex, self.settings());
    }

    self.uniform = .{
        .mvp = state.arcball.rotation.toMat4().mul(cam.view).mul(cam.proj),
        .model = state.arcball.rotation.toMat4(),
    };
}

fn draw(s: *anyopaque, render_pass: *c.SDL_GPURenderPass, cmd: *c.SDL_GPUCommandBuffer, config: Scene.State) Error!void {
    const self: *Self = @ptrCast(@alignCast(s));

    if (config.wireframe) {
        c.SDL_BindGPUGraphicsPipeline(render_pass, self.pipelines.line);
    } else {
        c.SDL_BindGPUGraphicsPipeline(render_pass, self.pipelines.fill);
    }

    c.SDL_PushGPUVertexUniformData(cmd, 0, &self.uniform, @sizeOf(Uniform));
    c.SDL_PushGPUFragmentUniformData(
        cmd,
        0,
        &LightUniform{
            .dir = m.Vec3.new(0.5, 1.0, 0.3).normalize(),
            .ambient = 0.05,
            .color = .new(1.0, 0.83, 0.4),
        },
        @sizeOf(LightUniform),
    );

    self.mesh.draw(render_pass);
}

fn drawUi(s: *anyopaque) void {
    const self: *Self = @ptrCast(@alignCast(s));

    var float = dvui.floatingWindow(@src(), .{}, .{ .max_size_content = .{ .w = 400, .h = 400 } });
    defer float.deinit();

    float.dragAreaSet(dvui.windowHeader(.{ .title = "Floating Window" }));

    var scroll = dvui.scrollArea(@src(), .{}, .{ .expand = .both });
    defer scroll.deinit();

    {
        var count: f32 = @floatFromInt(self.quad_count);
        const box = dvui.box(@src(), .{ .dir = .horizontal }, .{});
        defer box.deinit();

        dvui.label(@src(), "quad count", .{}, .{});
        if (dvui.sliderEntry(@src(), "{d}", .{ .value = &count, .min = 1, .max = 100, .interval = 1 }, .{})) {
            self.rebuild = true;
            self.quad_count = @intFromFloat(count);
        }
    }

    if (dvui.sliderEntry(@src(), "amplitude: {d:0.3}", .{ .value = &self.amplitude, .min = 0, .max = 0.3, .interval = 0.005 }, .{})) {
        self.regen = true;
    }
    if (dvui.sliderEntry(@src(), "frequency: {d:0.2}", .{ .value = &self.frequency, .min = 0.5, .max = 8, .interval = 0.1 }, .{})) {
        self.regen = true;
    }
}

fn deinit(s: *anyopaque, alloc: Allocator, device: *c.SDL_GPUDevice) void {
    const self: *Self = @ptrCast(@alignCast(s));

    self.mesh.deinit(device);
    self.pipelines.deinit(device);
    self.plane_gen.deinit(device);
    alloc.destroy(self);
}

pub fn scene(self: *Self) Scene {
    return .{
        .ptr = self,
        .vtable = &.{
            .update = update,
            .draw = draw,
            .drawUi = drawUi,
            .deinit = deinit,
        },
    };
}
