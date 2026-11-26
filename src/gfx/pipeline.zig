const std = @import("std");
const Allocator = std.mem.Allocator;
const c = @import("c");
const utils = @import("../utils.zig");
const errify = utils.errify;
const Error = utils.Error;
const Shader = @import("Shader.zig");

pub const Desc = struct {
    attrs: []const c.SDL_GPUVertexAttribute,
    vert_buffers: []const c.SDL_GPUVertexBufferDescription,
    tex_format: c.SDL_GPUTextureFormat,
    depth_format: c.SDL_GPUTextureFormat,
    fill_mode: c.SDL_GPUFillMode = c.SDL_GPU_FILLMODE_FILL,
    cull_mode: c.SDL_GPUCullMode = c.SDL_GPU_CULLMODE_BACK,
    enable_depth_test: bool = true,
    enable_depth_write: bool = true,
};

pub fn create(
    alloc: Allocator,
    device: *c.SDL_GPUDevice,
    comptime shader_name: []const u8,
    desc: Desc,
) Error!*c.SDL_GPUGraphicsPipeline {
    var shader = try Shader.init(device, alloc, shader_name);
    defer shader.deinit(device);

    var color_target = std.mem.zeroes(c.SDL_GPUColorTargetDescription);
    color_target.format = desc.tex_format;
    color_target.blend_state = std.mem.zeroes(c.SDL_GPUColorTargetBlendState);

    var info = std.mem.zeroes(c.SDL_GPUGraphicsPipelineCreateInfo);
    info.vertex_shader = shader.vert;
    info.fragment_shader = shader.frag;
    info.primitive_type = c.SDL_GPU_PRIMITIVETYPE_TRIANGLELIST;

    info.vertex_input_state = .{
        .vertex_buffer_descriptions = desc.vert_buffers.ptr,
        .num_vertex_buffers = @intCast(desc.vert_buffers.len),
        .vertex_attributes = desc.attrs.ptr,
        .num_vertex_attributes = @intCast(desc.attrs.len),
    };

    var target_info = std.mem.zeroes(c.SDL_GPUGraphicsPipelineTargetInfo);
    target_info.num_color_targets = 1;
    target_info.color_target_descriptions = &color_target;
    target_info.has_depth_stencil_target = desc.enable_depth_test;
    target_info.depth_stencil_format = desc.depth_format;
    info.target_info = target_info;

    var depth_state = std.mem.zeroes(c.SDL_GPUDepthStencilState);
    depth_state.enable_depth_test = desc.enable_depth_test;
    depth_state.enable_depth_write = desc.enable_depth_write;
    depth_state.compare_op = c.SDL_GPU_COMPAREOP_LESS;
    info.depth_stencil_state = depth_state;

    var raster_state = std.mem.zeroes(c.struct_SDL_GPURasterizerState);
    raster_state.fill_mode = desc.fill_mode;
    raster_state.cull_mode = desc.cull_mode;
    raster_state.front_face = c.SDL_GPU_FRONTFACE_COUNTER_CLOCKWISE;
    info.rasterizer_state = raster_state;

    var multisample_state = std.mem.zeroes(c.struct_SDL_GPUMultisampleState);
    multisample_state.sample_count = c.SDL_GPU_SAMPLECOUNT_1;
    info.multisample_state = multisample_state;

    return errify(c.SDL_CreateGPUGraphicsPipeline(device, &info));
}

pub fn createCompute(
    device: *c.SDL_GPUDevice,
    comptime name: []const u8,
    buf_count: u32,
    uniform_count: u32,
    group: u32,
) Error!*c.SDL_GPUComputePipeline {
    var info = std.mem.zeroes(c.SDL_GPUComputePipelineCreateInfo);
    const code = @embedFile(comptime Shader.getPath(name, Shader.extension, .comp));
    info.code = code;
    info.code_size = code.len;
    info.entrypoint = Shader.entrypoint;
    info.format = Shader.format;
    info.num_readwrite_storage_buffers = buf_count;
    info.num_uniform_buffers = uniform_count;
    info.threadcount_x = group;
    info.threadcount_y = group;
    info.threadcount_z = 1;

    return errify(c.SDL_CreateGPUComputePipeline(device, &info));
}

pub const Pipelines = struct {
    fill: *c.SDL_GPUGraphicsPipeline,
    line: *c.SDL_GPUGraphicsPipeline,

    pub fn init(
        alloc: Allocator,
        device: *c.SDL_GPUDevice,
        comptime shader_name: []const u8,
        common_desc: Desc,
    ) Error!Pipelines {
        var desc = common_desc;
        desc.fill_mode = c.SDL_GPU_FILLMODE_FILL;

        const pipeline_fill = try create(alloc, device, shader_name, desc);

        desc.fill_mode = c.SDL_GPU_FILLMODE_LINE;
        const pipeline_line = try create(alloc, device, shader_name, desc);

        return .{ .fill = pipeline_fill, .line = pipeline_line };
    }

    pub fn deinit(self: *Pipelines, device: *c.SDL_GPUDevice) void {
        c.SDL_ReleaseGPUGraphicsPipeline(device, self.fill);
        c.SDL_ReleaseGPUGraphicsPipeline(device, self.line);
    }
};
