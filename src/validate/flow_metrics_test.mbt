///|
fn adr_with_decision_body(title : String, decision_body : String) -> String {
  "---\n" +
  "title: " +
  title +
  "\n" +
  "date: 2026-06-20\n" +
  "status: proposed\n" +
  "affected_components: [compiler]\n" +
  "---\n" +
  "## Status\n" +
  "Proposed\n" +
  "## Context\n" +
  "Context body.\n" +
  "## Decision\n" +
  decision_body +
  "\n" +
  "## Consequences\n" +
  "### Cons / Tradeoffs\n" +
  "- Accepted tradeoff\n"
}

///|
test "parse_and_validate accepts valid ev-flow with lanes, zones, spanning gate, and explicit edges" {
  let decision =
    #|```ev-flow
    #|title: Staged rollout pipeline
    #|lanes:
    #|  - id: cp
    #|    label: Control Plane
    #|  - id: dp
    #|    label: Data Plane
    #|steps:
    #|  - id: s1
    #|    label: Prepare schema
    #|    lane: cp
    #|    kind: start
    #|    zone: reversible
    #|    note: Dual-write disabled
    #|  - id: g1
    #|    label: Canary approval
    #|    kind: gate
    #|    zone: gate
    #|    note: "   "
    #|  - id: s2
    #|    label: Drop legacy table
    #|    lane: dp
    #|    kind: end
    #|    zone: irreversible
    #|edges:
    #|  - from: s1
    #|    to: g1
    #|    label: metrics ok
    #|  - from: g1
    #|    to: s2
    #|    label: "  "
    #|```
  let doc_str = adr_with_decision_body("Valid ev-flow", decision)
  match @validate.parse_and_validate(doc_str) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.flows.length(), 1)
      let fb = doc.flows[0]
      assert_eq(fb.title, "Staged rollout pipeline")
      assert_eq(fb.lanes, [
        { id: "cp", label: "Control Plane", },
        { id: "dp", label: "Data Plane", },
      ])
      assert_eq(fb.steps, [
        {
          id: "s1",
          label: "Prepare schema",
          lane: Some("cp"),
          note: Some("Dual-write disabled"),
          kind: @ir.FlowStepKind::Start,
          zone: @ir.FlowZone::Reversible,
        },
        {
          id: "g1",
          label: "Canary approval",
          lane: None,
          note: None,
          kind: @ir.FlowStepKind::Gate,
          zone: @ir.FlowZone::Gate,
        },
        {
          id: "s2",
          label: "Drop legacy table",
          lane: Some("dp"),
          note: None,
          kind: @ir.FlowStepKind::End,
          zone: @ir.FlowZone::Irreversible,
        },
      ])
      assert_eq(fb.edges, [
        { from: "s1", to: "g1", label: Some("metrics ok"), },
        { from: "g1", to: "s2", label: None, },
      ])
      assert_eq(fb.span, { line: 12, col: 1, })
      assert_eq(doc.sections[2].blocks[0], @ir.Block::Flow(fb))
    }
  }
}

///|
test "parse_and_validate handles ev-flow implicit sequential edges, explicit empty edges, single step, and defaults" {
  // Omitted edges -> sequential chain with default kind=Step and zone=Neutral
  let implicit_edges =
    #|```ev-flow
    #|title: Sequential flow
    #|steps:
    #|  - id: a
    #|    label: First
    #|  - id: b
    #|    label: Second
    #|  - id: c
    #|    label: Third
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Implicit edges", implicit_edges),
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.flows.length(), 1)
      let fb = doc.flows[0]
      assert_eq(fb.lanes, [])
      assert_eq(fb.steps[0].kind, @ir.FlowStepKind::Step)
      assert_eq(fb.steps[0].zone, @ir.FlowZone::Neutral)
      assert_eq(fb.edges, [
        { from: "a", to: "b", label: None, },
        { from: "b", to: "c", label: None, },
      ])
    }
  }

  // Explicit edges: [] must stay empty
  let explicit_empty =
    #|```ev-flow
    #|title: Disconnected stages
    #|lanes: []
    #|steps:
    #|  - id: a
    #|    label: First
    #|  - id: b
    #|    label: Second
    #|edges: []
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Explicit empty edges", explicit_empty),
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => assert_eq(doc.flows[0].edges, [])
  }

  // Single step with omitted edges -> edges = []
  let single_step =
    #|```ev-flow
    #|title: Single stage
    #|steps:
    #|  - id: only
    #|    label: Only step
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Single step", single_step),
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => assert_eq(doc.flows[0].edges, [])
  }
}

///|
test "parse_and_validate validates ev-flow inside indented list items with exact line and column" {
  let valid_nested =
    #|1. Rollout steps:
    #|
    #|    ```ev-flow
    #|    title: Nested flow
    #|    steps:
    #|      - id: s1
    #|        label: Step one
    #|      - id: s2
    #|        label: Step two
    #|    ```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Nested valid flow", valid_nested),
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.flows.length(), 1)
      assert_eq(doc.flows[0].edges, [{ from: "s1", to: "s2", label: None, }])
    }
  }

  let bad_nested =
    #|1. Rollout steps:
    #|
    #|    ```ev-flow
    #|    title: Nested bad flow
    #|    steps:
    #|      - id: s1
    #|        label: Step one
    #|        kind: bogus
    #|    ```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Nested bad flow", bad_nested),
    ) {
    Ok(_) => fail("Expected E_FLOW_INVALID_KIND")
    Err(diags) =>
      match find_diag(diags, "E_FLOW_INVALID_KIND") {
        Some(d) => assert_eq(d.span, { line: 19, col: 15, })
        None =>
          fail(
            "Expected E_FLOW_INVALID_KIND, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }
}

///|
test "parse_and_validate rejects ev-flow Plane 1 schema violations and size limits" {
  // Non-mapping body
  let non_map =
    #|```ev-flow
    #|- a
    #|- b
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Non-map flow", non_map),
    ) {
    Ok(_) => fail("Expected E_FLOW_NOT_MAPPING")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_FLOW_NOT_MAPPING")
      assert_eq(diags[0].span, { line: 13, col: 1, })
    }
  }

  // Empty block -> missing title and steps
  let empty_flow =
    #|```ev-flow
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Empty flow", empty_flow),
    ) {
    Ok(_) => fail("Expected missing title and steps")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_FLOW_MISSING_TITLE"))
      assert_true(has_diag_code(diags, "E_FLOW_MISSING_STEPS"))
    }
  }

  // Comprehensive field-level errors
  let bad_fields =
    #|```ev-flow
    #|title: "   "
    #|extra_top: 1
    #|lanes:
    #|  - id: l1
    #|    label: Lane 1
    #|    extra_lane: x
    #|  - id: l1
    #|    label: ""
    #|steps:
    #|  - id: s1
    #|    label: Step 1
    #|    lane: missing_lane
    #|    kind: bad_kind
    #|    zone: bad_zone
    #|    extra_step: y
    #|  - id: s1
    #|    label: Step 1 dup
    #|    note: [not, scalar]
    #|edges:
    #|  - from: ghost_from
    #|    to: ghost_to
    #|    extra_edge: z
    #|  - from: s1
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Bad flow fields", bad_fields),
    ) {
    Ok(_) => fail("Expected ev-flow validation errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_FLOW_INVALID_TITLE"))
      assert_true(has_diag_code(diags, "E_FLOW_UNKNOWN_KEY"))
      assert_true(has_diag_code(diags, "E_FLOW_DUPLICATE_LANE"))
      assert_true(has_diag_code(diags, "E_FLOW_INVALID_LANES"))
      assert_true(has_diag_code(diags, "E_FLOW_UNKNOWN_LANE"))
      assert_true(has_diag_code(diags, "E_FLOW_INVALID_KIND"))
      assert_true(has_diag_code(diags, "E_FLOW_INVALID_ZONE"))
      assert_true(has_diag_code(diags, "E_FLOW_DUPLICATE_STEP"))
      assert_true(has_diag_code(diags, "E_FLOW_INVALID_STEPS"))
      assert_true(has_diag_code(diags, "E_FLOW_UNKNOWN_STEP"))
      assert_true(has_diag_code(diags, "E_FLOW_INVALID_EDGES"))
    }
  }

  // Empty steps sequence
  let empty_steps =
    #|```ev-flow
    #|title: No steps
    #|steps: []
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Empty steps", empty_steps),
    ) {
    Ok(_) => fail("Expected E_FLOW_INVALID_STEPS")
    Err(diags) => assert_true(has_diag_code(diags, "E_FLOW_INVALID_STEPS"))
  }

  // Too many lanes (> 8), steps (> 32), edges (> 64)
  let big_buf = StringBuilder()
  big_buf.write_string("```ev-flow\ntitle: Oversized\nlanes:\n")
  for i = 0; i < 9; i = i + 1 {
    big_buf.write_string("  - id: l\{i}\n    label: Lane \{i}\n")
  }
  big_buf.write_string("steps:\n")
  for i = 0; i < 33; i = i + 1 {
    big_buf.write_string("  - id: s\{i}\n    label: Step \{i}\n")
  }
  big_buf.write_string("edges:\n")
  for i = 0; i < 65; i = i + 1 {
    let from_i = i % 33
    let to_i = (i + 1) % 33
    big_buf.write_string("  - from: s\{from_i}\n    to: s\{to_i}\n")
  }
  big_buf.write_string("```")
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Oversized flow", big_buf.to_string()),
    ) {
    Ok(_) => fail("Expected E_FLOW_TOO_LARGE")
    Err(diags) => {
      let mut too_large = 0
      for d in diags {
        if d.code == "E_FLOW_TOO_LARGE" {
          too_large += 1
        }
      }
      assert_eq(too_large, 3)
      // Valid step and lane references must not trigger spurious unknown errors
      assert_true(!has_diag_code(diags, "E_FLOW_UNKNOWN_LANE"))
      assert_true(!has_diag_code(diags, "E_FLOW_UNKNOWN_STEP"))
    }
  }

  // Unclosed ev-flow fence emits E_MD_UNCLOSED_FENCE without cascading flow errors
  let unclosed =
    #|---
    #|title: Unclosed flow
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-flow
    #|title: Incomplete
    #|## Consequences
  match @validate.parse_and_validate(unclosed) {
    Ok(_) => fail("Expected E_MD_UNCLOSED_FENCE")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_MD_UNCLOSED_FENCE"))
      assert_true(!has_diag_code(diags, "E_FLOW_MISSING_STEPS"))
    }
  }
}

///|
test "parse_and_validate accepts valid ev-metrics with exact Int64 milli-unit scaling" {
  let decision =
    #|```ev-metrics
    #|title: Compile latency benchmark
    #|unit: ms
    #|breakdown:
    #|  - label: Parse
    #|    value: 0.3
    #|    tone: ok
    #|  - label: Validate
    #|    value: 0.32
    #|  - label: Layout
    #|    value: 0.325
    #|    tone: warn
    #|  - label: Zero part
    #|    value: 0
    #|    tone: neutral
    #|bars:
    #|  - label: Typical ADR
    #|    value: 456
    #|    note: cold run
    #|  - label: Zero baseline
    #|    value: 0
    #|    tone: ok
    #|  - label: P50-P99 range
    #|    min: 12.5
    #|    max: 48.75
    #|    tone: danger
    #|  - label: Max ceiling
    #|    value: 1000000000
    #|    note: "  "
    #|threshold:
    #|  value: 10000
    #|  label: SLA budget
    #|```
  let doc_str = adr_with_decision_body("Valid ev-metrics", decision)
  match @validate.parse_and_validate(doc_str) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.metrics.length(), 1)
      let mb = doc.metrics[0]
      assert_eq(mb.title, "Compile latency benchmark")
      assert_eq(mb.unit, Some("ms"))
      assert_eq(mb.breakdown, [
        {
          label: "Parse",
          value_milli: 300L,
          raw_value: "0.3",
          tone: @ir.MetricTone::Ok,
        },
        {
          label: "Validate",
          value_milli: 320L,
          raw_value: "0.32",
          tone: @ir.MetricTone::Neutral,
        },
        {
          label: "Layout",
          value_milli: 325L,
          raw_value: "0.325",
          tone: @ir.MetricTone::Warn,
        },
        {
          label: "Zero part",
          value_milli: 0L,
          raw_value: "0",
          tone: @ir.MetricTone::Neutral,
        },
      ])
      assert_eq(mb.bars, [
        {
          label: "Typical ADR",
          value: @ir.MetricBarValue::Single(value_milli=456_000L, raw="456"),
          note: Some("cold run"),
          tone: @ir.MetricTone::Accent,
        },
        {
          label: "Zero baseline",
          value: @ir.MetricBarValue::Single(value_milli=0L, raw="0"),
          note: None,
          tone: @ir.MetricTone::Ok,
        },
        {
          label: "P50-P99 range",
          value: @ir.MetricBarValue::Range(
            min_milli=12_500L,
            max_milli=48_750L,
            raw_min="12.5",
            raw_max="48.75",
          ),
          note: None,
          tone: @ir.MetricTone::Danger,
        },
        {
          label: "Max ceiling",
          value: @ir.MetricBarValue::Single(
            value_milli=1_000_000_000_000L,
            raw="1000000000",
          ),
          note: None,
          tone: @ir.MetricTone::Accent,
        },
      ])
      assert_eq(
        mb.threshold,
        Some({
          value_milli: 10_000_000L,
          raw_value: "10000",
          label: Some("SLA budget"),
        }),
      )
      assert_eq(mb.span, { line: 12, col: 1, })
      assert_eq(doc.sections[2].blocks[0], @ir.Block::Metrics(mb))
    }
  }
}

///|
test "parse_and_validate rejects invalid ev-metrics decimal tokens, ranges, tones, thresholds, and limits" {
  // Invalid decimal numbers
  let bad_numbers = [
    "-1", "+1", "1.2345", "1e3", "NaN", "inf", ".5", "5.", "1_000", "1,000", "1000000001",
    "1000000000.001", "1.2.3", "",
  ]
  for bad in bad_numbers {
    let block = "```ev-metrics\ntitle: Bad num\nbars:\n  - label: Sample\n    value: \"" +
      bad +
      "\"\n```"
    match
      @validate.parse_and_validate(adr_with_decision_body("Bad decimal", block)) {
      Ok(_) => fail("Expected E_METRICS_INVALID_NUMBER for '\{bad}'")
      Err(diags) =>
        assert_true(has_diag_code(diags, "E_METRICS_INVALID_NUMBER"))
    }
  }

  // Non-mapping body
  let non_map =
    #|```ev-metrics
    #|- 1
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Non-map metrics", non_map),
    ) {
    Ok(_) => fail("Expected E_METRICS_NOT_MAPPING")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_METRICS_NOT_MAPPING")
    }
  }

  // Missing both breakdown and bars -> E_METRICS_EMPTY_DATA
  let empty_data =
    #|```ev-metrics
    #|title: No series
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Empty metrics data", empty_data),
    ) {
    Ok(_) => fail("Expected E_METRICS_EMPTY_DATA")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_METRICS_EMPTY_DATA")
    }
  }

  // Breakdown sum == 0 + threshold without bars
  let zero_sum_and_orphan_threshold =
    #|```ev-metrics
    #|title: Zero sum
    #|unit: ""
    #|breakdown:
    #|  - label: A
    #|    value: 0
    #|  - label: B
    #|    value: 0.000
    #|threshold:
    #|  value: 10
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Zero sum", zero_sum_and_orphan_threshold),
    ) {
    Ok(_) => fail("Expected breakdown sum and threshold errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_METRICS_INVALID_UNIT"))
      assert_true(has_diag_code(diags, "E_METRICS_INVALID_BREAKDOWN"))
      assert_true(has_diag_code(diags, "E_METRICS_INVALID_THRESHOLD"))
    }
  }

  // Range errors (min > max, mixed value + min, only min), invalid tone, zero threshold, unknown keys
  let bad_bars =
    #|```ev-metrics
    #|title: ""
    #|extra_top: x
    #|breakdown:
    #|  - label: OK
    #|    value: 1
    #|    tone: purple
    #|    extra_bd: y
    #|bars:
    #|  - label: Inverted range
    #|    min: 20
    #|    max: 10
    #|  - label: Mixed value and min
    #|    value: 10
    #|    min: 5
    #|  - label: Half range
    #|    min: 5
    #|    tone: magenta
    #|    extra_bar: z
    #|threshold:
    #|  value: 0
    #|  extra_thr: w
    #|```
  match
    @validate.parse_and_validate(adr_with_decision_body("Bad bars", bad_bars)) {
    Ok(_) => fail("Expected ev-metrics range and tone errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_METRICS_INVALID_TITLE"))
      assert_true(has_diag_code(diags, "E_METRICS_UNKNOWN_KEY"))
      assert_true(has_diag_code(diags, "E_METRICS_INVALID_TONE"))
      assert_true(has_diag_code(diags, "E_METRICS_INVALID_THRESHOLD"))
      let mut range_errs = 0
      for d in diags {
        if d.code == "E_METRICS_INVALID_RANGE" {
          range_errs += 1
        }
      }
      assert_eq(range_errs, 3)
    }
  }

  // Size limits: breakdown > 16 and bars > 32
  let big_buf = StringBuilder()
  big_buf.write_string("```ev-metrics\ntitle: Oversized\nbreakdown:\n")
  for i = 0; i < 17; i = i + 1 {
    big_buf.write_string("  - label: Seg \{i}\n    value: 1\n")
  }
  big_buf.write_string("bars:\n")
  for i = 0; i < 33; i = i + 1 {
    big_buf.write_string("  - label: Bar \{i}\n    value: 1\n")
  }
  big_buf.write_string("```")
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Oversized metrics", big_buf.to_string()),
    ) {
    Ok(_) => fail("Expected E_METRICS_TOO_LARGE")
    Err(diags) => {
      let mut too_large = 0
      for d in diags {
        if d.code == "E_METRICS_TOO_LARGE" {
          too_large += 1
        }
      }
      assert_eq(too_large, 2)
    }
  }
}

///|
test "parse_and_validate rejects indented ev-metrics error with exact column and forbidden YAML features" {
  let indented_bad =
    #|1. Measurements:
    #|
    #|    ```ev-metrics
    #|    title: Indented metrics
    #|    bars:
    #|      - label: Sample
    #|        value: -5
    #|    ```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Indented metrics", indented_bad),
    ) {
    Ok(_) => fail("Expected E_METRICS_INVALID_NUMBER")
    Err(diags) =>
      match find_diag(diags, "E_METRICS_INVALID_NUMBER") {
        Some(d) => assert_eq(d.span, { line: 18, col: 16, })
        None =>
          fail(
            "Expected E_METRICS_INVALID_NUMBER, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  let anchor_flow =
    #|```ev-flow
    #|title: &a Anchored
    #|steps:
    #|  - id: s1
    #|    label: Step 1
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Anchor in flow", anchor_flow),
    ) {
    Ok(_) => fail("Expected E_YAML_FORBIDDEN_FEATURE")
    Err(diags) => assert_true(has_diag_code(diags, "E_YAML_FORBIDDEN_FEATURE"))
  }
}

///|
test "parse_and_validate classifies extended SectionKind headings for English and Japanese corpora" {
  let cfg =
    #|preset: adr
    #|id_width: 4
  let schema = match @validate.parse_docdag_schema(cfg) {
    Ok(s) => s
    Err(diags) =>
      fail("Unexpected schema err: \{@ir.diagnostics_to_json(diags)}")
  }
  let doc_str =
    #|---
    #|title: Extended section classification
    #|date: 2026-06-20
    #|status: accepted
    #|---
    #|## Evidence
    #|## Benchmarks
    #|## 根拠
    #|## 根拠（調査結果・出典）
    #|## Alternatives
    #|## Considered Alternatives
    #|## Alternatives Considered
    #|## Options Considered
    #|## 検討した代替案
    #|## 代替案と棄却理由
    #|## Related ADRs
    #|## Related Decisions
    #|## 関連ADR
    #|## 関連 ADR
    #|## Custom Appendix
  match @validate.parse_and_validate_with_schema(doc_str, schema) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      let kinds : Array[@ir.SectionKind] = []
      for sec in doc.sections {
        kinds.push(sec.kind)
      }
      assert_eq(kinds, [
        @ir.SectionKind::Evidence,
        @ir.SectionKind::Evidence,
        @ir.SectionKind::Evidence,
        @ir.SectionKind::Evidence,
        @ir.SectionKind::Alternatives,
        @ir.SectionKind::Alternatives,
        @ir.SectionKind::Alternatives,
        @ir.SectionKind::Alternatives,
        @ir.SectionKind::Alternatives,
        @ir.SectionKind::Alternatives,
        @ir.SectionKind::Related,
        @ir.SectionKind::Related,
        @ir.SectionKind::Related,
        @ir.SectionKind::Related,
        @ir.SectionKind::Other("Custom Appendix"),
      ])
    }
  }
}

///|
test "parse_and_validate extracts strict allowlisted bold-lead slots, deduplicates unknowns, and ignores non-allowlisted keys" {
  let cfg =
    #|preset: adr
    #|id_width: 4
  let schema = match @validate.parse_docdag_schema(cfg) {
    Ok(s) => s
    Err(diags) =>
      fail("Unexpected schema err: \{@ir.diagnostics_to_json(diags)}")
  }
  let adr =
    #|---
    #|title: 日本語太字リードスロット抽出
    #|date: 2026-06-20
    #|status: accepted
    #|---
    #|## ステータス
    #|Accepted
    #|## コンテキスト
    #|- **確かめていないこと。** 負荷 10 倍時のメモリ上限
    #|- **確かめていないこと。** なし
    #|- **失うもの：** コンテキスト内では昇格しない
    #|- **懸念点：** 許可リスト外は昇格しない
    #|## 決定
    #|```ev-compare
    #|options:
    #|  a: 案 A
    #|  b: 案 B
    #|criteria:
    #|  - 速度: [高, 中]
    #|verdict: a
    #|```
    #|- **確かめていないこと。** 決定セクション内は昇格しない
    #|## 根拠（調査結果・出典）
    #|- **確かめていないこと。**
    #|  - 負荷 10 倍時のメモリ上限
    #|  - Safari 印刷レイアウト
    #|  - -
    #|  - none
    #|## 影響とトレードオフ
    #|- **得るもの：** 決定論的な単一 HTML 出力
    #|- **失うもの：** 厳格なスキーマ記述コスト
    #|- **引き受けるリスク：** 独自パーサの保守負荷
    #|- **今後の検証ゲート：** p99 が 500ms を超えたら再評価
    #|- **懸念点：** 非許可キーはどのスロットにも入らない
    #|- **確かめていないこと。。** 二重句読点は一致しない
    #|1. **利点：** 番号付きリストからも抽出する
    #|2. **未確認事項：** 実データでの回帰確認
  match @validate.parse_and_validate_with_schema(adr, schema) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.pros.length(), 2)
      assert_eq(doc.cons_tradeoffs.length(), 1)
      assert_eq(doc.risks.length(), 1)
      assert_eq(doc.revisit_thresholds.length(), 1)
      // Identical string across コンテキスト and 根拠（調査結果・出典） is deduplicated in source order
      assert_eq(doc.unknown_items, [
        "負荷 10 倍時のメモリ上限", "Safari 印刷レイアウト", "実データでの回帰確認",
      ])
      // Bold-lead 失うもの feeds Plane 2 has_cons_tradeoffs and suppresses UncriticalVerdictSignal
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }
}

///|
test "parse_and_validate routes ev-flow and ev-metrics inside H3 Unknowns using block titles" {
  let adr =
    #|---
    #|title: Typed blocks in unknowns
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
    #|### Unknowns
    #|```ev-flow
    #|title: Unverified migration path
    #|steps:
    #|  - id: s1
    #|    label: Migrate
    #|```
    #|```ev-metrics
    #|title: Unverified latency target
    #|bars:
    #|  - label: Draft
    #|    value: 10
    #|```
    #|### Accepted Risks
    #|- Residual rollback window
  match @validate.parse_and_validate(adr) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.flows.length(), 1)
      assert_eq(doc.metrics.length(), 1)
      assert_eq(doc.unknowns.length(), 2)
      assert_eq(doc.unknown_items, [
        "Unverified migration path", "Unverified latency target",
      ])
      assert_eq(doc.risks.length(), 1)
    }
  }
}

///|
test "parse_and_validate accepts ev-flow reordered keys and exact upper bounds (8 lanes, 32 steps, 64 edges)" {
  let buf = StringBuilder()
  buf.write_string("```ev-flow\nedges:\n")
  for i = 0; i < 64; i = i + 1 {
    let from_i = i % 32
    let to_i = (i + 1) % 32
    buf.write_string("  - from: s\{from_i}\n    to: s\{to_i}\n")
  }
  buf.write_string("steps:\n")
  for i = 0; i < 32; i = i + 1 {
    let lane_i = i % 8
    buf.write_string(
      "  - id: s\{i}\n    label: Step \{i}\n    lane: l\{lane_i}\n",
    )
  }
  buf.write_string("lanes:\n")
  for i = 0; i < 8; i = i + 1 {
    buf.write_string("  - id: l\{i}\n    label: Lane \{i}\n")
  }
  buf.write_string("title: Max valid flow\n```")
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Max bounds flow", buf.to_string()),
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.flows.length(), 1)
      assert_eq(doc.flows[0].lanes.length(), 8)
      assert_eq(doc.flows[0].steps.length(), 32)
      assert_eq(doc.flows[0].edges.length(), 64)
    }
  }
}

///|
test "parse_and_validate covers ev-metrics boundary decimals, single-series blocks, fullwidth digits, and unclosed fence" {
  // Breakdown-only block with 16 items (exact upper bound)
  let bd_only = StringBuilder()
  bd_only.write_string("```ev-metrics\ntitle: Max breakdown\nbreakdown:\n")
  for i = 0; i < 16; i = i + 1 {
    bd_only.write_string("  - label: S\{i}\n    value: 0.005\n")
  }
  bd_only.write_string("```")
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Breakdown only", bd_only.to_string()),
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.metrics[0].breakdown.length(), 16)
      assert_eq(doc.metrics[0].breakdown[0].value_milli, 5L)
      assert_eq(doc.metrics[0].bars, [])
      assert_eq(doc.metrics[0].unit, None)
    }
  }

  // Bars-only with equal min/max, ASCII space trimming, and 1000000000.000
  let bars_only =
    #|```ev-metrics
    #|title: Boundary bars
    #|bars:
    #|  - label: Point range
    #|    min: 5
    #|    max: 5
    #|  - label: Padded scalar
    #|    value: " 12.34 "
    #|  - label: Max with zeros
    #|    value: 1000000000.000
    #|```
  match
    @validate.parse_and_validate(adr_with_decision_body("Bars only", bars_only)) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.metrics[0].breakdown, [])
      assert_eq(
        doc.metrics[0].bars[0].value,
        @ir.MetricBarValue::Range(
          min_milli=5_000L,
          max_milli=5_000L,
          raw_min="5",
          raw_max="5",
        ),
      )
      assert_eq(
        doc.metrics[0].bars[1].value,
        @ir.MetricBarValue::Single(value_milli=12_340L, raw="12.34"),
      )
      assert_eq(
        doc.metrics[0].bars[2].value,
        @ir.MetricBarValue::Single(
          value_milli=1_000_000_000_000L,
          raw="1000000000.000",
        ),
      )
    }
  }

  // Fullwidth digits rejected as E_METRICS_INVALID_NUMBER
  let fullwidth =
    #|```ev-metrics
    #|title: Fullwidth digits
    #|bars:
    #|  - label: Bad
    #|    value: "１０"
    #|```
  match
    @validate.parse_and_validate(adr_with_decision_body("Fullwidth", fullwidth)) {
    Ok(_) => fail("Expected E_METRICS_INVALID_NUMBER")
    Err(diags) => assert_true(has_diag_code(diags, "E_METRICS_INVALID_NUMBER"))
  }

  // Empty breakdown sequence without bars emits both E_METRICS_INVALID_BREAKDOWN and E_METRICS_EMPTY_DATA
  let empty_bd =
    #|```ev-metrics
    #|title: Empty breakdown
    #|breakdown: []
    #|```
  match
    @validate.parse_and_validate(adr_with_decision_body("Empty bd", empty_bd)) {
    Ok(_) => fail("Expected empty breakdown errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_METRICS_INVALID_BREAKDOWN"))
      assert_true(has_diag_code(diags, "E_METRICS_EMPTY_DATA"))
    }
  }

  // Bar missing value/min/max emits E_METRICS_INVALID_BARS
  let missing_val =
    #|```ev-metrics
    #|title: Missing value
    #|bars:
    #|  - label: Incomplete
    #|```
  match
    @validate.parse_and_validate(
      adr_with_decision_body("Missing bar val", missing_val),
    ) {
    Ok(_) => fail("Expected E_METRICS_INVALID_BARS")
    Err(diags) => assert_true(has_diag_code(diags, "E_METRICS_INVALID_BARS"))
  }

  // Unclosed ev-metrics fence emits E_MD_UNCLOSED_FENCE without cascading metrics noise
  let unclosed =
    #|---
    #|title: Unclosed metrics
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-metrics
    #|title: Incomplete
    #|## Consequences
  match @validate.parse_and_validate(unclosed) {
    Ok(_) => fail("Expected E_MD_UNCLOSED_FENCE")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_MD_UNCLOSED_FENCE"))
      assert_true(!has_diag_code(diags, "E_METRICS_EMPTY_DATA"))
    }
  }
}

///|
test "parse_and_validate skips placeholder-only bold-lead children and handles inline code after bold key" {
  let adr =
    #|---
    #|title: Placeholder nested bold-lead
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|- **Unknowns:**
    #|  - なし
    #|  - -
    #|  - N/A
    #|- **確かめていないこと。** `wasm` メモリ上限
    #|## Decision
    #|## Consequences
    #|- **Pros:** Fast zero-JS switching
    #|- **Cons:** Fixed schema vocabulary
    #|- **Risks:** Custom parser upkeep
    #|- **Verification Gates:** Revisit if bundle exceeds 128 KB
  match @validate.parse_and_validate(adr) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.unknowns.length(), 1)
      assert_eq(doc.unknown_items, ["wasm メモリ上限"])
      assert_eq(doc.pros.length(), 1)
      assert_eq(doc.cons_tradeoffs.length(), 1)
      assert_eq(doc.risks.length(), 1)
      assert_eq(doc.revisit_thresholds.length(), 1)
      assert_eq(doc.audit.has_cons_tradeoffs, true)
    }
  }
}

///|
test "parse_and_validate deduplicates slot blocks and drops placeholder items without mutating sections" {
  let cfg =
    #|preset: adr
    #|id_width: 4
  let schema = match @validate.parse_docdag_schema(cfg) {
    Ok(s) => s
    Err(diags) =>
      fail("Unexpected schema err: \{@ir.diagnostics_to_json(diags)}")
  }
  let adr =
    #|---
    #|title: Slot block dedup and placeholder filtering
    #|date: 2026-06-20
    #|status: accepted
    #|---
    #|## ステータス
    #|Accepted
    #|## コンテキスト
    #|- **確かめていないこと。** 負荷 10 倍時のメモリ上限
    #|- **確かめていないこと。** 負荷 10 倍時のメモリ上限
    #|## 決定
    #|Keep verbatim source sections intact.
    #|## 根拠（調査結果・出典）
    #|- **確かめていないこと。**
    #|  - 負荷 10 倍時のメモリ上限
    #|  - Safari 印刷レイアウト
    #|  - -
    #|  - none
    #|  - なし
    #|  - N/A
    #|  - Group item
    #|    - Child A
    #|    - none
    #|  - Group item
    #|    - Child A
    #|    - -
    #|  - Group item
    #|    - Child B
    #|  - -
    #|    - Nested under placeholder
    #|  1. Safari 印刷レイアウト
    #|  2. -
    #|## 影響とトレードオフ
    #|- **得るもの：** Shared across slots
    #|- **メリット：**
    #|  - Shared across slots
    #|  - Unique pro
    #|  - -
    #|  - none
    #|- **利点：**
    #|  - Unique pro
    #|  - N/A
    #|- **引き受けるリスク：** Shared across slots
    #|- **リスク：**
    #|  - Shared across slots
    #|  - Unique risk
    #|  - なし
    #|### Unknowns
    #|Safari 印刷レイアウト
    #|
    #|```text
    #|check peak rss
    #|```
    #|
    #|```text
    #|  check peak rss  
    #|```
    #|
    #|```text
    #|none
    #|```
    #|
    #|| Question | Owner |
    #|| --- | --- |
    #|| Cold start | Core |
    #|| なし | - |
    #|| Cold start | Core |
    #|
    #|### Pros
    #|- Unique pro
    #|- Second pro
    #|
    #|```text
    #|bench ok
    #|```
    #|
    #|```text
    #|bench ok
    #|```
    #|
    #|### Cons / Tradeoffs
    #|- Tradeoff A
    #|- Tradeoff A
    #|- -
    #|
    #|### Revisit Threshold
    #|- p99 > 500ms
    #|- p99 > 500ms
    #|- none
  match @validate.parse_and_validate_with_schema(adr, schema) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      // Exact-once unknown_items in source order, with zero placeholders
      assert_eq(doc.unknown_items, [
        "負荷 10 倍時のメモリ上限", "Safari 印刷レイアウト", "Group item",
        "Child A", "Child B", "Nested under placeholder", "check peak rss", "Cold start | Core",
      ])
      // doc.unknowns contains only filtered non-empty blocks:
      // 1. Paragraph("負荷 10 倍時のメモリ上限") from Context
      // 2. Filtered BulletList from Evidence (no dup leaf, no `-`/`none`/`なし`/`N/A`,
      //    duplicate Group item with only dup/placeholder children dropped,
      //    duplicate Group item with unique Child B kept as parent container,
      //    placeholder parent with unique child kept)
      //    (OrderedList with only dup + `-` dropped completely!)
      // 3. Unique CodeBlock("check peak rss") (dup paragraph, dup code, placeholder code dropped)
      // 4. Filtered Table with single unique row ("Cold start | Core")
      assert_eq(doc.unknowns.length(), 4)
      assert_eq(
        doc.unknowns[0],
        @ir.Block::Paragraph([
          @ir.Inline::Text("負荷 10 倍時のメモリ上限"),
        ]),
      )
      assert_eq(
        doc.unknowns[1],
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Text("Safari 印刷レイアウト"),
          ]),
          {
            inlines: [@ir.Inline::Text("Group item")],
            children: [
              @ir.Block::BulletList([
                @ir.ListItem::simple([@ir.Inline::Text("Child A")]),
              ]),
            ],
          },
          {
            inlines: [@ir.Inline::Text("Group item")],
            children: [
              @ir.Block::BulletList([
                @ir.ListItem::simple([@ir.Inline::Text("Child B")]),
              ]),
            ],
          },
          {
            inlines: [@ir.Inline::Text("-")],
            children: [
              @ir.Block::BulletList([
                @ir.ListItem::simple([
                  @ir.Inline::Text("Nested under placeholder"),
                ]),
              ]),
            ],
          },
        ]),
      )
      assert_eq(
        doc.unknowns[2],
        @ir.Block::CodeBlock(lang="text", code="check peak rss"),
      )
      match doc.unknowns[3] {
        @ir.Block::Table(rows~, ..) => assert_eq(rows.length(), 1)
        _ => fail("Expected filtered Table in doc.unknowns[3]")
      }

      // Per-SlotKind dedup: Pros and Risks do not suppress each other's "Shared across slots"
      assert_eq(doc.pros, [
        @ir.Block::Paragraph([@ir.Inline::Text("Shared across slots")]),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Unique pro")]),
        ]),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Second pro")]),
        ]),
        @ir.Block::CodeBlock(lang="text", code="bench ok"),
      ])
      assert_eq(doc.risks, [
        @ir.Block::Paragraph([@ir.Inline::Text("Shared across slots")]),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Unique risk")]),
        ]),
      ])
      assert_eq(doc.cons_tradeoffs, [
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Tradeoff A")]),
        ]),
      ])
      assert_eq(doc.revisit_thresholds, [
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("p99 > 500ms")]),
        ]),
      ])

      // Verbatim doc.sections must stay completely untouched!
      let evidence_sec = doc.sections[3]
      match evidence_sec.blocks[0] {
        @ir.Block::BulletList(outer) => {
          assert_eq(outer.length(), 1)
          assert_eq(outer[0].children.length(), 2)
          match outer[0].children[0] {
            @ir.Block::BulletList(raw_items) =>
              assert_eq(raw_items.length(), 10)
            _ => fail("Expected raw BulletList in section")
          }
          match outer[0].children[1] {
            @ir.Block::OrderedList(raw_ord) => assert_eq(raw_ord.length(), 2)
            _ => fail("Expected raw OrderedList in section")
          }
        }
        _ => fail("Expected outer BulletList in Evidence")
      }
    }
  }
}

///|
test "parse_and_validate extracts outside-delimiter bold-lead slots and rejects undelimited or doubled delimiters" {
  let malformed_only_adr =
    #|---
    #|title: Malformed and undelimited bold leads
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|- **Unknowns** are tracked in a separate document.
    #|- **Unknowns。。** doubled Japanese period is not promoted.
    #|- **Unknowns.:** mixed doubled delimiters are not promoted.
    #|- **Unknowns. :** spaced doubled delimiters are not promoted.
    #|- **:** delimiter alone is not promoted.
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Option A
    #|  b: Option B
    #|criteria:
    #|  - Speed: [high, mid]
    #|verdict: a
    #|```
    #|## Consequences
    #|- **Tradeoffs** were deferred.
    #|- **Cons..** doubled ASCII period.
    #|- **Pros。。** x
    #|- **Pros::** doubled ASCII colon
    #|- **Risks** remain unchanged.
    #|- **Revisit Threshold** will be decided after launch.
  match @validate.parse_and_validate(malformed_only_adr) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.unknowns, [])
      assert_eq(doc.unknown_items, [])
      assert_eq(doc.pros, [])
      assert_eq(doc.cons_tradeoffs, [])
      assert_eq(doc.risks, [])
      assert_eq(doc.revisit_thresholds, [])
      assert_eq(doc.audit.has_cons_tradeoffs, false)
      assert_eq(doc.audit.uncritical_verdicts, [
        { compare_index: 0, verdict_key: "a", verdict_label: "Option A", },
      ])
    }
  }

  let outside_delim_adr =
    #|---
    #|title: Outside-delimiter bold-lead extraction with malformed neighbors
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|- **Unknowns** are tracked in a separate document.
    #|- **Unknowns**: colon outside bold is promoted.
    #|- **Unknowns。。** doubled Japanese period is not promoted.
    #|- **Unknowns.:** mixed doubled delimiters are not promoted.
    #|- **Unknowns. :** spaced doubled delimiters are not promoted.
    #|- **:** delimiter alone is not promoted.
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Option A
    #|  b: Option B
    #|criteria:
    #|  - Speed: [high, mid]
    #|verdict: a
    #|```
    #|## Consequences
    #|- **Tradeoffs** were deferred.
    #|- **Cons / Tradeoffs**: colon outside bold.
    #|- **Cons..** doubled ASCII period.
    #|- **Pros**: Fast
    #|- **Pros。。** x
    #|- **Pros::** doubled ASCII colon
    #|- **Risks** remain unchanged.
    #|- **Revisit Threshold** will be decided after launch.
  match @validate.parse_and_validate(outside_delim_adr) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.unknowns, [
        @ir.Block::Paragraph([
          @ir.Inline::Text("colon outside bold is promoted."),
        ]),
      ])
      assert_eq(doc.unknown_items, ["colon outside bold is promoted."])
      assert_eq(doc.pros, [@ir.Block::Paragraph([@ir.Inline::Text("Fast")])])
      assert_eq(doc.cons_tradeoffs, [
        @ir.Block::Paragraph([@ir.Inline::Text("colon outside bold.")]),
      ])
      assert_eq(doc.risks, [])
      assert_eq(doc.revisit_thresholds, [])
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }

  // Explicit H3 headings without trailing punctuation still route normally
  let h3_adr =
    #|---
    #|title: H3 slot headings without trailing punctuation
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
    #|### Pros
    #|- Clean heading
    #|### Cons / Tradeoffs
    #|- Explicit tradeoff
    #|### Risks
    #|- Explicit risk
    #|### Unknowns
    #|- Explicit unknown
    #|### Revisit Threshold
    #|- Explicit threshold
  match @validate.parse_and_validate(h3_adr) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.pros.length(), 1)
      assert_eq(doc.cons_tradeoffs.length(), 1)
      assert_eq(doc.risks.length(), 1)
      assert_eq(doc.unknowns.length(), 1)
      assert_eq(doc.unknown_items, ["Explicit unknown"])
      assert_eq(doc.revisit_thresholds.length(), 1)
      assert_eq(doc.audit.has_cons_tradeoffs, true)
    }
  }
}
