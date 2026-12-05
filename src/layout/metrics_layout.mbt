///|
const I64_MAX : Int64 = 9_223_372_036_854_775_807L

///|
const I64_HALF_MAX : Int64 = 4_611_686_018_427_387_903L

///|
const BREAKDOWN_DEFAULT_WIDTH : Int32 = 760

///|
const BREAKDOWN_MIN_WIDTH : Int32 = 64

///|
const BREAKDOWN_PAD_X : Int32 = 16

///|
const BREAKDOWN_PAD_Y : Int32 = 12

///|
const BREAKDOWN_BAR_H : Int32 = 30

///|
const BARS_MARGIN_X : Int32 = 16

///|
const BARS_MARGIN_TOP_PLAIN : Int32 = 14

///|
const BARS_MARGIN_TOP_THRESHOLD : Int32 = 32

///|
const BARS_MARGIN_BOTTOM : Int32 = 16

///|
const BARS_LABEL_MIN_W : Int32 = 120

///|
const BARS_LABEL_MAX_W : Int32 = 260

///|
const BARS_LABEL_GAP : Int32 = 14

///|
const BARS_PLOT_W : Int32 = 380

///|
const BARS_VALUE_GAP : Int32 = 14

///|
const BARS_VALUE_MIN_W : Int32 = 64

///|
const BARS_CLAMP_GUIDE_OFFSET : Int32 = 14

///|
const BARS_BAR_H : Int32 = 20

///|
const BARS_ROW_H : Int32 = 36

///|
const BARS_ROW_H_NOTE : Int32 = 50

///|
const BARS_ROW_GAP : Int32 = 8

///|
const BARS_MIN_BAR_PX : Int32 = 4

///|
const BARS_CHAR_PX : Int32 = 8

///|
/// Input item for a stacked `ev-metrics` breakdown bar in `Int64` milli-units.
#derive(Debug, Eq)
pub(all) struct BreakdownInput {
  label : String
  value_milli : Int64
  raw_value : String
  tone : String
}

///|
/// Input item for a horizontal value or min-max range bar in `Int64` milli-units.
#derive(Debug, Eq)
pub(all) struct MetricBarInput {
  label : String
  min_milli : Int64
  max_milli : Int64
  is_range : Bool
  raw_display : String
  note : String?
  tone : String
}

///|
/// Optional threshold guideline for horizontal `ev-metrics` bar charts.
#derive(Debug, Eq)
pub(all) struct MetricThresholdInput {
  value_milli : Int64
  raw_value : String
  label : String?
}

///|
/// Positioned integer segment of a stacked breakdown bar.
/// `percent_tenths` encodes fixed-point tenths of a percent (for example `543` = `54.3%`).
#derive(Debug, Eq)
pub(all) struct BreakdownSegment {
  label : String
  raw_value : String
  tone : String
  percent_tenths : Int32
  x : Int32
  y : Int32
  width : Int32
  height : Int32
}

///|
/// Complete pure-integer layout of a stacked breakdown bar.
#derive(Debug, Eq)
pub(all) struct BreakdownLayout {
  width : Int32
  height : Int32
  bar_x : Int32
  bar_y : Int32
  bar_width : Int32
  bar_height : Int32
  total_milli : Int64
  segments : Array[BreakdownSegment]
}

///|
/// Positioned horizontal row for a single value or range metric bar.
#derive(Debug, Eq)
pub(all) struct MetricBarRow {
  label : String
  raw_display : String
  note : String?
  tone : String
  is_range : Bool
  row_y : Int32
  bar_x : Int32
  bar_y : Int32
  bar_width : Int32
  bar_height : Int32
  value_label_x : Int32
  value_label_y : Int32
}

///|
/// Positioned vertical guideline for a threshold or clamped right-edge break limit.
#derive(Debug, Eq)
pub(all) struct MetricThresholdGuide {
  x : Int32
  y1 : Int32
  y2 : Int32
  label : String
  clamped : Bool
}

///|
/// Complete pure-integer layout of a horizontal `ev-metrics` bar chart.
#derive(Debug, Eq)
pub(all) struct MetricBarsLayout {
  width : Int32
  height : Int32
  plot_x : Int32
  plot_y : Int32
  plot_width : Int32
  plot_height : Int32
  scale_max_milli : Int64
  unit : String?
  rows : Array[MetricBarRow]
  threshold : MetricThresholdGuide?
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
  let s = px.to_int64()
  let half = max_val / 2L
  let budget = I64_MAX - half
  if val <= budget / s {
    return ((val * s + half) / max_val).to_int()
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
  if rem << 1 >= den {
    q = q + 1UL
  }
  let limit = px.to_uint64()
  if q > limit {
    px
  } else {
    q.to_int()
  }
}

///|
/// Format integer tenths of a percent (`543` -> `"54.3%"`, `500` -> `"50%"`, `0` -> `"0%"`).
pub fn format_percent_tenths(tenths : Int32) -> String {
  let t = if tenths < 0 { 0 } else { tenths }
  let whole = t / 10
  let frac = t % 10
  if frac == 0 {
    whole.to_string() + "%"
  } else {
    whole.to_string() + "." + frac.to_string() + "%"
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
fn build_threshold_label(t : MetricThresholdInput, unit : String?) -> String {
  let unit_suffix = match unit {
    Some(u) => if u.is_empty() { "" } else { " " + u }
    None => ""
  }
  match t.label {
    Some(lbl) =>
      if lbl.is_empty() {
        t.raw_value + unit_suffix
      } else {
        lbl + " (" + t.raw_value + unit_suffix + ")"
      }
    None => t.raw_value + unit_suffix
  }
}

///|
/// Lay out a stacked proportional breakdown bar in pure integer coordinates.
/// Every positive item receives at least `2px` visible width whenever space permits,
/// while guaranteeing `sum(segment.width) == bar_width` and a flush trailing edge.
pub fn layout_breakdown_bar(
  items : Array[BreakdownInput],
  total_width? : Int32,
) -> BreakdownLayout {
  let w = match total_width {
    Some(v) => max_int(BREAKDOWN_MIN_WIDTH, v)
    None => BREAKDOWN_DEFAULT_WIDTH
  }
  let bar_x = BREAKDOWN_PAD_X
  let bar_y = BREAKDOWN_PAD_Y
  let bar_width = max_int(0, w - BREAKDOWN_PAD_X * 2)
  let bar_height = BREAKDOWN_BAR_H
  let height = BREAKDOWN_BAR_H + BREAKDOWN_PAD_Y * 2
  let n = items.length()
  if n == 0 || bar_width == 0 {
    return {
      width: w,
      height,
      bar_x,
      bar_y,
      bar_width,
      bar_height,
      total_milli: 0L,
      segments: [],
    }
  }
  let raw_vals : Array[Int64] = []
  let is_pos : Array[Bool] = []
  let mut pos_count : Int32 = 0
  for item in items {
    if item.value_milli > 0L {
      raw_vals.push(item.value_milli)
      is_pos.push(true)
      pos_count = pos_count + 1
    } else {
      raw_vals.push(0L)
      is_pos.push(false)
    }
  }
  let (total_milli, raw_overflow) = sum_non_negative_i64(raw_vals)
  if total_milli == 0L || pos_count == 0 {
    return {
      width: w,
      height,
      bar_x,
      bar_y,
      bar_width,
      bar_height,
      total_milli: 0L,
      segments: [],
    }
  }
  // If raw values overflow signed Int64 when summed, shift uniformly until exact sum fits.
  let scaled_vals : Array[Int64] = []
  for v in raw_vals {
    scaled_vals.push(v)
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

  let min_px : Int32 = if pos_count * 2 <= bar_width {
    2
  } else if pos_count <= bar_width {
    1
  } else {
    0
  }
  let widths : Array[Int32] = []
  let mut width_sum : Int32 = 0
  for i = 0; i < n; i = i + 1 {
    if is_pos[i] {
      let raw_px = scale_milli_to_px(scaled_vals[i], scaled_total, bar_width)
      let seg_w = max_int(min_px, raw_px)
      widths.push(seg_w)
      width_sum = width_sum + seg_w
    } else {
      widths.push(0)
    }
  }

  // Reconcile rounding or min-width lift so sum(widths) == bar_width exactly.
  if width_sum < bar_width {
    let mut best_idx : Int32 = -1
    let mut best_w : Int32 = -1
    for i = 0; i < n; i = i + 1 {
      if is_pos[i] && widths[i] > best_w {
        best_w = widths[i]
        best_idx = i
      }
    }
    if best_idx >= 0 {
      widths[best_idx] = widths[best_idx] + (bar_width - width_sum)
    }
  } else if width_sum > bar_width {
    let mut excess = width_sum - bar_width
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

  let segments : Array[BreakdownSegment] = []
  let mut cur_x = bar_x
  for i = 0; i < n; i = i + 1 {
    let item = items[i]
    let pct = if is_pos[i] {
      scale_milli_to_px(scaled_vals[i], scaled_total, 1000)
    } else {
      0
    }
    let seg_w = widths[i]
    segments.push({
      label: item.label,
      raw_value: item.raw_value,
      tone: item.tone,
      percent_tenths: pct,
      x: cur_x,
      y: bar_y,
      width: seg_w,
      height: bar_height,
    })
    cur_x = cur_x + seg_w
  }
  {
    width: w,
    height,
    bar_x,
    bar_y,
    bar_width,
    bar_height,
    total_milli,
    segments,
  }
}

///|
/// Lay out a horizontal value/range bar chart using pure `Int64` fixed-point scaling.
/// When `threshold` exceeds `2 * max(bars)`, the scale stays at `max(bars)` and a
/// clamped right-edge break guide is emitted at `plot_x + plot_width + 14`.
pub fn layout_metric_bars(
  items : Array[MetricBarInput],
  unit? : String,
  threshold? : MetricThresholdInput,
) -> MetricBarsLayout {
  if items.is_empty() {
    return {
      width: 0,
      height: 0,
      plot_x: 0,
      plot_y: 0,
      plot_width: 0,
      plot_height: 0,
      scale_max_milli: 0L,
      unit,
      rows: [],
      threshold: None,
    }
  }
  let mut max_label_units : Int32 = 0
  let unit_extra_units : Int32 = match unit {
    Some(u) => if u.is_empty() { 0 } else { 1 + estimate_text_units(u) }
    None => 0
  }
  let mut max_val_units : Int32 = 0
  let mut max_bar = 0L
  for item in items {
    max_label_units = max_int(max_label_units, estimate_text_units(item.label))
    max_val_units = max_int(
      max_val_units,
      estimate_text_units(item.raw_display) + unit_extra_units,
    )
    let lo = if item.min_milli > 0L { item.min_milli } else { 0L }
    let raw_hi = if item.max_milli > 0L { item.max_milli } else { 0L }
    let hi = if item.is_range && raw_hi < lo { lo } else { raw_hi }
    if hi > max_bar {
      max_bar = hi
    }
  }
  let label_w = max_int(
    BARS_LABEL_MIN_W,
    min_int(BARS_LABEL_MAX_W, max_label_units * BARS_CHAR_PX + 16),
  )
  let value_gutter_w = max_int(
    BARS_VALUE_MIN_W,
    max_val_units * BARS_CHAR_PX + 16,
  )
  let plot_x = BARS_MARGIN_X + label_w + BARS_LABEL_GAP
  let plot_width = BARS_PLOT_W

  let mut scale_max = max_bar
  let mut has_guide = false
  let mut guide_x : Int32 = 0
  let mut guide_label = ""
  let mut guide_clamped = false
  match threshold {
    Some(t) =>
      if t.value_milli > 0L {
        has_guide = true
        guide_label = build_threshold_label(t, unit)
        if max_bar == 0L {
          scale_max = t.value_milli
          guide_clamped = false
          guide_x = plot_x +
            scale_milli_to_px(t.value_milli, scale_max, plot_width)
        } else if threshold_within_double(t.value_milli, max_bar) {
          scale_max = if t.value_milli > max_bar {
            t.value_milli
          } else {
            max_bar
          }
          guide_clamped = false
          guide_x = plot_x +
            scale_milli_to_px(t.value_milli, scale_max, plot_width)
        } else {
          scale_max = max_bar
          guide_clamped = true
          guide_x = plot_x + plot_width + BARS_CLAMP_GUIDE_OFFSET
        }
      }
    None => ()
  }

  let plot_y = if has_guide {
    BARS_MARGIN_TOP_THRESHOLD
  } else {
    BARS_MARGIN_TOP_PLAIN
  }
  let value_label_x = if guide_clamped {
    plot_x + plot_width + BARS_CLAMP_GUIDE_OFFSET + BARS_VALUE_GAP
  } else {
    plot_x + plot_width + BARS_VALUE_GAP
  }

  let rows : Array[MetricBarRow] = []
  let mut cur_y = plot_y
  for i = 0; i < items.length(); i = i + 1 {
    let item = items[i]
    let row_h = if has_non_empty_text(item.note) {
      BARS_ROW_H_NOTE
    } else {
      BARS_ROW_H
    }
    let bar_y = cur_y + (BARS_ROW_H - BARS_BAR_H) / 2
    let lo = if item.min_milli > 0L { item.min_milli } else { 0L }
    let raw_hi = if item.max_milli > 0L { item.max_milli } else { 0L }
    let hi = if item.is_range && raw_hi < lo { lo } else { raw_hi }
    let (bar_x, bar_width) = if item.is_range {
      let start_px = scale_milli_to_px(lo, scale_max, plot_width)
      let end_px = scale_milli_to_px(hi, scale_max, plot_width)
      let raw_bw = max_int(BARS_MIN_BAR_PX, end_px - start_px)
      if start_px + raw_bw > plot_width {
        let clamped_bw = min_int(raw_bw, plot_width)
        (plot_x + max_int(0, plot_width - clamped_bw), clamped_bw)
      } else {
        (plot_x + start_px, raw_bw)
      }
    } else if hi > 0L {
      (
        plot_x,
        max_int(BARS_MIN_BAR_PX, scale_milli_to_px(hi, scale_max, plot_width)),
      )
    } else {
      (plot_x, 0)
    }
    rows.push({
      label: item.label,
      raw_display: item.raw_display,
      note: item.note,
      tone: item.tone,
      is_range: item.is_range,
      row_y: cur_y,
      bar_x,
      bar_y,
      bar_width,
      bar_height: BARS_BAR_H,
      value_label_x,
      value_label_y: bar_y + BARS_BAR_H / 2 + 4,
    })
    cur_y = cur_y + row_h
    if i + 1 < items.length() {
      cur_y = cur_y + BARS_ROW_GAP
    }
  }
  let plot_height = cur_y - plot_y
  let guide : MetricThresholdGuide? = if has_guide {
    Some({
      x: guide_x,
      y1: plot_y - 4,
      y2: plot_y + plot_height + 4,
      label: guide_label,
      clamped: guide_clamped,
    })
  } else {
    None
  }
  let base_w = value_label_x + value_gutter_w + BARS_MARGIN_X
  let total_width = if has_guide {
    max_int(
      base_w,
      guide_x + estimate_text_units(guide_label) * 4 + BARS_MARGIN_X,
    )
  } else {
    base_w
  }
  let total_height = plot_y + plot_height + BARS_MARGIN_BOTTOM
  {
    width: total_width,
    height: total_height,
    plot_x,
    plot_y,
    plot_width,
    plot_height,
    scale_max_milli: scale_max,
    unit,
    rows,
    threshold: guide,
  }
}
