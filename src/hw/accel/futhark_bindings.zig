const std = @import("std");
const _build_gpu_enabled: bool = blk: {
    const opts = @import("build_options");
    if (@hasDecl(opts, "gpu_acceleration")) break :blk opts.gpu_acceleration;
    break :blk false;
};
pub const struct_futhark_context_config = opaque {};
pub const struct_futhark_context = opaque {};
pub const struct_futhark_f16_1d = opaque {};
pub const struct_futhark_f16_2d = opaque {};
pub const struct_futhark_f16_3d = opaque {};
pub const struct_futhark_f32_1d = opaque {};
pub const struct_futhark_f32_2d = opaque {};
pub const struct_futhark_f32_3d = opaque {};
pub const struct_futhark_u64_1d = opaque {};
pub const struct_futhark_i64_1d = opaque {};
pub const struct_futhark_opaque_tup5_training_step = opaque {};
pub const struct_futhark_opaque_tup3_grad_full = opaque {};
pub const struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32 = opaque {};
pub const struct_futhark_opaque_tup3_spectral = struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32;
pub const struct_futhark_opaque_tup7_graph_encode = opaque {};
pub const struct_futhark_opaque_tup2_2d = opaque {};
pub const struct_futhark_opaque_tup2_3d_f16 = opaque {};
pub const struct_futhark_opaque_tup3_bmma = opaque {};
pub const struct_futhark_opaque_tup4_fused_backward = opaque {};
pub const GpuConfigurationError = error{GpuAccelerationDisabled};
pub extern "c" fn futhark_context_config_set_device(cfg: ?*struct_futhark_context_config, device: [*:0]const u8) void;
pub extern "c" fn futhark_context_config_set_default_group_size(cfg: ?*struct_futhark_context_config, size: c_int) void;
pub extern "c" fn futhark_context_config_set_default_num_groups(cfg: ?*struct_futhark_context_config, num: c_int) void;
pub extern "c" fn futhark_context_config_set_default_tile_size(cfg: ?*struct_futhark_context_config, size: c_int) void;
pub extern "c" fn futhark_context_config_set_cache_file(cfg: ?*struct_futhark_context_config, path: [*:0]const u8) void;
pub fn configureGpuContext(
    cfg: ?*struct_futhark_context_config,
    cache_file: ?[*:0]const u8,
) GpuConfigurationError!void {
    if (comptime _build_gpu_enabled) {
        futhark_context_config_set_device(cfg, "");
        futhark_context_config_set_default_group_size(cfg, 256);
        futhark_context_config_set_default_num_groups(cfg, 4096);
        futhark_context_config_set_default_tile_size(cfg, 128);
        if (cache_file) |path| futhark_context_config_set_cache_file(cfg, path);
        const cache_env = std.posix.getenv("JAIDE_FUTHARK_CACHE");
        if (cache_env == null) {
            std.posix.setenv("JAIDE_FUTHARK_CACHE", "/tmp/jaide_futhark_cache", 0) catch {};
        }
        std.posix.setenv("FUTHARK_CUDA_ARCH", "sm_100a", 0) catch {};
        std.posix.setenv("FUTHARK_CUDA_FLAGS", "-arch=sm_100a -gencode=arch=compute_100a,code=sm_100a", 0) catch {};
        return;
    }
    return error.GpuAccelerationDisabled;
}
pub extern "c" fn futhark_context_config_new() ?*struct_futhark_context_config;
pub extern "c" fn futhark_context_config_free(cfg: ?*struct_futhark_context_config) void;
pub extern "c" fn futhark_context_new(cfg: ?*struct_futhark_context_config) ?*struct_futhark_context;
pub extern "c" fn futhark_context_free(ctx: ?*struct_futhark_context) void;
pub extern "c" fn futhark_context_sync(ctx: ?*struct_futhark_context) c_int;
pub extern "c" fn futhark_context_get_error(ctx: ?*struct_futhark_context) ?[*:0]const u8;
pub extern "c" fn futhark_context_clear_caches(ctx: ?*struct_futhark_context) c_int;
pub extern "c" fn futhark_new_f16_1d(ctx: ?*struct_futhark_context, data: ?[*]const u16, dim0: i64) ?*struct_futhark_f16_1d;
pub extern "c" fn futhark_new_f16_2d(ctx: ?*struct_futhark_context, data: ?[*]const u16, dim0: i64, dim1: i64) ?*struct_futhark_f16_2d;
pub extern "c" fn futhark_new_f16_3d(ctx: ?*struct_futhark_context, data: ?[*]const u16, dim0: i64, dim1: i64, dim2: i64) ?*struct_futhark_f16_3d;
pub extern "c" fn futhark_new_f16_2d_from_f32(ctx: ?*struct_futhark_context, data: ?[*]const f32, dim0: i64, dim1: i64) ?*struct_futhark_f16_2d;
pub extern "c" fn futhark_new_f16_3d_from_f32(ctx: ?*struct_futhark_context, data: ?[*]const f32, dim0: i64, dim1: i64, dim2: i64) ?*struct_futhark_f16_3d;
pub extern "c" fn futhark_free_f16_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_1d) c_int;
pub extern "c" fn futhark_free_f16_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_2d) c_int;
pub extern "c" fn futhark_free_f16_3d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_3d) c_int;
pub extern "c" fn futhark_values_f16_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_1d, data: ?[*]u16) c_int;
pub extern "c" fn futhark_values_f16_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_2d, data: ?[*]u16) c_int;
pub extern "c" fn futhark_values_f16_3d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_3d, data: ?[*]u16) c_int;
pub extern "c" fn futhark_values_f16_2d_to_f32(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_2d, data: ?[*]f32) c_int;
pub extern "c" fn futhark_values_f16_3d_to_f32(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_3d, data: ?[*]f32) c_int;
pub extern "c" fn futhark_values_raw_f16_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_1d) ?*anyopaque;
pub extern "c" fn futhark_values_raw_f16_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_2d) ?*anyopaque;
pub extern "c" fn futhark_values_raw_f16_3d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_3d) ?*anyopaque;
pub extern "c" fn futhark_values_raw_f32_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_1d) ?*anyopaque;
pub extern "c" fn futhark_values_raw_f32_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_2d) ?*anyopaque;
pub extern "c" fn futhark_values_raw_f32_3d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_3d) ?*anyopaque;
pub extern "c" fn futhark_values_raw_u64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_u64_1d) ?*anyopaque;
pub extern "c" fn futhark_values_raw_i64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_i64_1d) ?*anyopaque;
pub extern "c" fn futhark_shape_f16_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_1d, dims: ?[*]i64) c_int;
pub extern "c" fn futhark_shape_f16_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f16_2d, dims: ?[*]i64) c_int;
pub extern "c" fn futhark_shape_f32_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_1d, dims: ?[*]i64) c_int;
pub extern "c" fn futhark_shape_f32_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_2d, dims: ?[*]i64) c_int;
pub extern "c" fn futhark_shape_u64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_u64_1d, dims: ?[*]i64) c_int;
pub extern "c" fn futhark_shape_i64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_i64_1d, dims: ?[*]i64) c_int;
pub extern "c" fn futhark_new_f32_1d(ctx: ?*struct_futhark_context, data: ?[*]const f32, dim0: i64) ?*struct_futhark_f32_1d;
pub extern "c" fn futhark_new_f32_2d(ctx: ?*struct_futhark_context, data: ?[*]const f32, dim0: i64, dim1: i64) ?*struct_futhark_f32_2d;
pub extern "c" fn futhark_new_f32_3d(ctx: ?*struct_futhark_context, data: ?[*]const f32, dim0: i64, dim1: i64, dim2: i64) ?*struct_futhark_f32_3d;
pub extern "c" fn futhark_new_u64_1d(ctx: ?*struct_futhark_context, data: ?[*]const u64, dim0: i64) ?*struct_futhark_u64_1d;
pub extern "c" fn futhark_new_i64_1d(ctx: ?*struct_futhark_context, data: ?[*]const i64, dim0: i64) ?*struct_futhark_i64_1d;
pub extern "c" fn futhark_free_f32_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_1d) void;
pub extern "c" fn futhark_free_f32_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_2d) void;
pub extern "c" fn futhark_free_f32_3d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_3d) void;
pub extern "c" fn futhark_free_u64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_u64_1d) void;
pub extern "c" fn futhark_free_i64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_i64_1d) void;
pub extern "c" fn futhark_values_f32_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_1d, data: ?[*]f32) c_int;
pub extern "c" fn futhark_values_f32_2d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_2d, data: ?[*]f32) c_int;
pub extern "c" fn futhark_values_f32_3d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_f32_3d, data: ?[*]f32) c_int;
pub extern "c" fn futhark_values_u64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_u64_1d, data: ?[*]u64) c_int;
pub extern "c" fn futhark_values_i64_1d(ctx: ?*struct_futhark_context, arr: ?*struct_futhark_i64_1d, data: ?[*]i64) c_int;
pub extern "c" fn futhark_entry_matmul(ctx: ?*struct_futhark_context, out: ?*?*struct_futhark_f32_2d, a: ?*struct_futhark_f32_2d, b: ?*struct_futhark_f32_2d) c_int;
pub extern "c" fn futhark_entry_batch_matmul(ctx: ?*struct_futhark_context, out: ?*?*struct_futhark_f32_3d, a: ?*struct_futhark_f32_3d, b: ?*struct_futhark_f32_3d) c_int;
pub extern "c" fn futhark_entry_dot(ctx: ?*struct_futhark_context, out: ?*f32, a: ?*struct_futhark_f32_1d, b: ?*struct_futhark_f32_1d) c_int;
pub extern "c" fn futhark_entry_clip_fisher(ctx: ?*struct_futhark_context, out: ?*?*struct_futhark_f32_1d, fisher: ?*struct_futhark_f32_1d, clip_val: f32) c_int;
pub extern "c" fn futhark_entry_reduce_gradients(ctx: ?*struct_futhark_context, out: ?*?*struct_futhark_f32_1d, gradients: ?*struct_futhark_f32_2d) c_int;
pub extern "c" fn futhark_entry_rank_segments(ctx: ?*struct_futhark_context, out: ?*?*struct_futhark_f32_1d, query_hash: u64, segment_hashes: ?*struct_futhark_u64_1d, base_scores: ?*struct_futhark_f32_1d) c_int;
pub extern "c" fn futhark_entry_rsf_forward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    input: ?*struct_futhark_f16_2d,
    weights_s: ?*struct_futhark_f16_2d,
    weights_t: ?*struct_futhark_f16_2d,
    clip_min: u16,
    clip_max: u16,
) c_int;
pub extern "c" fn futhark_entry_rsf_backward(
    ctx: ?*struct_futhark_context,
    out_grad_ws: ?*?*struct_futhark_f16_2d,
    out_grad_wt: ?*?*struct_futhark_f16_2d,
    input: ?*struct_futhark_f16_2d,
    grad_output: ?*struct_futhark_f16_2d,
    weights_s: ?*struct_futhark_f16_2d,
    weights_t: ?*struct_futhark_f16_2d,
    clip_min: u16,
    clip_max: u16,
) c_int;
pub extern "c" fn futhark_entry_scale_weights_inplace(ctx: ?*struct_futhark_context, out: ?*?*struct_futhark_f16_2d, weights: ?*struct_futhark_f16_2d, scale: u16) c_int;
pub extern "c" fn futhark_entry_scale_matrix_f16(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    values: ?*struct_futhark_f16_2d,
    scale_factor: u16,
) c_int;
pub extern "c" fn futhark_free_opaque_tup5_arr2d_f16_arr2d_f16_arr2d_f16_arr2d_f16_f16(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup5_training_step,
) c_int;
pub extern "c" fn futhark_project_opaque_tup5_arr2d_f16_arr2d_f16_arr2d_f16_arr2d_f16_f16_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup5_training_step,
) c_int;
pub extern "c" fn futhark_project_opaque_tup5_arr2d_f16_arr2d_f16_arr2d_f16_arr2d_f16_f16_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup5_training_step,
) c_int;
pub extern "c" fn futhark_project_opaque_tup5_arr2d_f16_arr2d_f16_arr2d_f16_arr2d_f16_f16_2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup5_training_step,
) c_int;
pub extern "c" fn futhark_project_opaque_tup5_arr2d_f16_arr2d_f16_arr2d_f16_arr2d_f16_f16_3(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup5_training_step,
) c_int;
pub extern "c" fn futhark_project_opaque_tup5_arr2d_f16_arr2d_f16_arr2d_f16_arr2d_f16_f16_4(
    ctx: ?*struct_futhark_context,
    out: ?*u16,
    obj: ?*const struct_futhark_opaque_tup5_training_step,
) c_int;
pub extern "c" fn futhark_entry_training_step(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup5_training_step,
    in0_inputs: ?*const struct_futhark_f16_3d,
    in1_targets: ?*const struct_futhark_f16_3d,
    in2_weights_s: ?*const struct_futhark_f16_2d,
    in3_weights_t: ?*const struct_futhark_f16_2d,
    in4_velocity_s: ?*const struct_futhark_f16_2d,
    in5_velocity_t: ?*const struct_futhark_f16_2d,
    in6_lr: u16,
    in7_momentum: u16,
    in8_clip_min: u16,
    in9_clip_max: u16,
) c_int;
pub extern "c" fn futhark_entry_batch_forward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    in0_inputs: ?*const struct_futhark_f16_3d,
    in1_weights_s: ?*const struct_futhark_f16_2d,
    in2_weights_t: ?*const struct_futhark_f16_2d,
    in3_clip_min: u16,
    in4_clip_max: u16,
) c_int;
pub extern "c" fn futhark_entry_batch_compute_loss(
    ctx: ?*struct_futhark_context,
    out: ?*u16,
    in0_outputs: ?*const struct_futhark_f16_3d,
    in1_targets: ?*const struct_futhark_f16_3d,
) c_int;
pub extern "c" fn futhark_entry_compute_initial_grad_l2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    in0_outputs: ?*const struct_futhark_f16_3d,
    in1_targets: ?*const struct_futhark_f16_3d,
) c_int;
pub extern "c" fn futhark_entry_batch_compute_loss_masked(
    ctx: ?*struct_futhark_context,
    out: ?*u16,
    in0_outputs: ?*const struct_futhark_f16_3d,
    in1_targets: ?*const struct_futhark_f16_3d,
    in2_lengths: ?*const struct_futhark_i64_1d,
) c_int;
pub extern "c" fn futhark_entry_compute_initial_grad_l2_masked(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    in0_outputs: ?*const struct_futhark_f16_3d,
    in1_targets: ?*const struct_futhark_f16_3d,
    in2_lengths: ?*const struct_futhark_i64_1d,
) c_int;
pub extern "c" fn futhark_entry_batch_add_reconstruction_delta_masked(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    in0_forward_delta: ?*const struct_futhark_f16_3d,
    in1_reconstructed: ?*const struct_futhark_f16_3d,
    in2_original: ?*const struct_futhark_f16_3d,
    in3_lengths: ?*const struct_futhark_i64_1d,
    in4_alpha: u16,
    in5_forward_scale: u16,
) c_int;
pub extern "c" fn futhark_entry_batch_compute_reconstruction_loss_masked(
    ctx: ?*struct_futhark_context,
    out: ?*u16,
    in0_reconstructed: ?*const struct_futhark_f16_3d,
    in1_original: ?*const struct_futhark_f16_3d,
    in2_lengths: ?*const struct_futhark_i64_1d,
) c_int;
pub extern "c" fn futhark_entry_embedding_sum_squares(
    ctx: ?*struct_futhark_context,
    out: ?*f32,
    in0_source: ?*const struct_futhark_f16_2d,
) c_int;
pub extern "c" fn futhark_entry_batch_gradients_full(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup3_grad_full,
    in0_inputs: ?*const struct_futhark_f16_3d,
    in1_grad_outputs: ?*const struct_futhark_f16_3d,
    in2_weights_s: ?*const struct_futhark_f16_2d,
    in3_weights_t: ?*const struct_futhark_f16_2d,
    in4_clip_min: u16,
    in5_clip_max: u16,
) c_int;
pub extern "c" fn futhark_entry_batch_gradients_full_fused_sfd(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup4_fused_backward,
    in0_grad_outputs: ?*const struct_futhark_f16_3d,
    in1_outputs: ?*const struct_futhark_f16_3d,
    in2_weights_s: ?*const struct_futhark_f16_2d,
    in3_weights_t: ?*const struct_futhark_f16_2d,
    in4_velocity_s: ?*const struct_futhark_f16_2d,
    in5_velocity_t: ?*const struct_futhark_f16_2d,
    in6_fisher_s: ?*const struct_futhark_f16_2d,
    in7_fisher_t: ?*const struct_futhark_f16_2d,
    in8_clip_min: u16,
    in9_clip_max: u16,
    in10_lr: u16,
    in11_momentum: u16,
    in12_eps: u16,
) c_int;
pub extern "c" fn futhark_entry_batch_gradients_full_smr_logdet(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup3_grad_full,
    in0_grad_outputs: ?*const struct_futhark_f16_3d,
    in1_outputs: ?*const struct_futhark_f16_3d,
    in2_weights_s: ?*const struct_futhark_f16_2d,
    in3_weights_t: ?*const struct_futhark_f16_2d,
    in4_clip_min: u16,
    in5_clip_max: u16,
) c_int;
pub extern "c" fn futhark_entry_fused_forward_loss_recon_backward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup3_grad_full,
    in0_inputs: ?*const struct_futhark_f16_3d,
    in1_targets: ?*const struct_futhark_f16_3d,
    in2_original: ?*const struct_futhark_f16_3d,
    in3_weights_s: ?*const struct_futhark_f16_2d,
    in4_weights_t: ?*const struct_futhark_f16_2d,
    in5_lengths: ?*const struct_futhark_i64_1d,
    in6_clip_min: u16,
    in7_clip_max: u16,
    in8_alpha: u16,
) c_int;
pub extern "c" fn futhark_free_opaque_tup3_arr2d_f16_arr2d_f16_arr3d_f16(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup3_grad_full,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_arr2d_f16_arr2d_f16_arr3d_f16_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup3_grad_full,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_arr2d_f16_arr2d_f16_arr3d_f16_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup3_grad_full,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_arr2d_f16_arr2d_f16_arr3d_f16_2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    obj: ?*const struct_futhark_opaque_tup3_grad_full,
) c_int;
pub extern "c" fn futhark_entry_sfd_update_mat(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup2_2d,
    in0_weights: ?*const struct_futhark_f16_2d,
    in1_gradients: ?*const struct_futhark_f16_2d,
    in2_lr: u16,
    in3_momentum: u16,
    in4_velocity: ?*const struct_futhark_f16_2d,
) c_int;
pub extern "c" fn futhark_entry_oftb_forward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    inputs: ?*const struct_futhark_f16_3d,
) c_int;
pub extern "c" fn futhark_entry_oftb_backward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    grad_outputs: ?*const struct_futhark_f16_3d,
) c_int;
pub extern "c" fn futhark_entry_batch_oftb_forward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    inputs: ?*const struct_futhark_f16_3d,
) c_int;
pub extern "c" fn futhark_entry_batch_oftb_backward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    grad_outputs: ?*const struct_futhark_f16_3d,
) c_int;
pub extern "c" fn futhark_entry_batch_rsf_inverse(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    in0_outputs: ?*const struct_futhark_f16_3d,
    in1_weights_s: ?*const struct_futhark_f16_2d,
    in2_weights_t: ?*const struct_futhark_f16_2d,
    in3_clip_min: u16,
    in4_clip_max: u16,
) c_int;
pub extern "c" fn futhark_entry_embedding_forward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    tokens: ?*const struct_futhark_i64_1d,
    weight: ?*const struct_futhark_f16_2d,
) c_int;
pub extern "c" fn futhark_entry_embedding_backward(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    tokens: ?*const struct_futhark_i64_1d,
    grad_output: ?*const struct_futhark_f16_2d,
    grad_weight: ?*const struct_futhark_f16_2d,
) c_int;
pub extern "c" fn futhark_entry_embedding_forward_padded(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    tokens: ?*const struct_futhark_i64_1d,
    lengths: ?*const struct_futhark_i64_1d,
    positions: ?*const struct_futhark_i64_1d,
    weight: ?*const struct_futhark_f16_2d,
) c_int;
pub extern "c" fn futhark_entry_embedding_backward_padded(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    tokens: ?*const struct_futhark_i64_1d,
    lengths: ?*const struct_futhark_i64_1d,
    grad_output: ?*const struct_futhark_f16_3d,
    grad_weight: ?*const struct_futhark_f16_2d,
    clip_norm: f32,
) c_int;
pub extern "c" fn futhark_entry_embedding_update(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    weight: ?*const struct_futhark_f16_2d,
    grad_weight: ?*const struct_futhark_f16_2d,
    lr: u16,
) c_int;
pub extern "c" fn futhark_free_opaque_tup2_arr2d_f16_arr2d_f16(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup2_2d,
) c_int;
pub extern "c" fn futhark_project_opaque_tup2_arr2d_f16_arr2d_f16_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup2_2d,
) c_int;
pub extern "c" fn futhark_project_opaque_tup2_arr2d_f16_arr2d_f16_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup2_2d,
) c_int;
pub extern "c" fn futhark_entry_embedding_spectral_normalize(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32,
    weight: ?*const struct_futhark_f16_2d,
    u: ?*const struct_futhark_f32_1d,
    v: ?*const struct_futhark_f32_1d,
    power_iters: i64,
) c_int;
pub extern "c" fn futhark_free_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32_2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32,
) c_int;
pub inline fn futhark_free_opaque_tup3_spectral(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup3_spectral,
) c_int {
    return futhark_free_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32(ctx, obj);
}
pub inline fn futhark_project_opaque_tup3_spectral_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup3_spectral,
) c_int {
    return futhark_project_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32_0(ctx, out, obj);
}
pub inline fn futhark_project_opaque_tup3_spectral_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup3_spectral,
) c_int {
    return futhark_project_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32_1(ctx, out, obj);
}
pub inline fn futhark_project_opaque_tup3_spectral_2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup3_spectral,
) c_int {
    return futhark_project_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32_2(ctx, out, obj);
}
pub extern "c" fn futhark_entry_graph_batch_encode(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup7_graph_encode,
    in0: ?*const struct_futhark_u64_1d,
    in1: u64,
) c_int;
pub extern "c" fn futhark_entry_graph_bitmask_encode(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup3_bmma,
    in0: ?*const struct_futhark_u64_1d,
    in1: u64,
) c_int;
pub extern "c" fn futhark_entry_bmma_bitmask_propagate(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_u64_1d,
    in0: ?*const struct_futhark_u64_1d,
    in1: ?*const struct_futhark_u64_1d,
    in2: i64,
) c_int;
pub extern "c" fn futhark_free_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_project_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_u64_1d,
    obj: ?*const struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_project_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_project_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64_2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_project_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64_3(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_project_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64_4(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f32_1d,
    obj: ?*const struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_project_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64_5(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_i64_1d,
    obj: ?*const struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_project_opaque_tup7_arr1d_u64_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_f32_arr1d_i64_arr1d_i64_6(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_i64_1d,
    obj: ?*const struct_futhark_opaque_tup7_graph_encode,
) c_int;
pub extern "c" fn futhark_entry_sfd_update_all_layers(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup2_3d_f16,
    weights: ?*const struct_futhark_f16_3d,
    gradients: ?*const struct_futhark_f16_3d,
    lr: u16,
    momentum: u16,
    velocity: ?*const struct_futhark_f16_3d,
) c_int;
pub extern "c" fn futhark_free_opaque_tup2_arr3d_f16_arr3d_f16(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup2_3d_f16,
) c_int;
pub extern "c" fn futhark_project_opaque_tup2_arr3d_f16_arr3d_f16_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    obj: ?*const struct_futhark_opaque_tup2_3d_f16,
) c_int;
pub extern "c" fn futhark_project_opaque_tup2_arr3d_f16_arr3d_f16_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    obj: ?*const struct_futhark_opaque_tup2_3d_f16,
) c_int;
pub extern "c" fn futhark_entry_embedding_spectral_normalize_fast(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_opaque_tup3_arr2d_f16_arr1d_f32_arr1d_f32,
    weight: ?*const struct_futhark_f16_2d,
    u: ?*const struct_futhark_f32_1d,
    v: ?*const struct_futhark_f32_1d,
    power_iters: i64,
) c_int;
pub extern "c" fn futhark_free_opaque_tup4_fused_backward(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup4_fused_backward,
) c_int;
pub extern "c" fn futhark_project_opaque_tup4_fused_backward_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup4_fused_backward,
) c_int;
pub extern "c" fn futhark_project_opaque_tup4_fused_backward_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_2d,
    obj: ?*const struct_futhark_opaque_tup4_fused_backward,
) c_int;
pub extern "c" fn futhark_project_opaque_tup4_fused_backward_2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_f16_3d,
    obj: ?*const struct_futhark_opaque_tup4_fused_backward,
) c_int;
pub extern "c" fn futhark_project_opaque_tup4_fused_backward_3(
    ctx: ?*struct_futhark_context,
    out: ?*u16,
    obj: ?*const struct_futhark_opaque_tup4_fused_backward,
) c_int;
pub extern "c" fn futhark_free_opaque_tup3_bmma(
    ctx: ?*struct_futhark_context,
    obj: ?*struct_futhark_opaque_tup3_bmma,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_bmma_0(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_u64_1d,
    obj: ?*const struct_futhark_opaque_tup3_bmma,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_bmma_1(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_u64_1d,
    obj: ?*const struct_futhark_opaque_tup3_bmma,
) c_int;
pub extern "c" fn futhark_project_opaque_tup3_bmma_2(
    ctx: ?*struct_futhark_context,
    out: ?*?*struct_futhark_u64_1d,
    obj: ?*const struct_futhark_opaque_tup3_bmma,
) c_int;
