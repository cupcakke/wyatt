const std = @import("std");
const cuda = @import("cuda_bindings.zig");
const gpu_enabled: bool = @import("build_options").gpu_acceleration;

pub const GemmPrecision = enum {
    fp16_fp32,
    fp32_fp32,
};

pub const TensorCoreBackend = struct {
    handle: cuda.cublasHandle_t = null,
    stream: cuda.cudaStream_t = null,
    enabled: bool = false,

    const Self = @This();

    pub fn init(stream: cuda.cudaStream_t) Self {
        if (comptime !gpu_enabled) {
            return Self{ .handle = null, .stream = null, .enabled = false };
        }
        var handle: cuda.cublasHandle_t = null;
        if (cuda.cublasCreate_v2(&handle) != cuda.cublasStatus_t_success) {
            return Self{ .handle = null, .stream = null, .enabled = false };
        }
        if (handle) |h| {
            _ = cuda.cublasSetStream_v2(h, stream);
        }
        return Self{ .handle = handle, .stream = stream, .enabled = handle != null };
    }

    pub fn deinit(self: *Self) void {
        if (self.handle) |h| {
            _ = cuda.cublasDestroy_v2(h);
            self.handle = null;
        }
        self.enabled = false;
    }

    pub fn isEnabled(self: *const Self) bool {
        return self.enabled and self.handle != null;
    }

    pub fn sgemm(
        self: *Self,
        transa: cuda.cublasOperation_t,
        transb: cuda.cublasOperation_t,
        m: c_int,
        n: c_int,
        k: c_int,
        alpha: f32,
        A: ?*const anyopaque,
        lda: c_int,
        B: ?*const anyopaque,
        ldb: c_int,
        beta: f32,
        C: ?*anyopaque,
        ldc: c_int,
    ) cuda.CudaError!void {
        if (!self.isEnabled()) return cuda.CudaError.CublasInitFailed;
        const status = cuda.cublasSgemm_v2(
            self.handle,
            transa,
            transb,
            m, n, k,
            @constCast(&alpha),
            @ptrCast(@alignCast(A)),
            lda,
            @ptrCast(@alignCast(B)),
            ldb,
            @constCast(&beta),
            @ptrCast(@alignCast(C)),
            ldc,
        );
        try cuda.checkCublas(status);
    }
};
