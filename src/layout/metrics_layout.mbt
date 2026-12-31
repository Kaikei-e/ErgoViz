///|
const I64_MAX : Int64 = 9_223_372_036_854_775_807L

///|
const I64_HALF_MAX : Int64 = 4_611_686_018_427_387_903L

///|
const NORMALIZED_PLOT_WIDTH : Int32 = 1000

///|
const MIN_BAR_SPAN_WIDTH : Int32 = 3

///|
/// Horizontal pixel span in a normalized 0..1000 SVG viewBox coordinate space.
#derive(Debug, Eq)
pub(all) struct MetricSpan {
  x : Int32
  width : Int32
}

///|
/// Shared scale and optional normalized threshold x-position for metric bar rows.
#derive(Debug, Eq)
pub(all) struct BarScale {
  max_milli : Int64
  threshold_x : Int32?
}

///|
/// Compute `(floor(val * px / max_val), remainder)` for `0 < val < max_val` and
/// `px > 0` without floating-point math or integer overflow.
fn scale_milli_divmod(
  val : Int64,
  max_val : Int64,
  px : Int32,
) -> (Int32, UInt64) {
  let s = px.to_int64()
  if val <= I64_MAX / s {
    let prod = val * s
    return ((prod / max_val).to_int(), (prod % max_val).reinterpret_as_uint64())
  }
  // Exact binary multiply-modulo in UInt64; since max_val <= INT64_MAX,
  // 2 * max_val cannot overflow UInt64.
  let den = max_val.reinterpret_as_uint64()
  let base = val.reinterpret_as_uint64()
  let mut q : UInt64 = 0UL
  let mut rem : UInt64 = 0UL
  let mut bit : Int32 = 30
  while bit >= 0 {
    q = q << 1
    rem = rem << 1
    if rem >= den {
      rem = rem - den
      q = q + 1UL
    }
    if ((px >> bit) & 1) == 1 {
      rem = rem + base
      if rem >= den {
        rem = rem - den
        q = q + 1UL
      }
    }
    bit = bit - 1
  }
  (q.to_int(), rem)
}

///|
/// Scale a non-negative `Int64` value against `max_val` into `[0, px]` using exact
/// half-up integer rounding without floating-point math or `Int64` overflow.
pub fn scale_milli_to_px(val : Int64, max_val : Int64, px : Int32) -> Int32 {
  if val <= 0L || max_val <= 0L || px <= 0 {
    return 0
  }
  if val >= max_val {
    return px
  }
  let (q, rem) = scale_milli_divmod(val, max_val, px)
  let den = max_val.reinterpret_as_uint64()
  if rem << 1 >= den {
    min_int(px, q + 1)
  } else {
    q
  }
}

///|
fn sum_non_negative_i64(values : Array[Int64]) -> (Int64, Bool) {
  let mut total = 0L
  let mut overflowed = false
  for v in values {
    if v > I64_MAX - total {
      total = I64_MAX
      overflowed = true
    } else {
      total = total + v
    }
  }
  (total, overflowed)
}

///|
fn threshold_within_double(t_val : Int64, max_bar : Int64) -> Bool {
  if max_bar > I64_HALF_MAX {
    true
  } else if max_bar == I64_HALF_MAX {
    t_val <= I64_MAX - 1L
  } else {
    t_val <= max_bar * 2L
  }
}

///|
/// Clamp negative inputs to zero and shift uniformly if the sum overflows `Int64`.
fn normalize_breakdown_values(
  values_milli : Array[Int64],
) -> (Array[Int64], Array[Bool], Int32, Int64)? {
  let n = values_milli.length()
  if n == 0 {
    return None
  }
  let scaled_vals : Array[Int64] = []
  let is_pos : Array[Bool] = []
  let mut pos_count : Int32 = 0
  for v in values_milli {
    if v > 0L {
      scaled_vals.push(v)
      is_pos.push(true)
      pos_count = pos_count + 1
    } else {
      scaled_vals.push(0L)
      is_pos.push(false)
    }
  }
  let (total_milli, raw_overflow) = sum_non_negative_i64(scaled_vals)
  if total_milli == 0L || pos_count == 0 {
    return None
  }
  let mut scaled_total = total_milli
  let mut overflowed = raw_overflow
  while overflowed {
    for i = 0; i < n; i = i + 1 {
      scaled_vals[i] = scaled_vals[i] >> 1
    }
    let (next_total, next_ov) = sum_non_negative_i64(scaled_vals)
    scaled_total = next_total
    overflowed = next_ov
  }
  Some((scaled_vals, is_pos, pos_count, scaled_total))
}

///|
/// Allocate `target_sum` integer units across `scaled_vals` using Hamilton
/// largest-remainder rounding so the resulting array sums to `target_sum`.
fn allocate_largest_remainder(
  scaled_vals : Array[Int64],
  scaled_total : Int64,
  target_sum : Int32,
) -> Array[Int32] {
  let n = scaled_vals.length()
  let quotas : Array[Int32] = []
  let rems : Array[UInt64] = []
  let used_bonus : Array[Bool] = []
  let mut used_sum : Int32 = 0
  for v in scaled_vals {
    if v <= 0L {
      quotas.push(0)
      rems.push(0UL)
    } else if v >= scaled_total {
      quotas.push(target_sum)
      rems.push(0UL)
    } else {
      let (q, rem) = scale_milli_divmod(v, scaled_total, target_sum)
      quotas.push(q)
      rems.push(rem)
    }
    used_bonus.push(false)
    used_sum = used_sum + quotas[quotas.length() - 1]
  }
  let mut deficit = target_sum - used_sum
  while deficit > 0 {
    let mut best_idx : Int32 = -1
    let mut best_rem : UInt64 = 0UL
    for i = 0; i < n; i = i + 1 {
      if !used_bonus[i] && scaled_vals[i] > 0L {
        if best_idx < 0 || rems[i] > best_rem {
          best_idx = i
          best_rem = rems[i]
        }
      }
    }
    if best_idx < 0 {
      break
    }
    quotas[best_idx] = quotas[best_idx] + 1
    used_bonus[best_idx] = true
    deficit = deficit - 1
  }
  quotas
}

///|
/// Compute contiguous horizontal spans in `[0, 1000]` for breakdown segments.
/// Widths sum to `1000` whenever any input is positive, and every positive item
/// receives at least `1` unit when at most `1000` positive items exist.
pub fn breakdown_spans(values_milli : Array[Int64]) -> Array[MetricSpan] {
  let n = values_milli.length()
  if n == 0 {
    return []
  }
  let (scaled_vals, is_pos, pos_count, scaled_total) = match
    normalize_breakdown_values(values_milli) {
    Some(norm) => norm
    None => return Array::make(n, { x: 0, width: 0, })
  }
  let widths = allocate_largest_remainder(
    scaled_vals,
    scaled_total,
    NORMALIZED_PLOT_WIDTH,
  )
  let min_px : Int32 = if pos_count <= NORMALIZED_PLOT_WIDTH { 1 } else { 0 }
  if min_px > 0 {
    let mut width_sum : Int32 = NORMALIZED_PLOT_WIDTH
    for i = 0; i < n; i = i + 1 {
      if is_pos[i] && widths[i] < min_px {
        width_sum = width_sum + (min_px - widths[i])
        widths[i] = min_px
      }
    }
    let mut excess = width_sum - NORMALIZED_PLOT_WIDTH
    while excess > 0 {
      let mut best_idx : Int32 = -1
      let mut best_w = min_px
      for i = 0; i < n; i = i + 1 {
        if is_pos[i] && widths[i] > best_w {
          best_w = widths[i]
          best_idx = i
        }
      }
      if best_idx < 0 {
        break
      }
      widths[best_idx] = widths[best_idx] - 1
      excess = excess - 1
    }
  }
  let spans : Array[MetricSpan] = []
  let mut cursor : Int32 = 0
  for w in widths {
    spans.push({ x: cursor, width: w, })
    cursor = cursor + w
  }
  spans
}

///|
/// Compute percentage tenths (summing to `1000`) for breakdown items using
/// overflow-safe largest-remainder rounding.
pub fn breakdown_percent_tenths(values_milli : Array[Int64]) -> Array[Int32] {
  let n = values_milli.length()
  if n == 0 {
    return []
  }
  match normalize_breakdown_values(values_milli) {
    Some((scaled_vals, _, _, scaled_total)) =>
      allocate_largest_remainder(scaled_vals, scaled_total, 1000)
    None => Array::make(n, 0)
  }
}

///|
/// Compute the shared scale and optional normalized threshold x-position for
/// horizontal metric bar rows. Thresholds above `2 * max(bars)` keep the scale
/// at `max(bars)` and return `threshold_x = None`.
pub fn bar_scale(
  maxes_milli : Array[Int64],
  threshold_milli : Int64?,
) -> BarScale {
  let mut max_bar = 0L
  for v in maxes_milli {
    if v > max_bar {
      max_bar = v
    }
  }
  match threshold_milli {
    None => { max_milli: max_bar, threshold_x: None, }
    Some(t) =>
      if t <= 0L {
        { max_milli: max_bar, threshold_x: None, }
      } else if max_bar == 0L {
        { max_milli: t, threshold_x: Some(NORMALIZED_PLOT_WIDTH), }
      } else if threshold_within_double(t, max_bar) {
        let scale_max = if t > max_bar { t } else { max_bar }
        let tx = scale_milli_to_px(t, scale_max, NORMALIZED_PLOT_WIDTH)
        { max_milli: scale_max, threshold_x: Some(tx), }
      } else {
        { max_milli: max_bar, threshold_x: None, }
      }
  }
}

///|
/// Compute a normalized `[0, 1000]` span for a metric bar or range against
/// `scale`, guaranteeing a minimum width of `3` for any positive maximum.
pub fn bar_span(
  min_milli : Int64,
  max_milli : Int64,
  scale : BarScale,
) -> MetricSpan {
  let lo = if min_milli > 0L { min_milli } else { 0L }
  let raw_hi = if max_milli > 0L { max_milli } else { 0L }
  let hi = if raw_hi < lo { lo } else { raw_hi }
  if scale.max_milli <= 0L || hi <= 0L {
    return { x: 0, width: 0, }
  }
  let start_px = scale_milli_to_px(lo, scale.max_milli, NORMALIZED_PLOT_WIDTH)
  let end_px = scale_milli_to_px(hi, scale.max_milli, NORMALIZED_PLOT_WIDTH)
  let raw_w = max_int(MIN_BAR_SPAN_WIDTH, end_px - start_px)
  if start_px + raw_w > NORMALIZED_PLOT_WIDTH {
    let clamped_w = min_int(raw_w, NORMALIZED_PLOT_WIDTH)
    { x: max_int(0, NORMALIZED_PLOT_WIDTH - clamped_w), width: clamped_w, }
  } else {
    { x: start_px, width: raw_w, }
  }
}
