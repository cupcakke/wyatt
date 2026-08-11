let matmul_f16 [m][n][k] (a: [m][k]f16) (b: [k][n]f16) : *[m][n]f16 =
  let bt = transpose b
  in map (\a_row ->
    map (\b_col ->
      f16.sum (map2 (f16.*) a_row b_col)) bt) a

let matmul_f32 [m][n][k] (a: [m][k]f32) (b: [k][n]f32) : [m][n]f32 =
  let bt = transpose b
  in map (\a_row -> map (\b_col -> reduce (+) 0f32 (map2 (*) a_row b_col)) bt) a

entry rsf_forward [n][half] (input: [n][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16) : *[n][half*2]f16 =
  let d = half * 2
  in map (\row ->
    let x1 = map f32.f16 (row[0:half] :> [half]f16)
    let x2 = map f32.f16 (row[half:d] :> [half]f16)
    let scale = map (\j ->
      let sum = f32.f16 weights_s[j][half] + f32.sum (map2 (\w x -> f32.f16 w * x) (weights_s[j][0:half] :> [half]f16) x2)
      let clipped = f32.max (f32.f16 clip_min) (f32.min (f32.f16 clip_max) sum)
      in f32.exp clipped) (iota half)
    let y1 = map2 (*) x1 scale
    let trans = map (\j ->
      let value = f32.f16 weights_t[j][half] + f32.sum (map2 (\w x -> f32.f16 w * x) (weights_t[j][0:half] :> [half]f16) y1)
      in if f32.isnan value || f32.isinf value then 0f32 else value) (iota half)
    let y2 = map2 (+) x2 trans
    let output = map (\value ->
      let safe_value = if f32.isnan value || f32.isinf value then 0f32 else f32.max (-60000f32) (f32.min 60000f32 value)
      in f16.f32 safe_value) (y1 ++ y2)
    in output :> [half*2]f16) input

let rsf_backward_smr_core [half]
  (y_row: [half*2]f16) (g_row: [half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16)
  : ([half]f16, [half]f16, [half]f16, [half]f16, [half*2]f16, [half]f16, [half]f16) =
  let y1_f16 = y_row[0:half] :> [half]f16
  let y2_f16 = y_row[half:half*2] :> [half]f16
  let y1 = map f32.f16 y1_f16
  let y2 = map f32.f16 y2_f16
  let dy1 = map f32.f16 (g_row[0:half] :> [half]f16)
  let dy2 = map f32.f16 (g_row[half:half*2] :> [half]f16)
  let ws_body = map (\r -> map f32.f16 (r[0:half] :> [half]f16)) weights_s
  let ws_bias = map (\r -> f32.f16 r[half]) weights_s
  let wt_body = map (\r -> map f32.f16 (r[0:half] :> [half]f16)) weights_t
  let wt_bias = map (\r -> f32.f16 r[half]) weights_t
  let trans = map (\j ->
    ws_bias[j] + f32.sum (map2 (\w x -> w * x) wt_body[j] y1)
    ) (iota half)
  let _ = wt_bias
  let x2 = map2 (-) y2 (map (\j -> wt_bias[j] + f32.sum (map2 (\w x -> w * x) wt_body[j] y1)) (iota half))
  let pre_s = map (\j -> ws_bias[j] + f32.sum (map2 (\w x -> w * x) ws_body[j] x2)) (iota half)
  let scale_f32 = map (\ps ->
    let c = f32.max (f32.f16 clip_min) (f32.min (f32.f16 clip_max) ps)
    in f32.exp c) pre_s
  let x1 = map2 (/) y1 scale_f32
  let dy1_total = map (\j ->
    dy1[j] + f32.sum (map2 (\k_row dy -> k_row[j] * dy) wt_body dy2)
    ) (iota half)
  let ds_raw = map2 (\dyt y1v -> dyt * y1v) dy1_total y1
  let ds_logdet = map (\v -> v + 1f32) ds_raw
  let ds = map2 (\ps dsv ->
    if ps >= f32.f16 clip_min && ps <= f32.f16 clip_max then dsv else 0f32
    ) pre_s ds_logdet
  let dx1 = map2 (*) dy1_total scale_f32
  let dx2 = map (\j -> dy2[j] + f32.sum (map2 (\k dsv -> ws_body[k][j] * dsv) (iota half) ds)) (iota half)
  let g_in_f32 = dx1 ++ dx2 :> [half*2]f32
  let g_in = map (f16.f32) g_in_f32
  let ds_f16 = map (f16.f32) ds
  let dy2_f16 = map (f16.f32) dy2
  let y1_f16_out = y1_f16
  let x2_f16 = map (f16.f32) x2
  in (ds_f16, x2_f16, dy2_f16, y1_f16_out, g_in, map (f16.f32) ds, map (f16.f32) x2)

let rsf_backward_full [n][half]
  (input: [n][half*2]f16) (grad_output: [n][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16)
  : ([half][half+1]f16, [half][half+1]f16, *[n][half*2]f16) =
  let ws_body = map (\row -> row[0:half] :> [half]f16) weights_s
  let ws_bias = map (\row -> row[half]) weights_s
  let wt_body = map (\row -> row[0:half] :> [half]f16) weights_t
  let wt_body_t = transpose wt_body
  let ws_body_t = transpose ws_body
  let x1_all  = map (\row -> row[0:half]      :> [half]f16) input
  let x2_all  = map (\row -> row[half:half*2] :> [half]f16) input
  let dy1_all = map (\row -> row[0:half]      :> [half]f16) grad_output
  let dy2_all = map (\row -> row[half:half*2] :> [half]f16) grad_output
  let x2_ws_t       = matmul_f16 x2_all ws_body_t
  let pre_scale_all = map (\row -> map2 (f16.+) row ws_bias) x2_ws_t
  let scale_all     = map (map (\ps -> f16.exp (f16.max clip_min (f16.min clip_max ps)))) pre_scale_all
  let y1_all        = map2 (map2 (f16.*)) x1_all scale_all
  let dy2_wt        = matmul_f16 dy2_all wt_body
  let dy1_total_all = map2 (map2 (f16.+)) dy1_all dy2_wt
  let ds_all = map2 (map2 (\ps_val prod ->
    if ps_val f16.>= clip_min && ps_val f16.<= clip_max
    then prod f16.+ f16.f32 1f32
    else f16.i32 1)) pre_scale_all (map2 (map2 (f16.*)) dy1_total_all y1_all)
  let dx1_all  = map2 (map2 (f16.*)) dy1_total_all scale_all
  let ds_ws    = matmul_f16 ds_all ws_body
  let dx2_all  = map2 (map2 (f16.+)) dy2_all ds_ws
  let g_in     = map2 (\r1 r2 -> r1 ++ r2 :> [half*2]f16) dx1_all dx2_all
  let ds_t     = transpose ds_all
  let dy2_t    = transpose dy2_all
  let acc_ws_body = matmul_f16 ds_t x2_all
  let acc_ws_bias = map f16.sum ds_t
  let acc_ws      = map2 (\row bias -> row ++ [bias] :> [half+1]f16) acc_ws_body acc_ws_bias
  let acc_wt_body = matmul_f16 dy2_t y1_all
  let acc_wt_bias = map f16.sum dy2_t
  let acc_wt      = map2 (\row bias -> row ++ [bias] :> [half+1]f16) acc_wt_body acc_wt_bias
  in (copy acc_ws, copy acc_wt, copy g_in)

entry rsf_backward [n][half] (input: [n][half*2]f16) (grad_output: [n][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16)
  : ([half][half+1]f16, [half][half+1]f16) =
  let (a,b,_) = rsf_backward_full input grad_output weights_s weights_t clip_min clip_max
  in (a,b)

entry batch_rsf_inverse [batch_size][seq_len][half]
  (outputs: [batch_size][seq_len][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16)
  : *[batch_size][seq_len][half*2]f16 =
  let flat_outputs = flatten outputs
  let ws_body   = map (\row -> row[0:half] :> [half]f16) weights_s
  let ws_bias   = map (\row -> row[half]) weights_s
  let wt_body   = map (\row -> row[0:half] :> [half]f16) weights_t
  let wt_bias   = map (\row -> row[half]) weights_t
  let wt_body_t = transpose wt_body
  let ws_body_t = transpose ws_body
  let y1_all       = map (\row -> row[0:half]      :> [half]f16) flat_outputs
  let y2_all       = map (\row -> row[half:half*2] :> [half]f16) flat_outputs
  let y1_wt_t      = matmul_f16 y1_all wt_body_t
  let trans_all    = map (\row -> map2 (f16.+) row wt_bias) y1_wt_t
  let x2_all       = map2 (map2 (f16.-)) y2_all trans_all
  let x2_ws_t      = matmul_f16 x2_all ws_body_t
  let pre_scale_all = map (\row -> map2 (f16.+) row ws_bias) x2_ws_t
  let scale_all    = map (map (\ps -> f16.exp (f16.max clip_min (f16.min clip_max ps)))) pre_scale_all
  let x1_all       = map2 (map2 (f16./)) y1_all scale_all
  let flat_inputs  = map2 (\r1 r2 -> r1 ++ r2 :> [half*2]f16) x1_all x2_all
  in copy (unflatten flat_inputs :> [batch_size][seq_len][half*2]f16)

entry batch_gradients_full [batch_size][seq_len][half]
  (inputs: [batch_size][seq_len][half*2]f16)
  (grad_outputs: [batch_size][seq_len][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16)
  : ([half][half+1]f16, [half][half+1]f16, *[batch_size][seq_len][half*2]f16) =
  let flat_inputs = flatten inputs
  let flat_grads  = flatten grad_outputs
  let (gs, gt, flat_g_in) = rsf_backward_full flat_inputs flat_grads weights_s weights_t clip_min clip_max
  let g_in = unflatten flat_g_in :> [batch_size][seq_len][half*2]f16
  in (copy gs, copy gt, copy g_in)

entry batch_gradients_full_smr_logdet [batch_size][seq_len][half]
  (outputs: [batch_size][seq_len][half*2]f16)
  (grad_outputs: [batch_size][seq_len][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16)
  : ([half][half+1]f16, [half][half+1]f16, *[batch_size][seq_len][half*2]f16) =
  let flat_out = flatten outputs
  let flat_grad = flatten grad_outputs
  let n = batch_size * seq_len
  let ws_body = map (\r -> r[0:half] :> [half]f16) weights_s
  let wt_body = map (\r -> r[0:half] :> [half]f16) weights_t
  let ws_bias = map (\r -> r[half]) weights_s
  let wt_bias = map (\r -> r[half]) weights_t
  let ws_body_t = transpose ws_body
  let wt_body_t = transpose wt_body
  let y1_all = map (\r -> r[0:half] :> [half]f16) flat_out
  let y2_all = map (\r -> r[half:half*2] :> [half]f16) flat_out
  let dy1_all = map (\r -> r[0:half] :> [half]f16) flat_grad
  let dy2_all = map (\r -> r[half:half*2] :> [half]f16) flat_grad
  let y1_wt_t = matmul_f16 y1_all wt_body_t
  let trans = map (\row -> map2 (f16.+) row wt_bias) y1_wt_t
  let x2_all = map2 (map2 (f16.-)) y2_all trans
  let x2_ws_t = matmul_f16 x2_all ws_body_t
  let pre_s = map (\row -> map2 (f16.+) row ws_bias) x2_ws_t
  let scale_all = map (map (\ps -> f16.exp (f16.max clip_min (f16.min clip_max ps)))) pre_s
  let x1_all = map2 (map2 (f16./)) y1_all scale_all
  let dy2_wt = matmul_f16 dy2_all wt_body
  let dy1_tot = map2 (map2 (f16.+)) dy1_all dy2_wt
  let ds_raw = map2 (map2 (f16.*)) dy1_tot y1_all
  let ds = map2 (map2 (\ps v -> if ps f16.>= clip_min && ps f16.<= clip_max then v f16.+ f16.f32 1f32 else f16.f32 1f32)) pre_s ds_raw
  let dx1 = map2 (map2 (f16.*)) dy1_tot scale_all
  let ds_ws = matmul_f16 ds ws_body
  let dx2 = map2 (map2 (f16.+)) dy2_all ds_ws
  let g_in_flat = map2 (\a b -> a ++ b :> [half*2]f16) dx1 dx2
  let ds_t = transpose ds
  let dy2_t = transpose dy2_all
  let acc_ws_body = matmul_f16 ds_t x2_all
  let acc_ws_bias = map f16.sum ds_t
  let acc_ws = map2 (\row bias -> row ++ [bias] :> [half+1]f16) acc_ws_body acc_ws_bias
  let acc_wt_body = matmul_f16 dy2_t y1_all
  let acc_wt_bias = map f16.sum dy2_t
  let acc_wt = map2 (\row bias -> row ++ [bias] :> [half+1]f16) acc_wt_body acc_wt_bias
  let g_in = unflatten g_in_flat :> [batch_size][seq_len][half*2]f16
  in (copy acc_ws, copy acc_wt, copy g_in)

entry sfd_update_mat [d][e] (weights: *[d][e]f16) (gradients: [d][e]f16) (learning_rate: f16) (momentum: f16) (velocity: *[d][e]f16) : (*[d][e]f16, *[d][e]f16) =
  let new_velocity = map2 (map2 (\v g ->
    let vf = f32.f16 v
    let gf = f32.f16 g
    let safe_v = if f32.isnan vf || f32.isinf vf then 0f32 else vf
    let safe_g = if f32.isnan gf || f32.isinf gf then 0f32 else f32.max (-1f32) (f32.min 1f32 gf)
    let next = f32.f16 momentum * safe_v + f32.f16 learning_rate * safe_g
    in f16.f32 (f32.max (-65504f32) (f32.min 65504f32 next)))) velocity gradients
  let new_weights = map2 (map2 (\w v ->
    let wf = f32.f16 w
    let vf = f32.f16 v
    let safe_w = if f32.isnan wf || f32.isinf wf then 0f32 else wf
    let safe_v = if f32.isnan vf || f32.isinf vf then 0f32 else vf
    in f16.f32 (f32.max (-60000f32) (f32.min 60000f32 (safe_w - safe_v))))) weights (copy new_velocity)
  in (new_weights, new_velocity)

entry sfd_update_mat_fp32 [d][e] (weights: *[d][e]f16) (gradients: [d][e]f16) (learning_rate: f16) (momentum: f16) (velocity: *[d][e]f16) (fisher: *[d][e]f16) (eps: f16) : (*[d][e]f16, *[d][e]f16, *[d][e]f16) =
  let wf32 = map (map f32.f16) weights
  let gf32 = map (map f32.f16) gradients
  let vf32 = map (map f32.f16) velocity
  let ff32 = map (map f32.f16) fisher
  let lr = f32.f16 learning_rate
  let mom = f32.f16 momentum
  let ep = f32.f16 eps
  let new_f = map2 (map2 (\f g -> f32.f16 0.999f16 * f + (1f32 - 0.999f32) * g * g)) ff32 gf32
  let new_v = map2 (map2 (\v g -> mom * v + lr * g)) vf32 gf32
  let new_w = map2 (map2 (\w v f ->
    let denom = f32.sqrt f + ep
    in w - v / denom)) wf32 new_v new_f
  in (map (map f16.f32) new_w, map (map f16.f32) new_v, map (map f16.f32) new_f)

entry sfd_update_all_layers [num_layers][d][e] (weights: *[num_layers][d][e]f16) (gradients: [num_layers][d][e]f16) (learning_rate: f16) (momentum: f16) (velocity: *[num_layers][d][e]f16) : (*[num_layers][d][e]f16, *[num_layers][d][e]f16) =
  let updates = map2 (\ws gs vs ->
    let (new_ws, new_vs) = sfd_update_mat ws gs learning_rate momentum vs
    in (new_ws, new_vs)) weights gradients velocity
  let new_weights = map (\(w,_) -> w) updates
  let new_velocity = map (\(_,v) -> v) updates
  in (new_weights, new_velocity)

entry batch_gradients_full_fused_sfd [batch_size][seq_len][half]
  (outputs: [batch_size][seq_len][half*2]f16)
  (grad_outputs: [batch_size][seq_len][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (velocity_s: [half][half+1]f16) (velocity_t: [half][half+1]f16)
  (fisher_s: [half][half+1]f16) (fisher_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16) (lr: f16) (mom: f16) (eps: f16)
  : (*[half][half+1]f16, *[half][half+1]f16, *[half][half+1]f16, *[half][half+1]f16, *[batch_size][seq_len][half*2]f16) =
  let (gs, gt, g_in) = batch_gradients_full_smr_logdet outputs grad_outputs weights_s weights_t clip_min clip_max
  let (new_ws, new_vs, new_fs) = sfd_update_mat_fp32 weights_s gs lr mom velocity_s fisher_s eps
  let (new_wt, new_vt, new_ft) = sfd_update_mat_fp32 weights_t gt lr mom velocity_t fisher_t eps
  in (new_ws, new_wt, new_vs, copy g_in)

entry compute_loss [n][d] (output: [n][d]f16) (target: [n][d]f16) : f16 =
  let squared_diff = map2 (map2 (\o t -> (o f16.- t) f16.* (o f16.- t))) output target
  let total = f16.sum (flatten squared_diff)
  let count = f16.i64 (n * d)
  in total f16./ count

entry batch_forward [batch_size][seq_len][half] (inputs: [batch_size][seq_len][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16) : *[batch_size][seq_len][half*2]f16 =
  map (\sample -> rsf_forward sample weights_s weights_t clip_min clip_max) inputs

entry batch_compute_loss [batch_size][seq_len][d] (outputs: [batch_size][seq_len][d]f16) (targets: [batch_size][seq_len][d]f16) : f16 =
  let squared_diff_f32 = map2 (map2 (map2 (\o t ->
    let diff = (f32.f16 o) - (f32.f16 t)
    in diff * diff))) outputs targets
  let total_f32 = f32.sum (flatten (flatten squared_diff_f32))
  let count_f32 = f32.i64 (batch_size * seq_len * d)
  let mean_f32 = total_f32 / count_f32
  in f16.f32 mean_f32

entry batch_gradients [batch_size][seq_len][half] (inputs: [batch_size][seq_len][half*2]f16)
  (grad_outputs: [batch_size][seq_len][half*2]f16)
  (weights_s: [half][half+1]f16) (weights_t: [half][half+1]f16)
  (clip_min: f16) (clip_max: f16)
  : ([half][half+1]f16, [half][half+1]f16) =
  let results = map2 (\inp g_out ->
    rsf_backward inp g_out weights_s weights_t clip_min clip_max) inputs grad_outputs
  let gs_list = map (\(gs, _) -> gs) results
  let gt_list = map (\(_, gt) -> gt) results
  let gs_total = reduce (map2 (map2 (f16.+))) (replicate half (replicate (half+1) (f16.i32 0))) gs_list
  let gt_total = reduce (map2 (map2 (f16.+))) (replicate half (replicate (half+1) (f16.i32 0))) gt_list
  in (copy gs_total, copy gt_total)

entry compute_initial_grad_l2 [batch_size][seq_len][d]
  (outputs: [batch_size][seq_len][d]f16) (targets: [batch_size][seq_len][d]f16)
  : *[batch_size][seq_len][d]f16 =
  map2 (map2 (map2 (\o t -> (f16.f32 2.0) f16.* (o f16.- t)))) outputs targets

entry batch_compute_loss_masked [batch_size][seq_len][d]
  (outputs: [batch_size][seq_len][d]f16)
  (targets: [batch_size][seq_len][d]f16)
  (lengths: [batch_size]i64) : f16 =
  let squared_diff_f32 = map2 (\length bi ->
    let sample = outputs[bi]
    let target = targets[bi]
    in map (\j ->
      let active = j < i64.max 0 (i64.min seq_len length)
      in map2 (\o t ->
        if active then
          let diff = f32.f16 o - f32.f16 t
          in if f32.isnan diff || f32.isinf diff then 0f32 else diff * diff
        else 0f32) sample[j] target[j]) (iota seq_len)) lengths (iota batch_size)
  let valid_tokens = i64.sum (map (\length -> i64.max 0 (i64.min seq_len length)) lengths)
  let count = valid_tokens * d
  let total = f32.sum (flatten (flatten squared_diff_f32))
  let safe_total = if f32.isnan total || f32.isinf total then 0f32 else total
  in if count <= 0
     then f16.i32 0
     else f16.f32 (safe_total / f32.i64 count)

entry compute_initial_grad_l2_masked [batch_size][seq_len][d]
  (outputs: [batch_size][seq_len][d]f16)
  (targets: [batch_size][seq_len][d]f16)
  (lengths: [batch_size]i64) : *[batch_size][seq_len][d]f16 =
  map2 (\length bi ->
    let sample = outputs[bi]
    let target = targets[bi]
    in map (\j ->
      let active = j < i64.max 0 (i64.min seq_len length)
      in if active
          then map2 (\o t ->
            let diff = f32.f16 o - f32.f16 t
            let safe_diff = if f32.isnan diff || f32.isinf diff then 0f32 else f32.max (-100f32) (f32.min 100f32 diff)
            in f16.f32 (2f32 * safe_diff)) sample[j] target[j]
         else replicate d (f16.i32 0)) (iota seq_len)) lengths (iota batch_size)

entry xavier_fill_inplace [d] (_weights: *[d][d]f16) (seed: i32) : *[d][d]f16 =
  let scale = f16.sqrt (f16.f32 2.0 f16./ f16.i64 d)
  in map (\i ->
    map (\j ->
      let hash = (seed + i32.i64 i * 73856093 + i32.i64 j * 19349663) % 1000000
      let normalized = (f16.i32 hash) f16./ (f16.i32 1000000) f16.- f16.f32 0.5
      in normalized f16.* scale) (iota d)) (iota d)

entry scale_weights_inplace [d] (weights: *[d][d]f16) (scale_factor: f16) : *[d][d]f16 =
  map (map (\w -> w f16./ scale_factor)) weights

entry scale_matrix_f16 [rows][columns] (values: *[rows][columns]f16) (scale_factor: f16) : *[rows][columns]f16 =
  map (map (\value -> value f16.* scale_factor)) values

entry accumulate_gradients [d] (grad1: *[d][d]f16) (grad2: [d][d]f16) : *[d][d]f16 =
  map2 (map2 (f16.+)) grad1 grad2

let oftb_scale : f16 = f16.f32 0.7071067811865476

entry oftb_forward_single [seq_len][dim] (input: [seq_len][dim]f16) : *[seq_len][dim]f16 =
  let half = dim / 2
  in map (\row ->
    let x1 = map f32.f16 (row[0:half] :> [half]f16)
    let x2 = map f32.f16 (row[half:dim] :> [half]f16)
    let new_x1 = map2 (\a b -> (a - b) * f32.f16 oftb_scale) x1 x2
    let new_x2 = map2 (\a b -> (a + b) * f32.f16 oftb_scale) x1 x2
    let output = map (\value ->
      let safe_value = if f32.isnan value || f32.isinf value then 0f32 else f32.max (-60000f32) (f32.min 60000f32 value)
      in f16.f32 safe_value) (new_x1 ++ new_x2)
    in output :> [dim]f16) input

entry oftb_backward_single [seq_len][dim] (grad_output: [seq_len][dim]f16) : *[seq_len][dim]f16 =
  let half = dim / 2
  in map (\row ->
    let g1 = map f32.f16 (row[0:half] :> [half]f16)
    let g2 = map f32.f16 (row[half:dim] :> [half]f16)
    let new_g1 = map2 (\a b -> (a + b) * f32.f16 oftb_scale) g1 g2
    let new_g2 = map2 (\a b -> (b - a) * f32.f16 oftb_scale) g1 g2
    let output = map (\value ->
      let safe_value = if f32.isnan value || f32.isinf value then 0f32 else f32.max (-100f32) (f32.min 100f32 value)
      in f16.f32 safe_value) (new_g1 ++ new_g2)
    in output :> [dim]f16) grad_output

entry oftb_forward [batch_size][seq_len][dim] (inputs: [batch_size][seq_len][dim]f16) : *[batch_size][seq_len][dim]f16 =
  map (\sample -> oftb_forward_single sample) inputs

entry oftb_backward [batch_size][seq_len][dim] (grad_outputs: [batch_size][seq_len][dim]f16) : *[batch_size][seq_len][dim]f16 =
  map (\sample -> oftb_backward_single sample) grad_outputs

entry batch_oftb_forward [batch_size][seq_len][dim] (inputs: [batch_size][seq_len][dim]f16) : *[batch_size][seq_len][dim]f16 =
  oftb_forward inputs

entry batch_oftb_backward [batch_size][seq_len][dim] (grad_outputs: [batch_size][seq_len][dim]f16) : *[batch_size][seq_len][dim]f16 =
  oftb_backward grad_outputs

entry embedding_forward [n][vocab_size][dim] (tokens: [n]i64) (weight: [vocab_size][dim]f16) : *[n][dim]f16 =
  map (\tok ->
    let t = if tok >= 0 && tok < vocab_size then tok else 0
    in weight[t]) tokens

entry embedding_forward_padded [n][batch_size][seq_len][vocab_size][dim]
  (tokens: [n]i64)
  (lengths: [batch_size]i64)
  (positions: [seq_len]i64)
  (weight: [vocab_size][dim]f16) : *[batch_size][seq_len][dim]f16 =
  map2 (\batch_index length ->
    map (\sequence_index ->
      let flat_index = batch_index * seq_len + sequence_index
      in if sequence_index < i64.max 0 (i64.min seq_len length) && flat_index < n
         then let token = tokens[flat_index]
              let safe_token = if token >= 0 && token < vocab_size then token else 0
              in weight[safe_token]
         else replicate dim (f16.i32 0)) positions) (iota batch_size) lengths

entry embedding_backward [n][vocab_size][dim] (tokens: [n]i64) (grad_output: [n][dim]f16) (grad_weight: [vocab_size][dim]f16) : *[vocab_size][dim]f16 =
  let safe_tokens = map (\t -> if t >= 0 && t < vocab_size then t else 0) tokens
  let updates = hist (map2 (map2 (f16.+))) (replicate dim (f16.i32 0)) vocab_size safe_tokens grad_output
  in map2 (map2 (f16.+)) grad_weight updates

entry embedding_backward_padded [n][batch_size][seq_len][dim][vocab_size]
  (tokens: [n]i64)
  (lengths: [batch_size]i64)
  (grad_output: [batch_size][seq_len][dim]f16)
  (grad_weight: [vocab_size][dim]f16)
  (clip_norm: f32) : *[vocab_size][dim]f16 =
  let flat_size = batch_size * seq_len
  let masked_gradient_f32 = map2 (\length bi ->
    map (\j ->
      let active = j < i64.max 0 (i64.min seq_len length)
      in if active
         then map f32.f16 grad_output[bi][j]
         else replicate dim 0f32) (iota seq_len)) lengths (iota batch_size)
  let flat_values = flatten (flatten masked_gradient_f32)
  let maximum_absolute_value = reduce f32.max 0f32 (map f32.abs flat_values)
  let scaled_norm_squared =
    if maximum_absolute_value > 0f32
    then f32.sum (map (\value ->
      let scaled = value / maximum_absolute_value
      in scaled * scaled) flat_values)
    else 0f32
  let norm = maximum_absolute_value * f32.sqrt scaled_norm_squared
  let gradient_scale =
    if clip_norm > 0f32 && norm > clip_norm && norm > 1e-12f32
    then clip_norm / norm
    else 1f32
  let flat_gradient_f32 = map (\bi ->
    map (\j ->
      map (\v -> v * gradient_scale) masked_gradient_f32[bi][j]) (iota seq_len)) (iota batch_size)
  let flat_grad_flat = flatten (flatten flat_gradient_f32)
  let flat_tokens_all = flatten (map2 (\length bi ->
    map (\j ->
      let flat_index = bi * seq_len + j
      let valid = j < i64.max 0 (i64.min seq_len length) && flat_index < n
      in if valid then tokens[flat_index] else -1) (iota seq_len)) lengths (iota batch_size))
  let validity = map2 (\t j ->
    let bi = j / seq_len
    let jj = j % seq_len
    let length = lengths[bi]
    let active = jj < i64.max 0 (i64.min seq_len length) && j < n
    t >= 0 && t < vocab_size && active) flat_tokens_all (iota flat_size)
  let valid_tokens_unclamped = map2 (\t v -> if v then t else 0) flat_tokens_all validity
  let valid_grads = map2 (\g v -> if v then map f16.f32 g else replicate dim (f16.i32 0)) flat_grad_flat validity
  let safe_tokens = map (\t -> if t >= 0 && t < vocab_size then t else 0) valid_tokens_unclamped
  let updates = hist (map2 (map2 (f16.+))) (replicate dim (f16.i32 0)) vocab_size safe_tokens valid_grads
  in map2 (map2 (f16.+)) grad_weight updates

entry embedding_update [vocab_size][dim] (weight: *[vocab_size][dim]f16) (grad_weight: [vocab_size][dim]f16) (lr: f16) : *[vocab_size][dim]f16 =
  map2 (map2 (\w g -> w f16.- lr f16.* g)) weight grad_weight

entry embedding_spectral_normalize [vocab_size][dim]
  (weight: *[vocab_size][dim]f16)
  (u: *[vocab_size]f32)
  (v: *[dim]f32)
  (power_iters: i64) : (*[vocab_size][dim]f16, *[vocab_size]f32, *[dim]f32) =
  let wf32 : [vocab_size][dim]f32 = map (map f32.f16) weight
  let wf32_t = transpose wf32
  let (final_u, final_v) =
    loop (ua, va) = (u, v) for loop_k < power_iters do
      let raw_v = map (\col -> f32.sum (map2 (*) col ua)) wf32_t
      let v_norm = f32.sqrt (f32.sum (map (\x -> x * x) raw_v))
      let v_safe = if v_norm < 1e-12f32 then 1.0f32 else v_norm
      let nv = map (/ v_safe) raw_v
      let raw_u = map (\row -> f32.sum (map2 (*) row nv)) wf32
      let u_norm = f32.sqrt (f32.sum (map (\x -> x * x) raw_u))
      let u_safe = if u_norm < 1e-12f32 then 1.0f32 else u_norm
      let nu = map (/ u_safe) raw_u
      let nv_ret = copy nv
      in (nu, nv_ret)
  let sigma = f32.sum (map2 (\ui row -> ui * f32.sum (map2 (*) row final_v)) final_u wf32)
  let out_weight =
    if sigma > 1.0f32
    then map (map (\w -> f16.f32 (w / sigma))) wf32
    else map (map f16.f32) wf32
  in (out_weight, copy final_u, copy final_v)

let graph_derive_qubit_states [n] (hashes: [n]u64) : ([n]f32, [n]f32, [n]f32, [n]f32) =
  let pi = 3.14159265358979323846f32
  let inv_m = 1f32 / 1000000f32
  let raw_re_a = map (\h -> f32.cos (pi * f32.u64 (h % 1000000u64) * inv_m)) hashes
  let raw_im_a = map (\h -> f32.sin (pi * f32.u64 ((h >> 20u64) % 1000000u64) * inv_m)) hashes
  let raw_re_b = map (\h -> f32.cos (pi * 2f32 * f32.u64 ((h >> 40u64) % 1000000u64) * inv_m)) hashes
  let raw_im_b = map (\h -> f32.sin (pi * 2f32 * f32.u64 ((h >> 32u64) % 1000000u64) * inv_m)) hashes
  let norms = map4 (\ra ia rb ib ->
    let s = ra * ra + ia * ia + rb * rb + ib * ib
    in if s > 1e-30f32 then f32.sqrt s else 1f32) raw_re_a raw_im_a raw_re_b raw_im_b
  in (map2 (/) raw_re_a norms, map2 (/) raw_im_a norms, map2 (/) raw_re_b norms, map2 (/) raw_im_b norms)

entry graph_batch_encode [n] (data_hashes: [n]u64) (_seed: u64) : ([]u64, []f32, []f32, []f32, []f32, []i64, []i64) =
  let (re_a, im_a, re_b, im_b) = graph_derive_qubit_states data_hashes
  let ne = n * 3
  let edge_srcs = tabulate ne (\flat_i ->
    let node_i = flat_i / 3
    let pred_k = flat_i % 3
    in if node_i > pred_k then node_i else -1i64)
  let edge_tgts = tabulate ne (\flat_i ->
    let node_i = flat_i / 3
    let pred_k = flat_i % 3
    in if node_i > pred_k then node_i - pred_k - 1 else -1i64)
  in (copy data_hashes, re_a, im_a, re_b, im_b, edge_srcs, edge_tgts)

entry graph_bitmask_encode [n] (data_hashes: [n]u64) (_seed: u64) : ([]u64, []u64, []u64) =
  let bitmask_64 = map (\h -> h) data_hashes
  let bitmask_low = map (\h -> h & 0xFFFFFFFFFFFFu64) data_hashes
  let bitmask_high = map (\h -> (h >> 16u64) | (h << 48u64)) data_hashes
  in (bitmask_64, bitmask_low, bitmask_high)

entry bmma_bitmask_propagate [n] (src_mask: [n]u64) (dst_mask: [n]u64) (iters: i64) : []u64 =
  loop masks = src_mask for _i < iters do
    map2 (\a b -> a ^ ((b << 1u64) | (b >> 63u64)) ) masks dst_mask

entry graph_batch_encode_tma [n] (data_hashes: [n]u64) (tile: i64) : ([]u64, []u64) =
  let tile_size = i64.max 1 (i64.min tile 128)
  let num_tiles = (n + tile_size - 1) / tile_size
  let tma_blocks = tabulate num_tiles (\ti ->
    let start = ti * tile_size
    let end = i64.min n (start + tile_size)
    let len = end - start
    in tabulate len (\li -> data_hashes[start + li]))
  let flat = flatten tma_blocks
  let mask = map (\h -> h | (h << 32u64) | (h >> 32u64)) flat
  in (flat, mask)

entry fused_forward_loss_recon_backward [batch_size][seq_len][half]
  (outputs: [batch_size][seq_len][half*2]f16)
  (targets: [batch_size][seq_len][half*2]f16)
  (original: [batch_size][seq_len][half*2]f16)
  (weights_s: [half][half+1]f16)
  (weights_t: [half][half+1]f16)
  (lengths: [batch_size]i64)
  (clip_min: f16) (clip_max: f16) (alpha: f16)
  : ([half][half+1]f16, [half][half+1]f16, *[batch_size][seq_len][half*2]f16, f16) =
  let loss = batch_compute_loss_masked outputs targets lengths
  let grad_l2 = compute_initial_grad_l2_masked outputs targets lengths
  let inv = batch_rsf_inverse outputs weights_s weights_t clip_min clip_max
  let recon_loss = batch_compute_reconstruction_loss_masked inv original lengths
  let delta = batch_add_reconstruction_delta_masked grad_l2 inv original lengths alpha (f16.f32 1.0f32)
  let (gs, gt, g_in) = batch_gradients_full_smr_logdet outputs delta weights_s weights_t clip_min clip_max
  in (gs, gt, g_in, loss)

entry batch_add_reconstruction_delta_masked [batch_size][seq_len][d]
  (forward_delta: [batch_size][seq_len][d]f16)
  (reconstructed: [batch_size][seq_len][d]f16)
  (original: [batch_size][seq_len][d]f16)
  (lengths: [batch_size]i64)
  (alpha: f16)
  (forward_scale: f16)
  : *[batch_size][seq_len][d]f16 =
  let valid_tokens = i64.sum (map (\length -> i64.max 0 (i64.min seq_len length)) lengths)
  let count = if valid_tokens > 0 then valid_tokens * d else 1
  let count_f32 = f32.i64 count
  let alpha_f32 = f32.f16 alpha
  let forward_scale_f32 = f32.f16 forward_scale
  in map2 (\length bi ->
    let fd = forward_delta[bi]
    let rc = reconstructed[bi]
    let og = original[bi]
    let limit = i64.max 0 (i64.min seq_len length)
    in map (\j ->
      let active = j < limit
      in map3 (\f r o ->
        let f_f32 = f32.f16 f
        let safe_f = if f32.isnan f_f32 || f32.isinf f_f32 then 0f32 else f_f32
        in if active
           then
             let diff = f32.f16 r - f32.f16 o
             let safe_diff = if f32.isnan diff || f32.isinf diff
                             then 0f32
                             else f32.max (-100f32) (f32.min 100f32 diff)
             let combined = forward_scale_f32 * safe_f
                            + alpha_f32 * 2f32 * safe_diff / count_f32
             let bounded = f32.max (-65504f32) (f32.min 65504f32 combined)
             in f16.f32 bounded
           else
             let scaled = forward_scale_f32 * safe_f
             let bounded = f32.max (-65504f32) (f32.min 65504f32 scaled)
             in f16.f32 bounded) fd[j] rc[j] og[j]) (iota seq_len)) lengths (iota batch_size)

entry batch_compute_reconstruction_loss_masked [batch_size][seq_len][d]
  (reconstructed: [batch_size][seq_len][d]f16)
  (original: [batch_size][seq_len][d]f16)
  (lengths: [batch_size]i64)
  : f16 =
  let squared_diff_f32 = map2 (\length bi ->
    let rc = reconstructed[bi]
    let og = original[bi]
    let limit = i64.max 0 (i64.min seq_len length)
    in map (\j ->
      let active = j < limit
      in map2 (\r o ->
        if active
        then
          let diff = f32.f16 r - f32.f16 o
          in if f32.isnan diff || f32.isinf diff then 0f32 else diff * diff
        else 0f32) rc[j] og[j]) (iota seq_len)) lengths (iota batch_size)
  let valid_tokens = i64.sum (map (\length -> i64.max 0 (i64.min seq_len length)) lengths)
  let count = valid_tokens * d
  let total = f32.sum (flatten (flatten squared_diff_f32))
  let safe_total = if f32.isnan total || f32.isinf total then 0f32 else total
  in if count <= 0
     then f16.i32 0
     else f16.f32 (safe_total / f32.i64 count)

entry embedding_sum_squares [vocab_size][dim] (source: [vocab_size][dim]f16) : f32 =
  let squared = map (\row ->
    map (\v ->
      let x = f32.f16 v
      in if f32.isnan x || f32.isinf x then 0f32 else x * x) row) source
  let total = f32.sum (flatten squared)
  in if f32.isnan total || f32.isinf total then 0f32 else total

entry training_step [batch_size][seq_len][half]
  (inputs: [batch_size][seq_len][half*2]f16)
  (targets: [batch_size][seq_len][half*2]f16)
  (weights_s: *[half][half+1]f16)
  (weights_t: *[half][half+1]f16)
  (velocity_s: *[half][half+1]f16)
  (velocity_t: *[half][half+1]f16)
  (learning_rate: f16)
  (momentum: f16)
  (clip_min: f16)
  (clip_max: f16) : (*[half][half+1]f16, *[half][half+1]f16, *[half][half+1]f16, *[half][half+1]f16, f16) =
  let outputs = batch_forward inputs weights_s weights_t clip_min clip_max
  let loss = batch_compute_loss outputs targets
  let grad_outputs = map2 (map2 (map2 (\o t -> (f16.f32 2.0) f16.* (o f16.- t)))) outputs targets
  let (grad_s, grad_t) = batch_gradients inputs grad_outputs weights_s weights_t clip_min clip_max
  let grad_s_c = copy grad_s
  let grad_t_c = copy grad_t
  let (new_weights_s, new_velocity_s) = sfd_update_mat weights_s grad_s_c learning_rate momentum velocity_s
  let (new_weights_t, new_velocity_t) = sfd_update_mat weights_t grad_t_c learning_rate momentum velocity_t
  in (new_weights_s, new_weights_t, new_velocity_s, new_velocity_t, loss)
