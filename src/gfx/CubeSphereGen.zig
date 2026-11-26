const std = @import("std");
const Allocator = std.mem.Allocator;
const c = @import("c");
const utils = @import("../utils.zig");
const errify = utils.errify;
const oom = utils.oom;
const Error = utils.Error;
const gfx = @import("../gfx.zig");
const mesh = @import("mesh.zig");
const Pipeline = @import("../gfx/pipeline.zig");

const Self = @This();

const Params = extern struct {
    quads: u32,
    side: u32,
    amplitude: f32,
    frequency: f32,
};

pub const Settings = struct {
    quads: u32,
    amplitude: f32,
    frequency: f32,
};

const GROUP = 8; // must match local_size_x / local_size_y in the shader

pipeline: *c.SDL_GPUComputePipeline,

pub fn init(device: *c.SDL_GPUDevice, comptime name: []const u8) Error!Self {
    return .{ .pipeline = try Pipeline.createCompute(device, name, 1, 1, GROUP) };
}

pub fn deinit(self: Self, device: *c.SDL_GPUDevice) void {
    c.SDL_ReleaseGPUComputePipeline(device, self.pipeline);
}

pub fn dispatch(self: Self, cmd: *c.SDL_GPUCommandBuffer, vertices: *c.SDL_GPUBuffer, s: Settings) void {
    const params: Params = .{
        .quads = s.quads,
        .side = s.quads + 1,
        .amplitude = s.amplitude,
        .frequency = s.frequency,
    };

    var binding = std.mem.zeroes(c.SDL_GPUStorageBufferReadWriteBinding);
    binding.buffer = vertices;
    binding.cycle = false;

    const pass = c.SDL_BeginGPUComputePass(cmd, null, 0, &binding, 1);
    defer c.SDL_EndGPUComputePass(pass);

    c.SDL_BindGPUComputePipeline(pass, self.pipeline);
    c.SDL_PushGPUComputeUniformData(cmd, 0, &params, @sizeOf(Params));

    const groups: u32 = (params.side + GROUP - 1) / GROUP;
    c.SDL_DispatchGPUCompute(pass, groups, groups, 6);
}

pub fn createMesh(
    self: Self,
    comptime V: type,
    alloc: Allocator,
    device: *c.SDL_GPUDevice,
    cmd: *c.SDL_GPUCommandBuffer,
    s: Settings,
) Error!mesh.Mesh(V) {
    std.debug.assert(s.quads > 0);

    const side: u32 = s.quads + 1;
    const vertex_count: u32 = side * side * 6;

    const vertex = try gfx.buffer.createComputeVertBuf(device, vertex_count * @sizeOf(V));
    errdefer c.SDL_ReleaseGPUBuffer(device, vertex);

    const indices = makeIndices(alloc, s.quads);
    defer alloc.free(indices);

    const index = try gfx.buffer.createIndexBuf(device, @intCast(@sizeOf(u32) * indices.len));
    errdefer c.SDL_ReleaseGPUBuffer(device, index);
    try mesh.upload(device, cmd, &.{
        .{ .dst = index, .bytes = std.mem.sliceAsBytes(indices) },
    });

    self.dispatch(cmd, vertex, s);

    return .{
        .vertex = vertex,
        .index = index,
        .vertex_count = vertex_count,
        .index_count = @intCast(indices.len),
    };
}

fn makeIndices(alloc: Allocator, quads: u32) []u32 {
    const side: u32 = quads + 1;
    var indices = std.ArrayList(u32).initCapacity(alloc, quads * quads * 6 * 6) catch oom();

    for (0..6) |face| {
        const vbase = face * side * side;

        for (0..quads) |y| {
            for (0..quads) |x| {
                const i: u32 = @intCast(vbase + y * side + x);
                indices.appendSliceAssumeCapacity(&.{
                    i,     i + 1,        i + side,
                    i + 1, i + side + 1, i + side,
                });
            }
        }
    }

    return indices.toOwnedSlice(alloc) catch oom();
}
