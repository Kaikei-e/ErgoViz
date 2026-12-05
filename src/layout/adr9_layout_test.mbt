///|
fn assert_ortho_segment(seg : @layout.ConnectorSegment) -> Unit raise {
  let is_v = seg.x1 == seg.x2 && seg.y1 < seg.y2
  let is_h = seg.y1 == seg.y2 && seg.x1 < seg.x2
  assert_true(is_v || is_h)
}

///|
fn seg_intersects_box_interior(
  seg : @layout.ConnectorSegment,
  x : Int32,
  y : Int32,
  w : Int32,
  h : Int32,
) -> Bool {
  if seg.y1 == seg.y2 {
    let inside_y = seg.y1 > y && seg.y1 < y + h
    let overlaps_x = seg.x2 > x && seg.x1 < x + w
    inside_y && overlaps_x
  } else {
    let inside_x = seg.x1 > x && seg.x1 < x + w
    let overlaps_y = seg.y2 > y && seg.y1 < y + h
    inside_x && overlaps_y
  }
}

///|
fn segments_touch_or_cross(
  a : @layout.ConnectorSegment,
  b : @layout.ConnectorSegment,
) -> Bool {
  let a_h = a.y1 == a.y2
  let b_h = b.y1 == b.y2
  if a_h && b_h {
    a.y1 == b.y1 && a.x1 <= b.x2 && b.x1 <= a.x2
  } else if !a_h && !b_h {
    a.x1 == b.x1 && a.y1 <= b.y2 && b.y1 <= a.y2
  } else if a_h {
    b.x1 >= a.x1 && b.x1 <= a.x2 && a.y1 >= b.y1 && a.y1 <= b.y2
  } else {
    a.x1 >= b.x1 && a.x1 <= b.x2 && b.y1 >= a.y1 && b.y1 <= a.y2
  }
}

///|
fn assert_flow_invariants(
  laid : @layout.FlowLayout,
  expected_boxes : Int32,
  expected_edges : Int32,
) -> Unit raise {
  assert_eq(laid.boxes.length(), expected_boxes)
  assert_eq(laid.edges.length(), expected_edges)
  assert_true(laid.width > 0)
  assert_true(laid.height > 0)
  for i = 0; i < laid.boxes.length(); i = i + 1 {
    let b = laid.boxes[i]
    assert_eq(b.col, i)
    assert_true(b.width >= 148)
    assert_true(b.height >= 44)
    assert_true(b.x >= 0 && b.x + b.width <= laid.width)
    assert_true(b.y >= 0 && b.y + b.height <= laid.height)
    for j = i + 1; j < laid.boxes.length(); j = j + 1 {
      let o = laid.boxes[j]
      // Distinct columns progress strictly left to right without overlap.
      assert_true(b.x + b.width < o.x)
    }
  }
  for z in laid.zones {
    assert_true(z.zone != "neutral" && !z.zone.is_empty())
    assert_true(z.width > 0 && z.height > 0)
    assert_true(z.x >= 0 && z.x + z.width <= laid.width)
    assert_true(z.y >= 0 && z.y + z.height <= laid.height)
  }
  for i = 0; i + 1 < laid.zones.length(); i = i + 1 {
    assert_true(laid.zones[i].x + laid.zones[i].width < laid.zones[i + 1].x)
  }
  for l in laid.lanes {
    assert_true(l.width > 0 && l.height > 0)
    assert_true(l.x >= 0 && l.x + l.width <= laid.width)
    assert_true(l.y >= 0 && l.y + l.height <= laid.height)
  }
  for e in laid.edges {
    assert_true(e.segments.length() >= 1)
    assert_true(
      e.arrow_dir == "right" ||
      e.arrow_dir == "left" ||
      e.arrow_dir == "down" ||
      e.arrow_dir == "up",
    )
    assert_true(e.arrow_tip_x >= 0 && e.arrow_tip_x <= laid.width)
    assert_true(e.arrow_tip_y >= 0 && e.arrow_tip_y <= laid.height)
    assert_true(e.label_x >= 0 && e.label_x <= laid.width)
    assert_true(e.label_y >= 0 && e.label_y <= laid.height)
    for seg in e.segments {
      assert_ortho_segment(seg)
      assert_true(seg.x1 >= 0 && seg.x2 <= laid.width)
      assert_true(seg.y1 >= 0 && seg.y2 <= laid.height)
      for b in laid.boxes {
        assert_false(
          seg_intersects_box_interior(seg, b.x, b.y, b.width, b.height),
        )
      }
    }
  }
}

///|
fn make_step(
  id : String,
  label : String,
  lane? : String,
  note? : String,
  kind~ : String = "step",
  zone~ : String = "neutral",
) -> @layout.FlowStepInput {
  { id, label, lane, note, kind, zone, }
}

///|
test "default_flow_limits and is_compact_flow boundaries" {
  let lim = @layout.default_flow_limits()
  assert_eq(lim.max_steps, 12)
  assert_eq(lim.max_lanes, 5)
  assert_eq(lim.max_label_units, 40)
  assert_eq(lim.max_note_units, 48)
  // Empty steps rejected
  let empty_flow : @layout.FlowLayoutInput = {
    title: "Empty",
    lanes: [],
    steps: [],
    edges: [],
  }
  assert_false(@layout.is_compact_flow(empty_flow))
  // Exact 12 steps accepted, 13 rejected
  let steps12 : Array[@layout.FlowStepInput] = []
  for i = 0; i < 12; i = i + 1 {
    steps12.push(make_step("s" + i.to_string(), "Step"))
  }
  assert_true(
    @layout.is_compact_flow({
      title: "12",
      lanes: [],
      steps: steps12,
      edges: [],
    }),
  )
  let steps13 : Array[@layout.FlowStepInput] = []
  for i = 0; i < 13; i = i + 1 {
    steps13.push(make_step("s" + i.to_string(), "Step"))
  }
  assert_false(
    @layout.is_compact_flow({
      title: "13",
      lanes: [],
      steps: steps13,
      edges: [],
    }),
  )
  // Exact 5 lanes accepted, 6 rejected
  let lanes5 : Array[@layout.FlowLaneInput] = []
  for i = 0; i < 5; i = i + 1 {
    lanes5.push({ id: "l" + i.to_string(), label: "Lane", })
  }
  assert_true(
    @layout.is_compact_flow({
      title: "5L",
      lanes: lanes5,
      steps: [make_step("s0", "A", lane="l0")],
      edges: [],
    }),
  )
  let lanes6 : Array[@layout.FlowLaneInput] = []
  for i = 0; i < 6; i = i + 1 {
    lanes6.push({ id: "l" + i.to_string(), label: "Lane", })
  }
  assert_false(
    @layout.is_compact_flow({
      title: "6L",
      lanes: lanes6,
      steps: [make_step("s0", "A", lane="l0")],
      edges: [],
    }),
  )
  // UAX #11 Japanese width boundaries: 20 kanji = 40 units (ok), 21 kanji = 42 units (reject)
  let jp40 = "あいうえおかきくけこさしすせそたちつてと"
  let jp42 = "あいうえおかきくけこさしすせそたちつてとな"
  assert_true(
    @layout.is_compact_flow({
      title: "JP",
      lanes: [{ id: "l0", label: jp40, }],
      steps: [make_step("s0", jp40, lane="l0")],
      edges: [],
    }),
  )
  assert_false(
    @layout.is_compact_flow({
      title: "JP-step-over",
      lanes: [],
      steps: [make_step("s0", jp42)],
      edges: [],
    }),
  )
  assert_false(
    @layout.is_compact_flow({
      title: "JP-lane-over",
      lanes: [{ id: "l0", label: jp42, }],
      steps: [make_step("s0", "OK", lane="l0")],
      edges: [],
    }),
  )
  // Note units: 24 kanji = 48 units (ok), 25 kanji = 50 units (reject)
  let note48 = "一二三四五六七八九十百千万億兆京あいうえおかきく"
  let note50 = "一二三四五六七八九十百千万億兆京あいうえおかきくけ"
  assert_true(
    @layout.is_compact_flow({
      title: "Note-ok",
      lanes: [],
      steps: [make_step("s0", "OK", note=note48)],
      edges: [],
    }),
  )
  assert_false(
    @layout.is_compact_flow({
      title: "Note-over",
      lanes: [],
      steps: [make_step("s0", "OK", note=note50)],
      edges: [],
    }),
  )
  // Custom limits
  let strict : @layout.FlowCompactLimits = {
    max_steps: 2,
    max_lanes: 1,
    max_label_units: 6,
    max_note_units: 6,
  }
  assert_true(
    @layout.is_compact_flow(
      {
        title: "Strict",
        lanes: [{ id: "a", label: "Go", }],
        steps: [make_step("s1", "One", lane="a")],
        edges: [],
      },
      limits=strict,
    ),
  )
  assert_false(
    @layout.is_compact_flow(
      {
        title: "Strict-fail",
        lanes: [{ id: "a", label: "TooLong", }],
        steps: [make_step("s1", "One", lane="a")],
        edges: [],
      },
      limits=strict,
    ),
  )
}

///|
test "layout_compact_flow handles empty input safely" {
  let laid = @layout.layout_compact_flow({
    title: "Empty",
    lanes: [],
    steps: [],
    edges: [],
  })
  assert_eq(laid.width, 0)
  assert_eq(laid.height, 0)
  assert_eq(laid.zones.length(), 0)
  assert_eq(laid.lanes.length(), 0)
  assert_eq(laid.boxes.length(), 0)
  assert_eq(laid.edges.length(), 0)
}

///|
test "layout_compact_flow swimlanes, spanning gate, zones, bypasses, and japanese width" {
  let input : @layout.FlowLayoutInput = {
    title: "Migration Flow",
    lanes: [
      { id: "go", label: "Go サービス", },
      { id: "wire", label: "配線・ルーティング", },
      { id: "py", label: "Python 旧基盤", },
    ],
    steps: [
      make_step(
        "s0",
        "デュアルライト開始",
        lane="go",
        note="可逆フェーズ",
        kind="start",
        zone="reversible",
      ),
      make_step(
        "s1",
        "トラフィック切替",
        lane="wire",
        zone="reversible",
      ),
      make_step(
        "g0",
        "退役ゲート承認",
        note="SLO・差分ゼロ確認",
        kind="gate",
        zone="gate",
      ),
      make_step("s2", "旧ワーカー停止", lane="py", zone="irreversible"),
      make_step(
        "s3",
        "スキーマ削除完了",
        lane="py",
        kind="end",
        zone="irreversible",
      ),
      make_step("s4", "監査ログ保管", kind="step", zone="neutral"),
    ],
    edges: [
      { from: "s0", to: "s1", label: Some("10%→100%"), },
      { from: "s1", to: "g0", label: None, },
      { from: "g0", to: "s2", label: Some("GO"), },
      { from: "s2", to: "s3", label: None, },
      { from: "s3", to: "s4", label: None, },
      // Non-adjacent forward jump (top bypass)
      { from: "s0", to: "g0", label: Some("指標同期"), },
      // Backward rollback edge (bottom bypass)
      { from: "g0", to: "s0", label: Some("NO-GO 戻し"), },
      // Unknown IDs must be ignored without trapping
      { from: "missing", to: "s0", label: None, },
      { from: "s0", to: "ghost", label: None, },
    ],
  }
  let laid = @layout.layout_compact_flow(input)
  assert_flow_invariants(laid, 6, 7)
  // 3 swimlane tracks stacked vertically without overlap
  assert_eq(laid.lanes.length(), 3)
  assert_true(laid.lanes[0].y + laid.lanes[0].height < laid.lanes[1].y)
  assert_true(laid.lanes[1].y + laid.lanes[1].height < laid.lanes[2].y)
  // 3 contiguous non-neutral zone bands: reversible (0..1), gate (2..2), irreversible (3..4)
  assert_eq(laid.zones.length(), 3)
  assert_eq(laid.zones[0].zone, "reversible")
  assert_eq(laid.zones[1].zone, "gate")
  assert_eq(laid.zones[2].zone, "irreversible")
  assert_true(laid.zones[0].x <= laid.boxes[0].x)
  assert_true(
    laid.zones[0].x + laid.zones[0].width >=
    laid.boxes[1].x + laid.boxes[1].width,
  )
  assert_true(laid.zones[1].x <= laid.boxes[2].x)
  assert_true(
    laid.zones[1].x + laid.zones[1].width >=
    laid.boxes[2].x + laid.boxes[2].width,
  )
  // Gate with lane=None spans across all 3 swimlanes
  let gate_box = laid.boxes[2]
  assert_true(gate_box.y >= laid.lanes[0].y)
  assert_true(gate_box.y < laid.lanes[0].y + laid.lanes[0].height)
  assert_true(gate_box.y + gate_box.height > laid.lanes[2].y)
  assert_true(
    gate_box.y + gate_box.height <= laid.lanes[2].y + laid.lanes[2].height,
  )
  // Non-gate step with lane=None sits in row 0
  let row0_box = laid.boxes[5]
  assert_true(row0_box.y >= laid.lanes[0].y)
  assert_true(
    row0_box.y + row0_box.height <= laid.lanes[0].y + laid.lanes[0].height,
  )
  // Generous CJK width padding: 9 wide chars = 18 units -> at least 18 * 8 + 32 = 176px
  assert_true(laid.boxes[0].width >= 176)
  // Lane gutter accommodates Japanese lane label without touching column 0
  let max_lane_units = @layout.estimate_text_units(
    "配線・ルーティング",
  )
  assert_true(laid.boxes[0].x - laid.lanes[0].x >= max_lane_units * 8 + 32)
  // Top bypass arrow points down, bottom rollback arrow points up
  assert_eq(laid.edges[5].arrow_dir, "down")
  assert_eq(laid.edges[6].arrow_dir, "up")
  // Straight horizontal connectors into and out of spanning gate
  assert_eq(laid.edges[1].segments.length(), 1)
  assert_eq(laid.edges[2].segments.length(), 1)
  // Deterministic on repeated calls
  assert_eq(laid, @layout.layout_compact_flow(input))
}

///|
test "layout_compact_flow single row without lanes reserves zone header space" {
  let no_zone = @layout.layout_compact_flow({
    title: "Plain",
    lanes: [],
    steps: [make_step("a", "Start"), make_step("b", "Done")],
    edges: [{ from: "a", to: "b", label: None, }],
  })
  let with_zone = @layout.layout_compact_flow({
    title: "Zoned",
    lanes: [],
    steps: [
      make_step("a", "Start", zone="reversible"),
      make_step("b", "Done", zone="irreversible"),
    ],
    edges: [{ from: "a", to: "b", label: None, }],
  })
  assert_flow_invariants(no_zone, 2, 1)
  assert_flow_invariants(with_zone, 2, 1)
  assert_eq(no_zone.zones.length(), 0)
  assert_eq(with_zone.zones.length(), 2)
  assert_true(with_zone.boxes[0].y - with_zone.zones[0].y >= 34)
}

///|
test "format_percent_tenths formatting cases" {
  assert_eq(@layout.format_percent_tenths(0), "0%")
  assert_eq(@layout.format_percent_tenths(5), "0.5%")
  assert_eq(@layout.format_percent_tenths(500), "50%")
  assert_eq(@layout.format_percent_tenths(543), "54.3%")
  assert_eq(@layout.format_percent_tenths(1000), "100%")
  assert_eq(@layout.format_percent_tenths(-10), "0%")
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
test "layout_breakdown_bar preserves total width sum, min 2px visibility, and overflow safety" {
  // Empty input
  let empty_bd = @layout.layout_breakdown_bar([])
  assert_eq(empty_bd.width, 760)
  assert_eq(empty_bd.total_milli, 0L)
  assert_eq(empty_bd.segments.length(), 0)
  // Tiny slivers alongside a huge dominant segment
  let items : Array[@layout.BreakdownInput] = [
    {
      label: "Primary",
      value_milli: 999_998_000L,
      raw_value: "999998",
      tone: "accent",
    },
    { label: "Tiny A", value_milli: 1_000L, raw_value: "1", tone: "warn", },
    { label: "Tiny B", value_milli: 1_000L, raw_value: "1", tone: "danger", },
    { label: "Zero", value_milli: 0L, raw_value: "0", tone: "neutral", },
  ]
  let bd = @layout.layout_breakdown_bar(items)
  assert_eq(bd.width, 760)
  assert_eq(bd.total_milli, 1_000_000_000L)
  assert_eq(bd.segments.length(), 4)
  assert_true(bd.segments[0].width >= 2)
  assert_true(bd.segments[1].width >= 2)
  assert_true(bd.segments[2].width >= 2)
  assert_eq(bd.segments[3].width, 0)
  let mut sum : Int32 = 0
  let mut cur_x = bd.bar_x
  for seg in bd.segments {
    assert_eq(seg.x, cur_x)
    assert_eq(seg.y, bd.bar_y)
    assert_eq(seg.height, bd.bar_height)
    sum = sum + seg.width
    cur_x = cur_x + seg.width
  }
  assert_eq(sum, bd.bar_width)
  assert_eq(cur_x, bd.bar_x + bd.bar_width)
  // Extreme Int64 values (> 9e15, even exceeding INT64_MAX combined)
  let huge_items : Array[@layout.BreakdownInput] = [
    {
      label: "Half A",
      value_milli: 6_000_000_000_000_000_000L,
      raw_value: "6e15",
      tone: "ok",
    },
    {
      label: "Half B",
      value_milli: 6_000_000_000_000_000_000L,
      raw_value: "6e15",
      tone: "accent",
    },
  ]
  let huge_bd = @layout.layout_breakdown_bar(huge_items, total_width=500)
  assert_eq(huge_bd.width, 500)
  assert_eq(huge_bd.segments.length(), 2)
  assert_eq(huge_bd.segments[0].percent_tenths, 500)
  assert_eq(huge_bd.segments[1].percent_tenths, 500)
  assert_eq(
    huge_bd.segments[0].width + huge_bd.segments[1].width,
    huge_bd.bar_width,
  )
  // Exact percent_tenths rounding
  let pct_items : Array[@layout.BreakdownInput] = [
    { label: "Go", value_milli: 543_000L, raw_value: "543", tone: "ok", },
    { label: "Py", value_milli: 457_000L, raw_value: "457", tone: "warn", },
  ]
  let pct_bd = @layout.layout_breakdown_bar(pct_items)
  assert_eq(pct_bd.segments[0].percent_tenths, 543)
  assert_eq(pct_bd.segments[1].percent_tenths, 457)
  assert_eq(
    pct_bd.segments[0].width + pct_bd.segments[1].width,
    pct_bd.bar_width,
  )
}

///|
test "layout_metric_bars handles empty, ranges, exact threshold, and clamped threshold" {
  let empty_bars = @layout.layout_metric_bars([])
  assert_eq(empty_bars.width, 0)
  assert_eq(empty_bars.height, 0)
  assert_eq(empty_bars.rows.length(), 0)
  assert_eq(empty_bars.threshold, None)
  // Clamped threshold: 10000 ms timeout vs 456 ms max bar (> 2x max_bar)
  let bars : Array[@layout.MetricBarInput] = [
    {
      label: "コンパイル p50",
      min_milli: 0L,
      max_milli: 120_000L,
      is_range: false,
      raw_display: "120",
      note: None,
      tone: "ok",
    },
    {
      label: "コンパイル範囲 p50–p99",
      min_milli: 120_000L,
      max_milli: 456_000L,
      is_range: true,
      raw_display: "120–456",
      note: Some("Wasmtime 計測"),
      tone: "accent",
    },
    {
      label: "ゼロ値",
      min_milli: 0L,
      max_milli: 0L,
      is_range: false,
      raw_display: "0",
      note: None,
      tone: "neutral",
    },
  ]
  let clamped_layout = @layout.layout_metric_bars(bars, unit="ms", threshold={
    value_milli: 10_000_000L,
    raw_value: "10000",
    label: Some("Timeout"),
  })
  assert_eq(clamped_layout.scale_max_milli, 456_000L)
  assert_eq(clamped_layout.unit, Some("ms"))
  assert_eq(clamped_layout.rows.length(), 3)
  assert_true(clamped_layout.plot_x >= 16 + 120 + 14)
  assert_true(clamped_layout.plot_x <= 16 + 260 + 14)
  match clamped_layout.threshold {
    Some(g) => {
      assert_true(g.clamped)
      assert_eq(g.x, clamped_layout.plot_x + clamped_layout.plot_width + 14)
      assert_true(g.y1 < g.y2)
      assert_true(clamped_layout.rows[0].value_label_x > g.x)
    }
    None => fail("expected clamped threshold guide")
  }
  // Single point bar starts at plot_x; range bar starts > plot_x; zero bar width is 0
  assert_eq(clamped_layout.rows[0].bar_x, clamped_layout.plot_x)
  assert_true(clamped_layout.rows[0].bar_width >= 4)
  assert_true(clamped_layout.rows[1].bar_x > clamped_layout.plot_x)
  assert_eq(
    clamped_layout.rows[1].bar_x + clamped_layout.rows[1].bar_width,
    clamped_layout.plot_x + clamped_layout.plot_width,
  )
  assert_eq(clamped_layout.rows[2].bar_width, 0)
  // Unclamped threshold: 800 ms <= 2 * 456 ms
  let exact_layout = @layout.layout_metric_bars(bars, unit="ms", threshold={
    value_milli: 800_000L,
    raw_value: "800",
    label: Some("Budget"),
  })
  assert_eq(exact_layout.scale_max_milli, 800_000L)
  match exact_layout.threshold {
    Some(g) => {
      assert_false(g.clamped)
      assert_eq(g.x, exact_layout.plot_x + exact_layout.plot_width)
    }
    None => fail("expected exact threshold guide")
  }
  // All-zero bars with positive threshold uses threshold as scale_max
  let zero_with_t = @layout.layout_metric_bars(
    [
      {
        label: "Zero",
        min_milli: 0L,
        max_milli: 0L,
        is_range: false,
        raw_display: "0",
        note: None,
        tone: "neutral",
      },
    ],
    threshold={ value_milli: 500_000L, raw_value: "500", label: None, },
  )
  assert_eq(zero_with_t.scale_max_milli, 500_000L)
  match zero_with_t.threshold {
    Some(g) => assert_false(g.clamped)
    None => fail("expected threshold guide for all-zero bars")
  }
  // Tiny equal-endpoint range gets min 4px and stays within plot bounds
  let top_point_range = @layout.layout_metric_bars([
    {
      label: "Max range",
      min_milli: 1_000_000_000_000L,
      max_milli: 1_000_000_000_000L,
      is_range: true,
      raw_display: "1e9–1e9",
      note: None,
      tone: "warn",
    },
  ])
  assert_eq(top_point_range.rows[0].bar_width, 4)
  assert_true(
    top_point_range.rows[0].bar_x + top_point_range.rows[0].bar_width <=
    top_point_range.plot_x + top_point_range.plot_width,
  )
}

///|
fn make_dep_refs(count : Int32) -> Array[@layout.DepNodeInput] {
  let out : Array[@layout.DepNodeInput] = []
  for i = 0; i < count; i = i + 1 {
    let n = i + 1
    let id = if n < 10 {
      "00000" + n.to_string()
    } else {
      "0000" + n.to_string()
    }
    let role = if i % 3 == 0 {
      "supersedes"
    } else if i % 3 == 1 {
      "depends-on"
    } else {
      "ref"
    }
    out.push({ id, role, })
  }
  out
}

///|
fn assert_dep_graph_invariants(
  laid : @layout.DepGraphLayout,
  expected_refs : Int32,
) -> Unit raise {
  assert_eq(laid.nodes.length(), expected_refs + 1)
  assert_eq(laid.edges.length(), expected_refs)
  assert_true(laid.width > 0 && laid.height > 0)
  let mut cur_count : Int32 = 0
  let mut cur_node = laid.nodes[0]
  for i = 0; i < laid.nodes.length(); i = i + 1 {
    let n = laid.nodes[i]
    assert_true(n.width > 0 && n.height > 0)
    assert_true(n.x >= 0 && n.x + n.width <= laid.width)
    assert_true(n.y >= 0 && n.y + n.height <= laid.height)
    if n.is_current {
      cur_count = cur_count + 1
      cur_node = n
    }
    for j = i + 1; j < laid.nodes.length(); j = j + 1 {
      let o = laid.nodes[j]
      let disjoint = n.x + n.width <= o.x ||
        o.x + o.width <= n.x ||
        n.y + n.height <= o.y ||
        o.y + o.height <= n.y
      assert_true(disjoint)
    }
  }
  assert_eq(cur_count, 1)
  for e in laid.edges {
    assert_true(e.segments.length() >= 1)
    assert_true(
      e.arrow_tip_x == cur_node.x ||
      e.arrow_tip_x == cur_node.x + cur_node.width,
    )
    assert_true(
      e.arrow_tip_y > cur_node.y && e.arrow_tip_y < cur_node.y + cur_node.height,
    )
    for seg in e.segments {
      assert_ortho_segment(seg)
      assert_true(seg.x1 >= 0 && seg.x2 <= laid.width)
      assert_true(seg.y1 >= 0 && seg.y2 <= laid.height)
      for n in laid.nodes {
        assert_false(
          seg_intersects_box_interior(seg, n.x, n.y, n.width, n.height),
        )
      }
    }
  }
  // Strictly zero crossing or overlapping segments between distinct edges!
  for i = 0; i < laid.edges.length(); i = i + 1 {
    for j = i + 1; j < laid.edges.length(); j = j + 1 {
      for sa in laid.edges[i].segments {
        for sb in laid.edges[j].segments {
          assert_false(segments_touch_or_cross(sa, sb))
        }
      }
    }
  }
}

///|
test "is_compact_dep_graph and layout_dep_graph across 0, 1, 5, 12, 13, and 24 nodes" {
  assert_false(@layout.is_compact_dep_graph([]))
  assert_true(@layout.is_compact_dep_graph(make_dep_refs(1)))
  assert_true(@layout.is_compact_dep_graph(make_dep_refs(24)))
  assert_false(@layout.is_compact_dep_graph(make_dep_refs(25)))
  assert_true(@layout.is_compact_dep_graph(make_dep_refs(4), max_nodes=4))
  assert_false(@layout.is_compact_dep_graph(make_dep_refs(5), max_nodes=4))
  assert_false(@layout.is_compact_dep_graph(make_dep_refs(1), max_nodes=0))
  // Empty refs produces single current node with zero edges and no panic
  let g0 = @layout.layout_dep_graph([], "ADR-000009", "proposed")
  assert_dep_graph_invariants(g0, 0)
  // 1 node: single direct horizontal line
  let g1 = @layout.layout_dep_graph(make_dep_refs(1), "ADR-000009", "proposed")
  assert_dep_graph_invariants(g1, 1)
  assert_eq(g1.edges[0].segments.length(), 1)
  assert_eq(g1.nodes[0].label, "[[000001]]")
  // 5 nodes: single left column into right Current ADR
  let g5 = @layout.layout_dep_graph(
    make_dep_refs(5),
    "現在のADR (000009)",
    "accepted",
  )
  assert_dep_graph_invariants(g5, 5)
  let cur5 = g5.nodes[5]
  for i = 0; i < 5; i = i + 1 {
    assert_true(g5.nodes[i].x + g5.nodes[i].width < cur5.x)
  }
  // 12 nodes: single left column, zero crossings
  let g12 = @layout.layout_dep_graph(
    make_dep_refs(12),
    "ADR-000009",
    "proposed",
  )
  assert_dep_graph_invariants(g12, 12)
  let cur12 = g12.nodes[12]
  for i = 0; i < 12; i = i + 1 {
    assert_true(g12.nodes[i].x + g12.nodes[i].width < cur12.x)
  }
  // 13 nodes: balanced 7 left + 6 right into centered Current ADR, zero crossings
  let g13 = @layout.layout_dep_graph(
    make_dep_refs(13),
    "ADR-000009",
    "proposed",
  )
  assert_dep_graph_invariants(g13, 13)
  let cur13 = g13.nodes[13]
  for i = 0; i < 7; i = i + 1 {
    assert_true(g13.nodes[i].x + g13.nodes[i].width < cur13.x)
  }
  for i = 7; i < 13; i = i + 1 {
    assert_true(g13.nodes[i].x > cur13.x + cur13.width)
  }
  // 24 nodes: balanced 12 left + 12 right into centered Current ADR, zero crossings
  let g24 = @layout.layout_dep_graph(
    make_dep_refs(24),
    "ADR-000009",
    "proposed",
  )
  assert_dep_graph_invariants(g24, 24)
  let cur24 = g24.nodes[24]
  for i = 0; i < 12; i = i + 1 {
    assert_true(g24.nodes[i].x + g24.nodes[i].width < cur24.x)
  }
  for i = 12; i < 24; i = i + 1 {
    assert_true(g24.nodes[i].x > cur24.x + cur24.width)
  }
  assert_eq(
    g24,
    @layout.layout_dep_graph(make_dep_refs(24), "ADR-000009", "proposed"),
  )
}

///|
test "layout_compact_flow handles self-loop, nested bypass ordering, single-lane gate, and unknown lane" {
  let nested : @layout.FlowLayoutInput = {
    title: "Nested Bypasses",
    lanes: [{ id: "only", label: "Single Lane", }],
    steps: [
      make_step("s0", "Alpha", lane="only"),
      make_step("s1", "Beta", lane="ghost"),
      make_step("g", "Gate", note="Detailed gate note", kind="gate"),
      make_step("s3", "Delta", lane="only"),
      make_step("s4", "Omega", lane="only"),
    ],
    edges: [
      { from: "s0", to: "s4", label: Some("Outer"), },
      { from: "s1", to: "s3", label: Some("Inner"), },
      { from: "s0", to: "s0", label: Some("Retry"), },
      { from: "s4", to: "s0", label: Some("Full Back"), },
      { from: "s3", to: "s1", label: Some("Short Back"), },
    ],
  }
  let laid = @layout.layout_compact_flow(nested)
  assert_flow_invariants(laid, 5, 5)
  // Single-lane spanning gate with note is tall enough for note height (62px)
  assert_true(laid.boxes[2].height >= 62)
  // Unknown lane falls back safely into row 0
  assert_true(laid.boxes[1].y >= laid.lanes[0].y)
  assert_true(
    laid.boxes[1].y + laid.boxes[1].height <=
    laid.lanes[0].y + laid.lanes[0].height,
  )
  // Outer top bypass arches strictly above inner top bypass
  let outer_top_y = laid.edges[0].segments[1].y1
  let inner_top_y = laid.edges[1].segments[1].y1
  assert_true(outer_top_y < inner_top_y)
  // Outer bottom bypass runs strictly below inner bottom bypass
  let outer_bot_y = laid.edges[3].segments[1].y1
  let inner_bot_y = laid.edges[4].segments[1].y1
  assert_true(outer_bot_y > inner_bot_y)
  // Self-loop has distinct vertical stems pointing down into s0
  assert_eq(laid.edges[2].arrow_dir, "down")
  assert_eq(laid.edges[2].segments.length(), 3)
}

///|
test "metrics boundary cases: exact 2x threshold, interior threshold, Int64 near-max, and shifted sliver" {
  // Exact 2x threshold is unclamped; 2x + 1 is clamped
  let single_bar : Array[@layout.MetricBarInput] = [
    {
      label: "Latency",
      min_milli: 0L,
      max_milli: 500_000L,
      is_range: false,
      raw_display: "500",
      note: None,
      tone: "ok",
    },
  ]
  let at_2x = @layout.layout_metric_bars(single_bar, unit="ms", threshold={
    value_milli: 1_000_000L,
    raw_value: "1000",
    label: None,
  })
  assert_eq(at_2x.scale_max_milli, 1_000_000L)
  match at_2x.threshold {
    Some(g) => assert_false(g.clamped)
    None => fail("expected guide at exact 2x")
  }
  let over_2x = @layout.layout_metric_bars(single_bar, unit="ms", threshold={
    value_milli: 1_000_001L,
    raw_value: "1000.001",
    label: None,
  })
  assert_eq(over_2x.scale_max_milli, 500_000L)
  match over_2x.threshold {
    Some(g) => assert_true(g.clamped)
    None => fail("expected clamped guide above 2x")
  }
  // Threshold below max_bar sits strictly inside the plot
  let below = @layout.layout_metric_bars(single_bar, threshold={
    value_milli: 250_000L,
    raw_value: "250",
    label: Some("Target"),
  })
  assert_eq(below.scale_max_milli, 500_000L)
  match below.threshold {
    Some(g) => {
      assert_false(g.clamped)
      assert_eq(g.x, below.plot_x + below.plot_width / 2)
    }
    None => fail("expected interior guide")
  }
  // Int64 near-max threshold comparison never overflows max_bar * 2L
  let half_max = 4_611_686_018_427_387_903L
  let i64_max = 9_223_372_036_854_775_807L
  let huge_bar : Array[@layout.MetricBarInput] = [
    {
      label: "Huge",
      min_milli: 0L,
      max_milli: half_max,
      is_range: false,
      raw_display: "huge",
      note: None,
      tone: "accent",
    },
  ]
  let huge_clamped = @layout.layout_metric_bars(huge_bar, threshold={
    value_milli: i64_max,
    raw_value: "max",
    label: None,
  })
  match huge_clamped.threshold {
    Some(g) => assert_true(g.clamped)
    None => fail("expected clamped guide at INT64_MAX vs INT64_MAX/2")
  }
  // Breakdown with sum overflow still gives tiny positive sliver >= 2px and exact sum
  let shifted = @layout.layout_breakdown_bar([
    {
      label: "A",
      value_milli: 6_000_000_000_000_000_000L,
      raw_value: "6e15",
      tone: "ok",
    },
    {
      label: "B",
      value_milli: 6_000_000_000_000_000_000L,
      raw_value: "6e15",
      tone: "accent",
    },
    { label: "Sliver", value_milli: 1L, raw_value: "0.001", tone: "danger", },
  ])
  assert_true(shifted.segments[2].width >= 2)
  assert_eq(
    shifted.segments[0].width +
    shifted.segments[1].width +
    shifted.segments[2].width,
    shifted.bar_width,
  )
  // All-zero / negative breakdown returns empty segments safely
  let all_zero = @layout.layout_breakdown_bar([
    { label: "Z", value_milli: 0L, raw_value: "0", tone: "neutral", },
    { label: "N", value_milli: -10L, raw_value: "-0.01", tone: "neutral", },
  ])
  assert_eq(all_zero.total_milli, 0L)
  assert_eq(all_zero.segments.length(), 0)
}

///|
test "is_compact_flow enforces max_label_units on edge labels" {
  let two_steps = [make_step("s0", "Start"), make_step("s1", "End")]
  // Exact 40 display units (20 wide chars) accepted; 42 units (21 wide chars) rejected
  let jp40 = "あいうえおかきくけこさしすせそたちつてと"
  let jp42 = "あいうえおかきくけこさしすせそたちつてとな"
  assert_true(
    @layout.is_compact_flow({
      title: "Edge-none-empty",
      lanes: [],
      steps: two_steps,
      edges: [
        { from: "s0", to: "s1", label: None, },
        { from: "s1", to: "s0", label: Some(""), },
      ],
    }),
  )
  assert_true(
    @layout.is_compact_flow({
      title: "Edge-jp40",
      lanes: [],
      steps: two_steps,
      edges: [{ from: "s0", to: "s1", label: Some(jp40), }],
    }),
  )
  assert_false(
    @layout.is_compact_flow({
      title: "Edge-jp42",
      lanes: [],
      steps: two_steps,
      edges: [
        { from: "s0", to: "s1", label: Some("OK"), },
        { from: "s1", to: "s0", label: Some(jp42), },
      ],
    }),
  )
  // ASCII boundary: 40 accepted, 41 rejected
  let ascii40 = "1234567890123456789012345678901234567890"
  let ascii41 = "12345678901234567890123456789012345678901"
  assert_true(
    @layout.is_compact_flow({
      title: "Edge-ascii40",
      lanes: [],
      steps: two_steps,
      edges: [{ from: "s0", to: "s1", label: Some(ascii40), }],
    }),
  )
  assert_false(
    @layout.is_compact_flow({
      title: "Edge-ascii41",
      lanes: [],
      steps: two_steps,
      edges: [{ from: "s0", to: "s1", label: Some(ascii41), }],
    }),
  )
  // Custom limits also bound edge labels
  let strict : @layout.FlowCompactLimits = {
    max_steps: 2,
    max_lanes: 1,
    max_label_units: 6,
    max_note_units: 6,
  }
  assert_true(
    @layout.is_compact_flow(
      {
        title: "Edge-strict-ok",
        lanes: [],
        steps: two_steps,
        edges: [{ from: "s0", to: "s1", label: Some("SixLen"), }],
      },
      limits=strict,
    ),
  )
  assert_false(
    @layout.is_compact_flow(
      {
        title: "Edge-strict-over",
        lanes: [],
        steps: two_steps,
        edges: [{ from: "s0", to: "s1", label: Some("TooLong"), }],
      },
      limits=strict,
    ),
  )
}
