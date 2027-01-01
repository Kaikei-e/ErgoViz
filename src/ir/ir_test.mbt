///|
test "Plane::as_str returns canonical lowercase identifiers" {
  assert_eq(@ir.Plane::Plane1.as_str(), "plane1")
  assert_eq(@ir.Plane::Plane2.as_str(), "plane2")
}

///|
test "Diagnostic::new builds diagnostic with 1-based span" {
  let diag = @ir.Diagnostic::new(
    "E_COMPARE_COL_MISMATCH",
    @ir.Plane::Plane1,
    12,
    5,
    "Column count mismatch",
  )
  assert_eq(diag.code, "E_COMPARE_COL_MISMATCH")
  assert_eq(diag.plane, @ir.Plane::Plane1)
  assert_eq(diag.span, { line: 12, col: 5, })
  assert_eq(diag.message, "Column count mismatch")
}

///|
test "sort_diagnostics orders deterministically without mutating input" {
  let d1 = @ir.Diagnostic::new("E_B", @ir.Plane::Plane1, 10, 3, "second code")
  let d2 = @ir.Diagnostic::new("E_A", @ir.Plane::Plane1, 10, 3, "b message")
  let d3 = @ir.Diagnostic::new("E_A", @ir.Plane::Plane1, 10, 3, "a message")
  let d4 = @ir.Diagnostic::new("E_Z", @ir.Plane::Plane2, 2, 8, "earlier line")
  let d5 = @ir.Diagnostic::new("E_C", @ir.Plane::Plane1, 10, 1, "earlier col")
  let input = [d1, d2, d3, d4, d5]
  let original_snapshot = input.copy()

  let sorted = @ir.sort_diagnostics(input)

  assert_eq(sorted, [d4, d5, d3, d2, d1])
  assert_eq(input, original_snapshot)
  assert_eq(@ir.sort_diagnostics(sorted), sorted)
  assert_eq(@ir.sort_diagnostics([]), [])
}

///|
test "sort_diagnostics handles plane tie-break, duplicates, and lexicographical order" {
  let p2 = @ir.Diagnostic::new("E_10", @ir.Plane::Plane2, 1, 1, "a")
  let p1 = @ir.Diagnostic::new("E_10", @ir.Plane::Plane1, 1, 1, "a")
  let p1_dup = @ir.Diagnostic::new("E_10", @ir.Plane::Plane1, 1, 1, "a")
  let longer_msg = @ir.Diagnostic::new("E_10", @ir.Plane::Plane1, 1, 1, "aa")
  let later_code = @ir.Diagnostic::new("E_2", @ir.Plane::Plane1, 1, 1, "a")
  let bmp_high = @ir.Diagnostic::new("E_UNI", @ir.Plane::Plane1, 2, 1, "！")
  let supp_emoji = @ir.Diagnostic::new("E_UNI", @ir.Plane::Plane1, 2, 1, "🚀")

  let sorted = @ir.sort_diagnostics([
    supp_emoji, later_code, longer_msg, p2, p1, p1_dup, bmp_high,
  ])
  assert_eq(sorted, [
    p1, p1_dup, p2, longer_msg, later_code, bmp_high, supp_emoji,
  ])
}

///|
test "diagnostics_to_json serializes empty and sorted arrays with fixed key order" {
  assert_eq(@ir.diagnostics_to_json([]), "[]")

  let d_late = @ir.Diagnostic::new(
    "E_LATE",
    @ir.Plane::Plane2,
    12,
    5,
    "Second message",
  )
  let d_early = @ir.Diagnostic::new(
    "E_EARLY",
    @ir.Plane::Plane1,
    3,
    1,
    "First message",
  )
  let input = [d_late, d_early]
  let json = @ir.diagnostics_to_json(input)
  let expected = "[{\"code\":\"E_EARLY\",\"plane\":\"plane1\",\"line\":3,\"col\":1,\"message\":\"First message\"},{\"code\":\"E_LATE\",\"plane\":\"plane2\",\"line\":12,\"col\":5,\"message\":\"Second message\"}]"
  assert_eq(json, expected)
  inspect(
    json,
    content="[{\"code\":\"E_EARLY\",\"plane\":\"plane1\",\"line\":3,\"col\":1,\"message\":\"First message\"},{\"code\":\"E_LATE\",\"plane\":\"plane2\",\"line\":12,\"col\":5,\"message\":\"Second message\"}]",
  )
  // Original array order must remain untouched.
  assert_eq(input, [d_late, d_early])
}

///|
test "diagnostics_to_json escapes quotes, backslashes, all control chars, and preserves UTF-8" {
  let buf = StringBuilder()
  buf.write_string("quote:\" slash:\\ ")
  for code in 0..<0x20 {
    buf.write_char(code.unsafe_to_char())
  }
  buf.write_string(" sp:  jp:日本語 emoji:🚀")

  let diag = @ir.Diagnostic::new(
    "E_ESC\"\\",
    @ir.Plane::Plane1,
    1,
    1,
    buf.to_string(),
  )
  let json = @ir.diagnostics_to_json([diag])
  let expected = "[{\"code\":\"E_ESC\\\"\\\\\",\"plane\":\"plane1\",\"line\":1,\"col\":1,\"message\":\"quote:\\\" slash:\\\\ \\u0000\\u0001\\u0002\\u0003\\u0004\\u0005\\u0006\\u0007\\b\\t\\n\\u000b\\f\\r\\u000e\\u000f\\u0010\\u0011\\u0012\\u0013\\u0014\\u0015\\u0016\\u0017\\u0018\\u0019\\u001a\\u001b\\u001c\\u001d\\u001e\\u001f sp:  jp:日本語 emoji:🚀\"}]"
  assert_eq(json, expected)
}

///|
test "RenderOptions::default and from_flags handle bit 0 and reject reserved bits" {
  assert_eq(@ir.RenderOptions::default(), { expand_all: false, })
  assert_eq(@ir.RenderOptions::from_flags(0), Ok({ expand_all: false, }))
  assert_eq(@ir.RenderOptions::from_flags(1), Ok({ expand_all: true, }))

  let invalid_flags = [2, 3, 4, 0x00000100, 0x40000000, -1, -2147483648]
  for flags in invalid_flags {
    match @ir.RenderOptions::from_flags(flags) {
      Ok(_) => fail("expected Err for reserved flags: " + flags.to_string())
      Err(diag) => {
        assert_eq(diag.code, "E_WASM_UNKNOWN_FLAGS")
        assert_eq(diag.plane, @ir.Plane::Plane1)
        assert_eq(diag.span, { line: 1, col: 1, })
        assert_true(diag.message.length() > 0)
      }
    }
  }
}

///|
test "AdrStatus::as_str and parse enforce closed lowercase vocabulary" {
  let cases : Array[(@ir.AdrStatus, String)] = [
    (@ir.AdrStatus::Proposed, "proposed"),
    (@ir.AdrStatus::Accepted, "accepted"),
    (@ir.AdrStatus::Superseded, "superseded"),
    (@ir.AdrStatus::Withdrawn, "withdrawn"),
  ]
  for pair in cases {
    let (status, label) = pair
    assert_eq(status.as_str(), label)
    assert_eq(@ir.AdrStatus::parse(label), Some(status))
  }

  let invalid = [
    "", "Proposed", "ACCEPTED", " proposed", "proposed ", "draft", "deprecated",
  ]
  for raw in invalid {
    assert_eq(@ir.AdrStatus::parse(raw), None)
  }
}

///|
test "AdrStatus::Custom and parse_with_allowed handle standard and custom vocabularies" {
  let default_allowed = ["proposed", "accepted", "superseded", "withdrawn"]
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("proposed", default_allowed),
    Some(@ir.AdrStatus::Proposed),
  )
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("accepted", default_allowed),
    Some(@ir.AdrStatus::Accepted),
  )
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("superseded", default_allowed),
    Some(@ir.AdrStatus::Superseded),
  )
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("withdrawn", default_allowed),
    Some(@ir.AdrStatus::Withdrawn),
  )
  assert_eq(@ir.AdrStatus::parse_with_allowed("draft", default_allowed), None)

  let custom_allowed = ["draft", "accepted", "deprecated"]
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("accepted", custom_allowed),
    Some(@ir.AdrStatus::Accepted),
  )
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("draft", custom_allowed),
    Some(@ir.AdrStatus::Custom("draft")),
  )
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("deprecated", custom_allowed),
    Some(@ir.AdrStatus::Custom("deprecated")),
  )
  // Standard value excluded from custom allowed list must be rejected.
  assert_eq(@ir.AdrStatus::parse_with_allowed("proposed", custom_allowed), None)
  assert_eq(
    @ir.AdrStatus::parse_with_allowed("withdrawn", custom_allowed),
    None,
  )
  assert_eq(@ir.AdrStatus::parse_with_allowed("draft", []), None)

  assert_eq(@ir.AdrStatus::Custom("in-review").as_str(), "in-review")
  assert_eq(@ir.AdrStatus::parse("draft"), None)
}

///|
test "CorpusSchema::default_profile_a matches exact ErgoViz Profile A defaults" {
  let schema = @ir.CorpusSchema::default_profile_a()
  assert_eq(schema.id_width, 6)
  assert_eq(schema.status_values, [
    "proposed", "accepted", "superseded", "withdrawn",
  ])
  assert_eq(schema.field_specs, [
    { name: "title", required: true, is_list: false, min_items: 0, },
    { name: "date", required: true, is_list: false, min_items: 0, },
    {
      name: "affected_components",
      required: true,
      is_list: true,
      min_items: 1,
    },
    { name: "tags", required: false, is_list: true, min_items: 0, },
  ])
  assert_eq(schema.edge_keys, ["depends-on", "supersedes"])
  assert_eq(schema.section_level, 2)
  assert_eq(schema.sections_ordered, true)
  assert_eq(schema.required_sections, [
    ["Status"],
    ["Context"],
    ["Decision"],
    ["Consequences"],
  ])
  assert_eq(schema, @ir.CorpusSchema::default_profile_a())
}

///|
test "CompareRating::parse, rank, and raw_label preserve exact surface tokens" {
  assert_eq(
    @ir.CompareRating::parse("低"),
    Some(@ir.CompareRating::Low("低")),
  )
  assert_eq(
    @ir.CompareRating::parse("中"),
    Some(@ir.CompareRating::Mid("中")),
  )
  assert_eq(
    @ir.CompareRating::parse("高"),
    Some(@ir.CompareRating::High("高")),
  )
  assert_eq(
    @ir.CompareRating::parse("low"),
    Some(@ir.CompareRating::Low("low")),
  )
  assert_eq(
    @ir.CompareRating::parse("mid"),
    Some(@ir.CompareRating::Mid("mid")),
  )
  assert_eq(
    @ir.CompareRating::parse("high"),
    Some(@ir.CompareRating::High("high")),
  )
  assert_eq(@ir.CompareRating::parse("?"), Some(@ir.CompareRating::Unknown))

  assert_eq(@ir.CompareRating::Low("低").rank(), Some(1))
  assert_eq(@ir.CompareRating::Low("low").rank(), Some(1))
  assert_eq(@ir.CompareRating::Mid("中").rank(), Some(2))
  assert_eq(@ir.CompareRating::Mid("mid").rank(), Some(2))
  assert_eq(@ir.CompareRating::High("高").rank(), Some(3))
  assert_eq(@ir.CompareRating::High("high").rank(), Some(3))
  assert_eq(@ir.CompareRating::Unknown.rank(), None)

  assert_eq(@ir.CompareRating::Low("低").raw_label(), "低")
  assert_eq(@ir.CompareRating::Low("low").raw_label(), "low")
  assert_eq(@ir.CompareRating::Mid("中").raw_label(), "中")
  assert_eq(@ir.CompareRating::Mid("mid").raw_label(), "mid")
  assert_eq(@ir.CompareRating::High("高").raw_label(), "高")
  assert_eq(@ir.CompareRating::High("high").raw_label(), "high")
  assert_eq(@ir.CompareRating::Unknown.raw_label(), "?")

  // Exact surface token preservation distinguishes Japanese and English tokens.
  assert_not_eq(
    @ir.CompareRating::parse("低"),
    @ir.CompareRating::parse("low"),
  )

  let invalid = [
    "", "LOW", "Mid", "HIGH", "medium", "med", " 低", "低 ", " ?", "? ", "??",
    "優", "1",
  ]
  for raw in invalid {
    assert_eq(@ir.CompareRating::parse(raw), None)
  }
}

///|
test "TreeBlock::is_flat_list distinguishes depth-1 flat lists from nested trees" {
  let flat_tree : @ir.TreeBlock = {
    title: "Flat list",
    children: [
      { label: "Item A", note: None, children: [], },
      { label: "Item B", note: Some("detail"), children: [], },
    ],
    span: { line: 20, col: 1, },
  }
  assert_true(flat_tree.is_flat_list())

  let single_leaf : @ir.TreeBlock = {
    title: "Single leaf",
    children: [{ label: "Only", note: None, children: [], }],
    span: { line: 22, col: 1, },
  }
  assert_true(single_leaf.is_flat_list())

  let empty_tree : @ir.TreeBlock = {
    title: "Empty",
    children: [],
    span: { line: 25, col: 1, },
  }
  assert_true(empty_tree.is_flat_list())

  let nested_last : @ir.TreeBlock = {
    title: "Nested last",
    children: [
      { label: "Leaf", note: None, children: [], },
      {
        label: "Branch",
        note: Some("has child"),
        children: [{ label: "Grandchild", note: None, children: [], }],
      },
    ],
    span: { line: 30, col: 1, },
  }
  assert_false(nested_last.is_flat_list())

  let nested_first : @ir.TreeBlock = {
    title: "Nested first",
    children: [
      {
        label: "Branch",
        note: None,
        children: [
          {
            label: "Level 2",
            note: None,
            children: [{ label: "Level 3", note: None, children: [], }],
          },
        ],
      },
      { label: "Leaf", note: None, children: [], },
    ],
    span: { line: 40, col: 1, },
  }
  assert_false(nested_first.is_flat_list())
}

///|
test "canonical IR types construct and support Eq and Debug cleanly" {
  let fm : @ir.Frontmatter = {
    title: "Adopt Pure IR",
    date: "2026-12-05",
    status: @ir.AdrStatus::Proposed,
    affected_components: ["compiler"],
    tags: ["ir", "wasm"],
    depends_on: ["000001"],
    supersedes: [],
    extra_fields: [],
  }
  let cmp : @ir.CompareBlock = {
    options: [
      { key: "a", label: "Option A", },
      { key: "b", label: "Option B", },
    ],
    criteria: [
      {
        name: "Safety",
        ratings: [@ir.CompareRating::High("高"), @ir.CompareRating::Unknown],
      },
    ],
    verdict: "a",
    verdict_index: 0,
    span: { line: 15, col: 1, },
  }
  let tree : @ir.TreeBlock = {
    title: "Pipeline",
    children: [{ label: "Parse", note: Some("Layer 1"), children: [], }],
    span: { line: 25, col: 1, },
  }
  let inline_nodes : Array[@ir.Inline] = [
    @ir.Inline::Text("See "),
    @ir.Inline::Code("compile"),
    @ir.Inline::Strong([@ir.Inline::Text("strict")]),
    @ir.Inline::Emphasis([@ir.Inline::Text("pure")]),
    @ir.Inline::Link(text=[@ir.Inline::Text("spec")], url="https://example.com"),
    @ir.Inline::AdrRef("000001"),
  ]
  let flow : @ir.FlowBlock = {
    title: "Rollout",
    lanes: [{ id: "app", label: "App", }],
    steps: [
      {
        id: "start",
        label: "Start",
        lane: Some("app"),
        note: None,
        kind: @ir.FlowStepKind::Start,
        zone: @ir.FlowZone::Reversible,
      },
      {
        id: "gate",
        label: "Verify",
        lane: Some("app"),
        note: Some("Check p95"),
        kind: @ir.FlowStepKind::Gate,
        zone: @ir.FlowZone::Gate,
      },
    ],
    edges: [{ from: "start", to: "gate", label: Some("next"), }],
    span: { line: 35, col: 1, },
  }
  let metrics : @ir.MetricsBlock = {
    title: "Latency",
    unit: Some("ms"),
    breakdown: [
      {
        label: "Parse",
        value_milli: 12500L,
        raw_value: "12.5",
        tone: @ir.MetricTone::Accent,
      },
    ],
    bars: [
      {
        label: "p50",
        value: @ir.MetricBarValue::Single(value_milli=10000L, raw="10"),
        note: None,
        tone: @ir.MetricTone::Ok,
      },
      {
        label: "p95-p99",
        value: @ir.MetricBarValue::Range(
          min_milli=20250L,
          max_milli=45000L,
          raw_min="20.25",
          raw_max="45",
        ),
        note: Some("cold cache"),
        tone: @ir.MetricTone::Warn,
      },
    ],
    threshold: Some({
      value_milli: 100000L,
      raw_value: "100",
      label: Some("SLO"),
    }),
    span: { line: 50, col: 1, },
  }
  let blocks : Array[@ir.Block] = [
    @ir.Block::Heading(level=3, text=inline_nodes, raw_text="Details"),
    @ir.Block::Paragraph(inline_nodes),
    @ir.Block::BulletList([@ir.ListItem::simple([@ir.Inline::Text("bullet")])]),
    @ir.Block::OrderedList([
      {
        inlines: [@ir.Inline::Text("ordered")],
        children: [
          @ir.Block::BulletList([
            @ir.ListItem::simple([@ir.Inline::Text("nested")]),
          ]),
        ],
      },
    ]),
    @ir.Block::CodeBlock(lang="moonbit", code="let x = 1"),
    @ir.Block::Table(headers=[[@ir.Inline::Text("Col")]], rows=[
      [[@ir.Inline::Text("Val")]],
    ]),
    @ir.Block::Compare(cmp),
    @ir.Block::Tree(tree),
    @ir.Block::Flow(flow),
    @ir.Block::Metrics(metrics),
  ]
  let sections : Array[@ir.Section] = [
    { kind: @ir.SectionKind::Status, heading: "Status", blocks: [], },
    { kind: @ir.SectionKind::Context, heading: "Context", blocks: [], },
    { kind: @ir.SectionKind::Decision, heading: "Decision", blocks, },
    {
      kind: @ir.SectionKind::Consequences,
      heading: "Consequences",
      blocks: [],
    },
    { kind: @ir.SectionKind::Evidence, heading: "Evidence", blocks: [], },
    {
      kind: @ir.SectionKind::Alternatives,
      heading: "Alternatives",
      blocks: [],
    },
    { kind: @ir.SectionKind::Related, heading: "Related ADRs", blocks: [], },
    { kind: @ir.SectionKind::Other("Notes"), heading: "Notes", blocks: [], },
  ]
  let audit : @ir.AuditSummary = {
    weak_cells: [
      {
        compare_index: 0,
        criterion_index: 0,
        criterion_name: "Cost",
        verdict_rating: @ir.CompareRating::Low("低"),
        reason: "verdict is low",
      },
    ],
    uncritical_verdicts: [
      { compare_index: 0, verdict_key: "a", verdict_label: "Option A", },
    ],
    unknown_cell_count: 1,
    has_cons_tradeoffs: false,
  }
  let doc : @ir.DocumentIR = {
    frontmatter: fm,
    doc_title_h1: Some("Adopt Pure IR"),
    sections,
    compares: [cmp],
    trees: [tree],
    flows: [flow],
    metrics: [metrics],
    unknowns: [@ir.Block::Paragraph([@ir.Inline::Text("Pending benchmark")])],
    unknown_items: ["Pending benchmark"],
    revisit_thresholds: [],
    pros: [@ir.Block::Paragraph([@ir.Inline::Text("Deterministic output")])],
    cons_tradeoffs: [],
    risks: [@ir.Block::Paragraph([@ir.Inline::Text("Migration effort")])],
    adr_refs: ["000001"],
    literal_refs: [],
    audit,
  }
  assert_eq(doc, doc)
  debug_inspect(doc.frontmatter.status, content="Proposed")
  debug_inspect(doc.audit.unknown_cell_count, content="1")
}

///|
test "FlowStepKind::as_str and parse enforce strict lowercase vocabulary" {
  let cases : Array[(@ir.FlowStepKind, String)] = [
    (@ir.FlowStepKind::Step, "step"),
    (@ir.FlowStepKind::Gate, "gate"),
    (@ir.FlowStepKind::Start, "start"),
    (@ir.FlowStepKind::End, "end"),
  ]
  for pair in cases {
    let (kind, label) = pair
    assert_eq(kind.as_str(), label)
    assert_eq(@ir.FlowStepKind::parse(label), Some(kind))
  }
  let invalid = ["", "Step", "GATE", " step", "end ", "branch", "decision"]
  for raw in invalid {
    assert_eq(@ir.FlowStepKind::parse(raw), None)
  }
}

///|
test "FlowZone::as_str and parse enforce strict lowercase vocabulary" {
  let cases : Array[(@ir.FlowZone, String)] = [
    (@ir.FlowZone::Reversible, "reversible"),
    (@ir.FlowZone::Gate, "gate"),
    (@ir.FlowZone::Irreversible, "irreversible"),
    (@ir.FlowZone::Neutral, "neutral"),
  ]
  for pair in cases {
    let (zone, label) = pair
    assert_eq(zone.as_str(), label)
    assert_eq(@ir.FlowZone::parse(label), Some(zone))
  }
  let invalid = [
    "", "Reversible", "GATE", "IRREVERSIBLE", " neutral", "neutral ", "safe",
  ]
  for raw in invalid {
    assert_eq(@ir.FlowZone::parse(raw), None)
  }
}

///|
test "MetricTone::as_str and parse enforce strict lowercase vocabulary" {
  let cases : Array[(@ir.MetricTone, String)] = [
    (@ir.MetricTone::Ok, "ok"),
    (@ir.MetricTone::Warn, "warn"),
    (@ir.MetricTone::Danger, "danger"),
    (@ir.MetricTone::Accent, "accent"),
    (@ir.MetricTone::Neutral, "neutral"),
  ]
  for pair in cases {
    let (tone, label) = pair
    assert_eq(tone.as_str(), label)
    assert_eq(@ir.MetricTone::parse(label), Some(tone))
  }
  let invalid = [
    "", "Ok", "OK", "Warn", "DANGER", " ok", "ok ", "error", "info", "success",
  ]
  for raw in invalid {
    assert_eq(@ir.MetricTone::parse(raw), None)
  }
}

///|
test "FlowBlock and MetricsBlock structs and MetricBarValue support Eq and Debug" {
  let lane : @ir.FlowLane = { id: "db", label: "Database", }
  let step : @ir.FlowStep = {
    id: "cutover",
    label: "Cut over writes",
    lane: Some("db"),
    note: Some("Requires freeze"),
    kind: @ir.FlowStepKind::End,
    zone: @ir.FlowZone::Irreversible,
  }
  let edge : @ir.FlowEdge = { from: "prep", to: "cutover", label: None, }
  let flow : @ir.FlowBlock = {
    title: "Cutover",
    lanes: [lane],
    steps: [step],
    edges: [edge],
    span: { line: 4, col: 1, },
  }
  assert_eq(flow.lanes[0], lane)
  assert_eq(flow.steps[0].kind, @ir.FlowStepKind::End)
  assert_eq(flow.steps[0].zone, @ir.FlowZone::Irreversible)
  assert_eq(flow.edges[0].label, None)
  debug_inspect(flow.steps[0].kind, content="End")
  debug_inspect(flow.steps[0].zone, content="Irreversible")

  let item : @ir.BreakdownItem = {
    label: "Disk",
    value_milli: 1_000_000_000_000L,
    raw_value: "1000000000",
    tone: @ir.MetricTone::Danger,
  }
  let single = @ir.MetricBarValue::Single(value_milli=0L, raw="0")
  let range = @ir.MetricBarValue::Range(
    min_milli=100L,
    max_milli=250L,
    raw_min="0.1",
    raw_max="0.25",
  )
  assert_not_eq(single, range)
  let bar_item : @ir.MetricBarItem = {
    label: "Latency",
    value: range,
    note: None,
    tone: @ir.MetricTone::Neutral,
  }
  let threshold : @ir.MetricThreshold = {
    value_milli: 10_000_000L,
    raw_value: "10000",
    label: None,
  }
  let metrics : @ir.MetricsBlock = {
    title: "Budget",
    unit: None,
    breakdown: [item],
    bars: [bar_item],
    threshold: Some(threshold),
    span: { line: 8, col: 3, },
  }
  assert_eq(metrics.breakdown[0].value_milli, 1_000_000_000_000L)
  assert_eq(metrics.threshold, Some(threshold))
  debug_inspect(item.tone, content="Danger")
  assert_not_eq(@ir.SectionKind::Evidence, @ir.SectionKind::Alternatives)
  assert_not_eq(@ir.SectionKind::Alternatives, @ir.SectionKind::Related)
}
