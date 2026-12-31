///|
fn assert_breakdown_invariants(
  values : Array[Int64],
  spans : Array[@layout.MetricSpan],
) -> Unit raise {
  assert_eq(spans.length(), values.length())
  let mut cursor : Int32 = 0
  let mut total_width : Int32 = 0
  for i = 0; i < spans.length(); i = i + 1 {
    let s = spans[i]
    assert_eq(s.x, cursor)
    assert_true(s.width >= 0)
    if values[i] > 0L {
      assert_true(s.width >= 1)
    } else {
      assert_eq(s.width, 0)
    }
    cursor = cursor + s.width
    total_width = total_width + s.width
  }
  assert_eq(total_width, 1000)
  assert_eq(cursor, 1000)
}

///|
test "scale_milli_to_px is exact and overflow-safe for huge Int64 values" {
  assert_eq(@layout.scale_milli_to_px(0L, 1000L, 400), 0)
  assert_eq(@layout.scale_milli_to_px(-5L, 1000L, 400), 0)
  assert_eq(@layout.scale_milli_to_px(500L, 0L, 400), 0)
  assert_eq(@layout.scale_milli_to_px(500L, 1000L, 400), 200)
  assert_eq(@layout.scale_milli_to_px(1500L, 1000L, 400), 400)
  // 1_000_000_000 in milli-units (10^12)
  assert_eq(
    @layout.scale_milli_to_px(500_000_000_000L, 1_000_000_000_000L, 760),
    380,
  )
  assert_eq(
    @layout.scale_milli_to_px(1_000_000_000_000L, 1_000_000_000_000L, 760),
    760,
  )
  // Near INT64_MAX (where val * px would overflow signed 64-bit!)
  let huge_max = 9_000_000_000_000_000_000L
  let huge_half = 4_500_000_000_000_000_000L
  let huge_quarter = 2_250_000_000_000_000_000L
  assert_eq(@layout.scale_milli_to_px(huge_half, huge_max, 760), 380)
  assert_eq(@layout.scale_milli_to_px(huge_quarter, huge_max, 760), 190)
  assert_eq(@layout.scale_milli_to_px(huge_max - 1L, huge_max, 760), 760)
  let i64_max = 9_223_372_036_854_775_807L
  assert_eq(@layout.scale_milli_to_px(i64_max / 2L, i64_max, 1000), 500)
}

///|
test "breakdown_spans handles empty, single item, zero, extreme ratios, and 16 max-scale items" {
  // Empty input
  assert_eq(@layout.breakdown_spans([]).length(), 0)
  // Single positive item occupies full 0..1000 span
  let single = [500_000L]
  let single_spans = @layout.breakdown_spans(single)
  assert_breakdown_invariants(single, single_spans)
  assert_eq(single_spans[0].x, 0)
  assert_eq(single_spans[0].width, 1000)
  // Positive sliver (1 vs 1_000_000_000_000) never gets width 0; zero gets width 0
  let extreme = [1_000_000_000_000L, 1L, 0L]
  let extreme_spans = @layout.breakdown_spans(extreme)
  assert_breakdown_invariants(extreme, extreme_spans)
  assert_true(extreme_spans[1].width >= 1)
  assert_eq(extreme_spans[2].width, 0)
  // 16 items near schema maximum of 1_000_000_000_000 milli-units
  let sixteen : Array[Int64] = []
  for i = 0; i < 16; i = i + 1 {
    sixteen.push(1_000_000_000_000L - i.to_int64() * 1_000_000L)
  }
  let sixteen_spans = @layout.breakdown_spans(sixteen)
  assert_breakdown_invariants(sixteen, sixteen_spans)
  // 15 schema-max items plus 1 tiny item
  let fifteen_plus_one : Array[Int64] = []
  for i = 0; i < 15; i = i + 1 {
    fifteen_plus_one.push(1_000_000_000_000L)
  }
  fifteen_plus_one.push(1L)
  let fifteen_plus_one_spans = @layout.breakdown_spans(fifteen_plus_one)
  assert_breakdown_invariants(fifteen_plus_one, fifteen_plus_one_spans)
}

///|
test "breakdown_percent_tenths rounds accurately and sums to 1000" {
  assert_eq(@layout.breakdown_percent_tenths([]).length(), 0)
  let exact = @layout.breakdown_percent_tenths([543_000L, 457_000L])
  assert_eq(exact, [543, 457])
  let with_zero = @layout.breakdown_percent_tenths([500_000L, 0L, 500_000L])
  assert_eq(with_zero, [500, 0, 500])
  // Equal thirds must sum to 1000 rather than 999
  let thirds = @layout.breakdown_percent_tenths([1L, 1L, 1L])
  assert_eq(thirds.length(), 3)
  let mut thirds_sum : Int32 = 0
  for p in thirds {
    assert_true(p == 333 || p == 334)
    thirds_sum = thirds_sum + p
  }
  assert_eq(thirds_sum, 1000)
  // 16 large items near schema max sum to 1000
  let sixteen : Array[Int64] = []
  for i = 0; i < 16; i = i + 1 {
    sixteen.push(1_000_000_000_000L - i.to_int64() * 1_000_000L)
  }
  let sixteen_pct = @layout.breakdown_percent_tenths(sixteen)
  assert_eq(sixteen_pct.length(), 16)
  let mut sixteen_sum : Int32 = 0
  for p in sixteen_pct {
    assert_true(p > 0)
    sixteen_sum = sixteen_sum + p
  }
  assert_eq(sixteen_sum, 1000)
  // Int64 sum overflow safety
  let huge = @layout.breakdown_percent_tenths([
    6_000_000_000_000_000_000L, 6_000_000_000_000_000_000L,
  ])
  assert_eq(huge, [500, 500])
}

///|
test "bar_scale handles absent, interior, within-2x, exact-2x, and over-2x thresholds" {
  // No threshold
  let plain = @layout.bar_scale([120_000L, 456_000L, 0L], None)
  assert_eq(plain.max_milli, 456_000L)
  assert_eq(plain.threshold_x, None)
  // Empty and zero bars without threshold
  let empty_scale = @layout.bar_scale([], None)
  assert_eq(empty_scale.max_milli, 0L)
  assert_eq(empty_scale.threshold_x, None)
  // Threshold inside the bar range
  let inside = @layout.bar_scale([120_000L, 500_000L], Some(250_000L))
  assert_eq(inside.max_milli, 500_000L)
  assert_eq(inside.threshold_x, Some(500))
  // Threshold larger than bar maximum but within 2x raises the scale
  let raised = @layout.bar_scale([456_000L], Some(800_000L))
  assert_eq(raised.max_milli, 800_000L)
  assert_eq(raised.threshold_x, Some(1000))
  // Threshold exactly 2x the bar maximum raises the scale to 2x
  let exact_2x = @layout.bar_scale([500_000L], Some(1_000_000L))
  assert_eq(exact_2x.max_milli, 1_000_000L)
  assert_eq(exact_2x.threshold_x, Some(1000))
  // Threshold above 2x keeps scale at bar maximum and sets threshold_x to None
  let over_2x = @layout.bar_scale([500_000L], Some(1_000_001L))
  assert_eq(over_2x.max_milli, 500_000L)
  assert_eq(over_2x.threshold_x, None)
  // Near Int64 max overflow safety in 2x comparison
  let half_max = 4_611_686_018_427_387_903L
  let i64_max = 9_223_372_036_854_775_807L
  let huge_over = @layout.bar_scale([half_max], Some(i64_max))
  assert_eq(huge_over.max_milli, half_max)
  assert_eq(huge_over.threshold_x, None)
}

///|
test "bar_span computes single values, ranges, min width 3, and stays within 0..1000" {
  let scale : @layout.BarScale = { max_milli: 1000L, threshold_x: None, }
  // Zero value has width 0
  let zero = @layout.bar_span(0L, 0L, scale)
  assert_eq(zero.x, 0)
  assert_eq(zero.width, 0)
  // Single value from 0
  let half = @layout.bar_span(0L, 500L, scale)
  assert_eq(half.x, 0)
  assert_eq(half.width, 500)
  let full = @layout.bar_span(0L, 1000L, scale)
  assert_eq(full.x, 0)
  assert_eq(full.width, 1000)
  // Range with min > 0
  let range = @layout.bar_span(200L, 600L, scale)
  assert_eq(range.x, 200)
  assert_eq(range.width, 400)
  assert_true(range.x + range.width <= 1000)
  // Minimum width 3 for tiny positive value
  let huge_scale : @layout.BarScale = {
    max_milli: 1_000_000_000_000L,
    threshold_x: None,
  }
  let tiny = @layout.bar_span(0L, 1L, huge_scale)
  assert_eq(tiny.x, 0)
  assert_eq(tiny.width, 3)
  // Equal-endpoint range inside plot gets minimum width 3
  let point_mid = @layout.bar_span(500L, 500L, scale)
  assert_true(point_mid.x >= 0)
  assert_eq(point_mid.width, 3)
  assert_true(point_mid.x + point_mid.width <= 1000)
  // Equal-endpoint range at max never extends beyond 1000
  let point_top = @layout.bar_span(
    1_000_000_000_000L, 1_000_000_000_000L, huge_scale,
  )
  assert_true(point_top.x >= 0)
  assert_eq(point_top.width, 3)
  assert_true(point_top.x + point_top.width <= 1000)
  // Value exceeding scale never extends beyond 1000
  let clamped = @layout.bar_span(0L, 2000L, scale)
  assert_eq(clamped.x, 0)
  assert_true(clamped.width <= 1000)
  assert_true(clamped.x + clamped.width <= 1000)
}
