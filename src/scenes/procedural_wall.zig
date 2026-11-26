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
const Mesh = @import("../gfx/Mesh.zig").Mesh;
const Markers = @import("../gfx/Markers.zig");
const Vertex = @import("../geom/vertex.zig").Vertex;

alloc: Allocator,
pipelines: gfx.pipeline.Pipelines,
// markers: Markers,
plane_mesh: Mesh(Vertex),

uniforms: Uniform = .{},

// UI
dirty: bool = false,

const Self = @This();

const Uniform = extern struct {
    mvp: m.Mat4 = .zero,
    model: m.Mat4 = .zero,
    /// x = aspect, y = marker radius (NDC), z = depth bias
    marker: [4]f32 = @splat(0),
};
comptime {
    std.debug.assert(@sizeOf(Uniform) % 16 == 0);
}

const cube_sphere_vert_buf = [_]c.SDL_GPUVertexBufferDescription{.{
    .slot = 0,
    .input_rate = c.SDL_GPU_VERTEXINPUTRATE_VERTEX,
    .pitch = @sizeOf(Vertex),
    .instance_step_rate = 0,
}};
const cube_sphere_attrs = [_]c.SDL_GPUVertexAttribute{
    .{ .buffer_slot = 0, .location = 0, .format = c.SDL_GPU_VERTEXELEMENTFORMAT_FLOAT3, .offset = 0 },
    .{ .buffer_slot = 0, .location = 1, .format = c.SDL_GPU_VERTEXELEMENTFORMAT_FLOAT4, .offset = 3 * @sizeOf(f32) },
};

pub fn init(alloc: Allocator, device: *c.SDL_GPUDevice, tex_format: c.SDL_GPUTextureFormat, depth_format: c.SDL_GPUTextureFormat) Error!Self {
    var pipelines = try gfx.pipeline.Pipelines.init(alloc, device, "plane", .{
        .tex_format = tex_format,
        .depth_format = depth_format,
        .vert_buffers = &.{.{
            .slot = 0,
            .input_rate = c.SDL_GPU_VERTEXINPUTRATE_VERTEX,
            .pitch = @sizeOf(Vertex),
            .instance_step_rate = 0,
        }},
        .attrs = &.{
            .{ .buffer_slot = 0, .location = 0, .format = c.SDL_GPU_VERTEXELEMENTFORMAT_FLOAT3, .offset = 0 },
            .{ .buffer_slot = 0, .location = 1, .format = c.SDL_GPU_VERTEXELEMENTFORMAT_FLOAT3, .offset = 3 * @sizeOf(f32) },
        },
    });
    errdefer pipelines.deinit(device);

    // Copy
    const cmd = try errify(c.SDL_AcquireGPUCommandBuffer(device));

    var plane = Plane.init(alloc, 1);
    defer plane.deinit(alloc);
    var plane_mesh = try Mesh(Vertex).create(device, cmd, plane.vertices, plane.indices);
    errdefer plane_mesh.deinit(device);

    // const markers = try Markers.init(alloc, device, cmd, tex_format, depth_format, Vertex, @offsetOf(Vertex, "x"));
    // errdefer markers.deinit(device);

    try errify(c.SDL_SubmitGPUCommandBuffer(cmd));

    return .{
        .alloc = alloc,
        .pipelines = pipelines,
        .plane_mesh = plane_mesh,
        // .markers = markers,
    };
}

fn update(s: *anyopaque, device: *c.SDL_GPUDevice, cmd: *c.SDL_GPUCommandBuffer, cam: *const Camera, state: Scene.State) Error!void {
    _ = state; // autofix
    _ = device; // autofix
    _ = cmd; // autofix
    const self: *Self = @ptrCast(@alignCast(s));

    if (self.dirty) {
        self.dirty = false;
    }

    self.uniforms = .{
        .mvp = cam.view.mul(cam.proj),
        .model = .identity,
        .marker = .{ cam.aspect, 0.008, 0.0005, 0 },
    };
}

fn draw(s: *anyopaque, render_pass: *c.SDL_GPURenderPass, cmd: *c.SDL_GPUCommandBuffer, config: Scene.State) Error!void {
    const self: *Self = @ptrCast(@alignCast(s));

    if (config.wireframe) {
        c.SDL_BindGPUGraphicsPipeline(render_pass, self.pipelines.line);
    } else {
        c.SDL_BindGPUGraphicsPipeline(render_pass, self.pipelines.fill);
    }

    c.SDL_PushGPUVertexUniformData(cmd, 0, &self.uniforms, @sizeOf(Uniform));

    // Binds its own pipeline
    // if (self.show_points) {
    // self.markers.draw(render_pass, self.mesh.vertex, self.mesh.vertex_count);
    // }
}

fn drawUi(s: *anyopaque) void {
    const self: *Self = @ptrCast(@alignCast(s));
    _ = self; // autofix

    const win = dvui.windowRect();
    const w: f32 = 400;
    const h: f32 = 400;
    const margin: f32 = 20;

    var float = dvui.floatingWindow(@src(), .{}, .{
        .rect = .{ .x = win.w - w - margin, .y = 100 + margin },
        .max_size_content = .{ .w = w, .h = h },
    });
    defer float.deinit();

    float.dragAreaSet(dvui.windowHeader(.{ .title = "Floating Window" }));

    var scroll = dvui.scrollArea(@src(), .{}, .{ .expand = .both });
    defer scroll.deinit();
}

fn deinit(s: *anyopaque, alloc: Allocator, device: *c.SDL_GPUDevice) void {
    const self: *Self = @ptrCast(@alignCast(s));

    // self.markers.deinit(device);
    self.pipelines.deinit(device);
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
