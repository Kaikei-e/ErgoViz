///|
fn fig_step(
  id : String,
  label : String,
  lane~ : String? = None,
  note~ : String? = None,
  kind~ : @ir.FlowStepKind = @ir.FlowStepKind::Step,
  zone~ : @ir.FlowZone = @ir.FlowZone::Neutral,
) -> @ir.FlowStep {
  { id, label, lane, note, kind, zone, }
}

///|
fn fig_render_flow_body(flow : @ir.FlowBlock) -> String raise {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    flows=[flow],
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [@ir.Block::Flow(flow)],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  body_of(html)
}

///|
fn fig_render_metrics_body(mb : @ir.MetricsBlock) -> String raise {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    metrics=[mb],
    sections=[
      {
        kind: @ir.SectionKind::Evidence,
        heading: "Evidence",
        blocks: [@ir.Block::Metrics(mb)],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  body_of(html)
}

///|
fn fig_render_tree_body(tree : @ir.TreeBlock) -> String raise {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    trees=[tree],
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [@ir.Block::Tree(tree)],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  body_of(html)
}

///|
fn fig_extract_figure(body : String, cls : String) -> String raise {
  match extract_between(body, "<figure class=\"\{cls}\">", "</figure>") {
    Some(inner) => inner
    None => fail("missing <figure class=\"\{cls}\">...</figure>")
  }
}

///|
fn fig_extract_stages(flow_fig : String) -> Array[String] raise {
  let stages : Array[String] = []
  let mut pos : Int32 = 0
  while true {
    let start = find_substr(flow_fig, "<li ", pos)
    if start < 0 {
      break
    }
    let end = find_substr(flow_fig, "</li>", start)
    if end < 0 {
      fail("unterminated <li> in ev-flow-figure")
    }
    stages.push(slice_units(flow_fig, start, end + 5))
    pos = end + 5
  }
  stages
}

///|
fn fig_opening_tag(html_fragment : String) -> String raise {
  let gt = find_substr(html_fragment, ">", 0)
  if gt < 0 {
    fail("missing closing '>' in tag fragment")
  }
  slice_units(html_fragment, 0, gt + 1)
}

///|
fn fig_tag_has_class(tag : String, cls : String) -> Bool raise {
  match extract_between(tag, "class=\"", "\"") {
    Some(class_attr) => (" " + class_attr + " ").contains(" " + cls + " ")
    None => fail("missing class attribute on tag: " + tag)
  }
}

///|
fn fig_assert_metrics_svgs_accessible_and_textless(
  metrics_fig : String,
) -> Unit raise {
  let mut pos : Int32 = 0
  while true {
    let start = find_substr(metrics_fig, "<svg", pos)
    if start < 0 {
      break
    }
    let end = find_substr(metrics_fig, "</svg>", start)
    if end < 0 {
      fail("unterminated <svg> in ev-metrics-figure")
    }
    let svg = slice_units(metrics_fig, start, end + 6)
    let open_tag = fig_opening_tag(svg)
    assert_true(open_tag.contains("aria-hidden=\"true\""))
    assert_false(svg.contains("<text"))
    pos = end + 6
  }
}

///|
test "ev-flow renders 1-step and 7-step tracks without row modifiers and suppresses zone paragraph when no step has a zone" {
  let flow_one : @ir.FlowBlock = {
    title: "Single Step",
    lanes: [],
    steps: [fig_step("s1", "Only Step", kind=@ir.FlowStepKind::Start)],
    edges: [],
    span: { line: 10, col: 1, },
  }
  let body_one = fig_render_flow_body(flow_one)
  let fig_one = fig_extract_figure(body_one, "ev-figure ev-flow-figure")
  assert_false(fig_one.contains("<svg"))
  assert_true(
    fig_one.has_prefix(
      "<figcaption class=\"ev-figure-caption\">Single Step</figcaption><ol class=\"ev-track\">",
    ),
  )
  assert_false(fig_one.contains("ev-track-row"))
  assert_false(fig_one.contains("ev-stage-zone"))
  assert_false(fig_one.contains("ev-stage-note"))
  assert_false(fig_one.contains("ev-stage-lane"))
  assert_false(fig_one.contains("ev-stage-next"))
  assert_false(fig_one.contains("ev-stage-nolink"))
  assert_true(
    fig_one.contains(
      "<li class=\"ev-stage ev-stage-neutral ev-stage-kind-start\"><p class=\"ev-stage-label\">Only Step</p></li>",
    ),
  )

  let seven_steps : Array[@ir.FlowStep] = []
  let seven_edges : Array[@ir.FlowEdge] = []
  for i = 1; i <= 7; i = i + 1 {
    let sid = "n\{i}"
    seven_steps.push(fig_step(sid, "Stage \{i}"))
    if i > 1 {
      seven_edges.push({ from: "n\{i - 1}", to: sid, label: None, })
    }
  }
  let flow_seven : @ir.FlowBlock = {
    title: "Seven Steps",
    lanes: [],
    steps: seven_steps,
    edges: seven_edges,
    span: { line: 20, col: 1, },
  }
  let body_seven = fig_render_flow_body(flow_seven)
  let fig_seven = fig_extract_figure(body_seven, "ev-figure ev-flow-figure")
  assert_false(fig_seven.contains("<svg"))
  assert_true(
    fig_seven.contains(
      "<figcaption class=\"ev-figure-caption\">Seven Steps</figcaption><ol class=\"ev-track\">",
    ),
  )
  assert_false(fig_seven.contains("ev-track-row"))
  assert_false(fig_seven.contains("ev-stage-zone"))
  assert_false(fig_seven.contains("ev-stage-next"))
  assert_false(fig_seven.contains("ev-stage-nolink"))
  assert_eq(fig_extract_stages(fig_seven).length(), 7)
}

///|
test "ev-flow renders 2-step and 6-step row tracks with zone words, neutral gate as gate, empty zone paragraph rule, and kind classes" {
  let flow_two : @ir.FlowBlock = {
    title: "Two Step Gate",
    lanes: [],
    steps: [
      fig_step(
        "a",
        "Check",
        kind=@ir.FlowStepKind::Gate,
        zone=@ir.FlowZone::Neutral,
      ),
      fig_step(
        "b",
        "Apply",
        kind=@ir.FlowStepKind::End,
        zone=@ir.FlowZone::Neutral,
      ),
    ],
    edges: [{ from: "a", to: "b", label: None, }],
    span: { line: 10, col: 1, },
  }
  let body_two = fig_render_flow_body(flow_two)
  let fig_two = fig_extract_figure(body_two, "ev-figure ev-flow-figure")
  assert_false(fig_two.contains("<svg"))
  assert_true(
    fig_two.contains("<ol class=\"ev-track ev-track-row ev-track-2\">"),
  )
  let stages_two = fig_extract_stages(fig_two)
  assert_eq(stages_two.length(), 2)
  assert_eq(
    stages_two[0],
    "<li class=\"ev-stage ev-stage-gate ev-stage-kind-gate\"><p class=\"ev-stage-zone\">Gate</p><p class=\"ev-stage-label\">Check</p></li>",
  )
  assert_eq(
    stages_two[1],
    "<li class=\"ev-stage ev-stage-neutral ev-stage-kind-end\"><p class=\"ev-stage-zone\"></p><p class=\"ev-stage-label\">Apply</p></li>",
  )

  let flow_six : @ir.FlowBlock = {
    title: "Six Stage Rollout",
    lanes: [],
    steps: [
      fig_step(
        "s1",
        "Start",
        kind=@ir.FlowStepKind::Start,
        zone=@ir.FlowZone::Reversible,
      ),
      fig_step(
        "s2",
        "Stage",
        kind=@ir.FlowStepKind::Step,
        zone=@ir.FlowZone::Neutral,
      ),
      fig_step(
        "s3",
        "Review",
        kind=@ir.FlowStepKind::Gate,
        zone=@ir.FlowZone::Gate,
      ),
      fig_step(
        "s4",
        "Neutral Gate",
        kind=@ir.FlowStepKind::Gate,
        zone=@ir.FlowZone::Neutral,
      ),
      fig_step(
        "s5",
        "Cutover",
        kind=@ir.FlowStepKind::Step,
        zone=@ir.FlowZone::Irreversible,
      ),
      fig_step(
        "s6",
        "Done",
        kind=@ir.FlowStepKind::End,
        zone=@ir.FlowZone::Irreversible,
      ),
    ],
    edges: [
      { from: "s1", to: "s2", label: None, },
      { from: "s2", to: "s3", label: None, },
      { from: "s3", to: "s4", label: None, },
      { from: "s4", to: "s5", label: None, },
      { from: "s5", to: "s6", label: None, },
    ],
    span: { line: 30, col: 1, },
  }
  let body_six = fig_render_flow_body(flow_six)
  let fig_six = fig_extract_figure(body_six, "ev-figure ev-flow-figure")
  assert_false(fig_six.contains("<svg"))
  assert_true(
    fig_six.contains("<ol class=\"ev-track ev-track-row ev-track-6\">"),
  )
  let stages_six = fig_extract_stages(fig_six)
  assert_eq(stages_six.length(), 6)
  assert_true(
    stages_six[0].contains(
      "<li class=\"ev-stage ev-stage-reversible ev-stage-kind-start\"><p class=\"ev-stage-zone\">Reversible</p>",
    ),
  )
  assert_true(
    stages_six[1].contains(
      "<li class=\"ev-stage ev-stage-neutral ev-stage-kind-step\"><p class=\"ev-stage-zone\"></p>",
    ),
  )
  assert_true(
    stages_six[2].contains(
      "<li class=\"ev-stage ev-stage-gate ev-stage-kind-gate\"><p class=\"ev-stage-zone\">Gate</p>",
    ),
  )
  assert_true(
    stages_six[3].contains(
      "<li class=\"ev-stage ev-stage-gate ev-stage-kind-gate\"><p class=\"ev-stage-zone\">Gate</p>",
    ),
  )
  assert_true(
    stages_six[4].contains(
      "<li class=\"ev-stage ev-stage-irreversible ev-stage-kind-step\"><p class=\"ev-stage-zone\">Irreversible</p>",
    ),
  )
  assert_true(
    stages_six[5].contains(
      "<li class=\"ev-stage ev-stage-irreversible ev-stage-kind-end\"><p class=\"ev-stage-zone\">Irreversible</p>",
    ),
  )
}

///|
test "ev-flow renders note, lane label, Next edge text, and ev-stage-nolink rules" {
  let flow : @ir.FlowBlock = {
    title: "Release Flow",
    lanes: [
      { id: "lane_cli", label: "CLI Runner", },
      { id: "lane_srv", label: "Control Plane", },
    ],
    steps: [
      fig_step(
        "s_init",
        "Prepare",
        lane=Some("lane_cli"),
        note=Some("Dry run"),
        kind=@ir.FlowStepKind::Start,
        zone=@ir.FlowZone::Reversible,
      ),
      fig_step(
        "s_check",
        "Verify",
        lane=Some("lane_srv"),
        kind=@ir.FlowStepKind::Gate,
        zone=@ir.FlowZone::Gate,
      ),
      fig_step(
        "s_branch",
        "Manual Override",
        kind=@ir.FlowStepKind::Step,
        zone=@ir.FlowZone::Reversible,
      ),
      fig_step(
        "s_deadend",
        "Hold",
        kind=@ir.FlowStepKind::Step,
        zone=@ir.FlowZone::Neutral,
      ),
      fig_step(
        "s_deploy",
        "Deploy",
        lane=Some("lane_srv"),
        note=Some("Final"),
        kind=@ir.FlowStepKind::End,
        zone=@ir.FlowZone::Irreversible,
      ),
    ],
    edges: [
      // Labelled sequential edge: emits Next, no nolink.
      { from: "s_init", to: "s_check", label: Some("pass"), },
      // Unlabelled sequential edge + branch edge: emits Next with all outgoing joined by "; ", no nolink.
      { from: "s_check", to: "s_branch", label: None, },
      { from: "s_check", to: "s_deploy", label: Some("fast path"), },
      // Branch skipping s_deadend: emits Next, gets ev-stage-nolink.
      { from: "s_branch", to: "s_deploy", label: Some("approve"), },
      // s_deadend has no outgoing edges: gets ev-stage-nolink, no Next.
      // Last step s_deploy has a back edge: emits Next, must NOT get ev-stage-nolink.
      { from: "s_deploy", to: "s_init", label: Some("rollback"), },
    ],
    span: { line: 10, col: 1, },
  }
  let body = fig_render_flow_body(flow)
  let fig = fig_extract_figure(body, "ev-figure ev-flow-figure")
  assert_false(fig.contains("<svg"))
  let stages = fig_extract_stages(fig)
  assert_eq(stages.length(), 5)

  // Step 0: labelled sequential edge, note, lane label, no nolink.
  let tag0 = fig_opening_tag(stages[0])
  assert_false(fig_tag_has_class(tag0, "ev-stage-nolink"))
  assert_eq(
    stages[0],
    "<li class=\"ev-stage ev-stage-reversible ev-stage-kind-start\"><p class=\"ev-stage-zone\">Reversible</p><p class=\"ev-stage-label\">Prepare</p><p class=\"ev-stage-note\">Dry run</p><p class=\"ev-stage-lane\">CLI Runner</p><p class=\"ev-stage-next\">Next: Verify (pass)</p></li>",
  )

  // Step 1: sequential unlabelled + branch joined with "; ", no nolink.
  let tag1 = fig_opening_tag(stages[1])
  assert_false(fig_tag_has_class(tag1, "ev-stage-nolink"))
  assert_true(
    stages[1].contains("<p class=\"ev-stage-lane\">Control Plane</p>"),
  )
  assert_false(stages[1].contains("ev-stage-note"))
  assert_true(
    stages[1].contains(
      "<p class=\"ev-stage-next\">Next: Manual Override; Deploy (fast path)</p>",
    ),
  )

  // Step 2: branch only (no edge to s_deadend) -> gets ev-stage-nolink.
  let tag2 = fig_opening_tag(stages[2])
  assert_true(fig_tag_has_class(tag2, "ev-stage-nolink"))
  assert_true(
    stages[2].contains("<p class=\"ev-stage-next\">Next: Deploy (approve)</p>"),
  )

  // Step 3: no outgoing edge -> gets ev-stage-nolink and no Next.
  let tag3 = fig_opening_tag(stages[3])
  assert_true(fig_tag_has_class(tag3, "ev-stage-nolink"))
  assert_false(stages[3].contains("ev-stage-next"))

  // Step 4 (last): back edge -> emits Next and must NOT get ev-stage-nolink.
  let tag4 = fig_opening_tag(stages[4])
  assert_false(fig_tag_has_class(tag4, "ev-stage-nolink"))
  assert_true(
    stages[4].contains(
      "<p class=\"ev-stage-next\">Next: Prepare (rollback)</p>",
    ),
  )
}

///|
test "ev-flow escapes XSS payloads in title, labels, notes, lanes, and edge labels" {
  let payload = "</figcaption><script>alert(1)</script><img src=x onerror=alert(1)>\" onclick=\"evil()"
  let flow : @ir.FlowBlock = {
    title: "Flow " + payload,
    lanes: [{ id: "l1", label: "Lane " + payload, }],
    steps: [
      fig_step(
        "s1",
        "Step1 " + payload,
        lane=Some("l1"),
        note=Some("Note " + payload),
        kind=@ir.FlowStepKind::Start,
        zone=@ir.FlowZone::Reversible,
      ),
      fig_step(
        "s2",
        "Step2 " + payload,
        kind=@ir.FlowStepKind::End,
        zone=@ir.FlowZone::Irreversible,
      ),
    ],
    edges: [{ from: "s1", to: "s2", label: Some("Edge " + payload), }],
    span: { line: 15, col: 1, },
  }
  let body = fig_render_flow_body(flow)
  let fig = fig_extract_figure(body, "ev-figure ev-flow-figure")
  let escaped = "&lt;/figcaption&gt;&lt;script&gt;alert(1)&lt;/script&gt;&lt;img src=x onerror=alert(1)&gt;&quot; onclick=&quot;evil()"
  assert_false(fig.contains("<svg"))
  assert_false(fig.contains("<script>"))
  assert_false(fig.contains("<img "))
  assert_true(
    fig.contains(
      "<figcaption class=\"ev-figure-caption\">Flow \{escaped}</figcaption>",
    ),
  )
  assert_true(fig.contains("<p class=\"ev-stage-label\">Step1 \{escaped}</p>"))
  assert_true(fig.contains("<p class=\"ev-stage-note\">Note \{escaped}</p>"))
  assert_true(fig.contains("<p class=\"ev-stage-lane\">Lane \{escaped}</p>"))
  assert_true(
    fig.contains(
      "<p class=\"ev-stage-next\">Next: Step2 \{escaped} (Edge \{escaped})</p>",
    ),
  )
}

///|
test "ev-metrics renders breakdown-only figure with exact stack rects, swatches, unit, and percent text" {
  let mb : @ir.MetricsBlock = {
    title: "Request Share",
    unit: Some("req"),
    breakdown: [
      {
        label: "Cache Hit",
        value_milli: 1000L,
        raw_value: "1",
        tone: @ir.MetricTone::Ok,
      },
      {
        label: "Origin Fetch",
        value_milli: 3000L,
        raw_value: "3",
        tone: @ir.MetricTone::Warn,
      },
    ],
    bars: [],
    threshold: None,
    span: { line: 10, col: 1, },
  }
  let body = fig_render_metrics_body(mb)
  let fig = fig_extract_figure(body, "ev-figure ev-metrics-figure")
  fig_assert_metrics_svgs_accessible_and_textless(fig)

  assert_true(
    fig.has_prefix(
      "<figcaption class=\"ev-figure-caption\">Request Share <span class=\"ev-figure-unit\">(req)</span></figcaption><svg class=\"ev-metric-stack\" viewBox=\"0 0 1000 20\" preserveAspectRatio=\"none\" aria-hidden=\"true\">",
    ),
  )
  assert_true(
    fig.contains(
      "<rect class=\"ev-metric-seg-ok\" x=\"0\" y=\"0\" width=\"250\" height=\"20\"",
    ),
  )
  assert_true(
    fig.contains(
      "<rect class=\"ev-metric-seg-warn\" x=\"250\" y=\"0\" width=\"750\" height=\"20\"",
    ),
  )
  assert_true(
    fig.contains(
      "<table class=\"ev-metric-table\"><tbody><tr><th scope=\"row\"><span class=\"ev-metric-swatch ev-metric-seg-ok\" aria-hidden=\"true\"></span>Cache Hit</th><td class=\"ev-metric-num\">1 req</td><td class=\"ev-metric-num ev-metric-pct\">25.0%</td></tr><tr><th scope=\"row\"><span class=\"ev-metric-swatch ev-metric-seg-warn\" aria-hidden=\"true\"></span>Origin Fetch</th><td class=\"ev-metric-num\">3 req</td><td class=\"ev-metric-num ev-metric-pct\">75.0%</td></tr></tbody></table>",
    ),
  )
  assert_false(fig.contains("ev-metric-bars"))
  assert_false(fig.contains("ev-metric-bar\""))
  assert_false(fig.contains("ev-metric-limit"))
}

///|
test "ev-metrics renders bars-only figure with range en dash, note, and threshold inside scale" {
  let mb : @ir.MetricsBlock = {
    title: "Hook Latency",
    unit: Some("ms"),
    breakdown: [],
    bars: [
      {
        label: "Fast Path",
        value: @ir.MetricBarValue::Range(
          min_milli=2000L,
          max_milli=5000L,
          raw_min="2",
          raw_max="5",
        ),
        note: Some("p50\u{2013}p95"),
        tone: @ir.MetricTone::Ok,
      },
      {
        label: "Slow Path",
        value: @ir.MetricBarValue::Single(value_milli=10000L, raw="10"),
        note: None,
        tone: @ir.MetricTone::Danger,
      },
    ],
    threshold: Some({
      value_milli: 20000L,
      raw_value: "20",
      label: Some("Budget"),
    }),
    span: { line: 20, col: 1, },
  }
  let body = fig_render_metrics_body(mb)
  let fig = fig_extract_figure(body, "ev-figure ev-metrics-figure")
  fig_assert_metrics_svgs_accessible_and_textless(fig)

  assert_false(fig.contains("ev-metric-stack"))
  assert_true(
    fig.has_prefix(
      "<figcaption class=\"ev-figure-caption\">Hook Latency <span class=\"ev-figure-unit\">(ms)</span></figcaption><table class=\"ev-metric-table ev-metric-bars\"><tbody>",
    ),
  )
  assert_true(
    fig.contains(
      "<tr><th scope=\"row\">Fast Path<span class=\"ev-metric-note\">p50\u{2013}p95</span></th><td class=\"ev-metric-cell\"><svg class=\"ev-metric-bar\" viewBox=\"0 0 1000 20\" preserveAspectRatio=\"none\" aria-hidden=\"true\"><rect class=\"ev-metric-track\" x=\"0\" y=\"0\" width=\"1000\" height=\"20\"",
    ),
  )
  // Scale is 20000 milli (since threshold 20000 <= 2 * 10000): Fast Path [2000..5000] -> x=100, width=150; threshold at x=1000.
  assert_true(
    fig.contains(
      "<rect class=\"ev-metric-seg-ok\" x=\"100\" y=\"0\" width=\"150\" height=\"20\"",
    ),
  )
  assert_true(
    fig.contains("<td class=\"ev-metric-num\">2\u{2013}5 ms</td></tr>"),
  )
  // Slow Path [0..10000] -> x=0, width=500; no note span.
  assert_true(fig.contains("<tr><th scope=\"row\">Slow Path</th>"))
  assert_true(
    fig.contains(
      "<rect class=\"ev-metric-seg-danger\" x=\"0\" y=\"0\" width=\"500\" height=\"20\"",
    ),
  )
  assert_true(fig.contains("<td class=\"ev-metric-num\">10 ms</td></tr>"))
  assert_eq(
    count_substr(
      fig, "<line class=\"ev-metric-threshold\" x1=\"1000\" y1=\"0\" x2=\"1000\" y2=\"20\"",
    ),
    2,
  )
  assert_true(
    fig.contains("<p class=\"ev-metric-limit\">Limit: Budget, 20 ms</p>"),
  )
  assert_false(fig.contains("(beyond this scale)"))
}

///|
test "ev-metrics renders combined breakdown and bars with beyond-scale threshold and missing label" {
  let mb : @ir.MetricsBlock = {
    title: "Combined Metrics",
    unit: Some("ms"),
    breakdown: [
      {
        label: "Parse",
        value_milli: 1025L,
        raw_value: "1.025",
        tone: @ir.MetricTone::Accent,
      },
      {
        label: "Render",
        value_milli: 615L,
        raw_value: "0.615",
        tone: @ir.MetricTone::Neutral,
      },
    ],
    bars: [
      {
        label: "Total",
        value: @ir.MetricBarValue::Single(value_milli=10000L, raw="10"),
        note: None,
        tone: @ir.MetricTone::Ok,
      },
    ],
    threshold: Some({ value_milli: 25000L, raw_value: "25", label: None, }),
    span: { line: 30, col: 1, },
  }
  let body = fig_render_metrics_body(mb)
  let fig = fig_extract_figure(body, "ev-figure ev-metrics-figure")
  fig_assert_metrics_svgs_accessible_and_textless(fig)

  assert_true(fig.contains("<svg class=\"ev-metric-stack\""))
  assert_true(
    fig.contains(
      "<rect class=\"ev-metric-seg-accent\" x=\"0\" y=\"0\" width=\"625\" height=\"20\"",
    ),
  )
  assert_true(
    fig.contains(
      "<rect class=\"ev-metric-seg-neutral\" x=\"625\" y=\"0\" width=\"375\" height=\"20\"",
    ),
  )
  assert_true(fig.contains("62.5%"))
  assert_true(fig.contains("37.5%"))
  assert_true(fig.contains("<table class=\"ev-metric-table ev-metric-bars\">"))
  // Beyond-scale threshold (25000 > 2 * 10000) keeps scale at 10000 and omits threshold <line>.
  assert_true(
    fig.contains(
      "<rect class=\"ev-metric-seg-ok\" x=\"0\" y=\"0\" width=\"1000\" height=\"20\"",
    ),
  )
  assert_false(fig.contains("ev-metric-threshold"))
  assert_true(
    fig.contains(
      "<p class=\"ev-metric-limit\">Limit: 25 ms (beyond this scale)</p>",
    ),
  )
}

///|
test "ev-metrics handles missing unit and inside-scale threshold without label" {
  let mb : @ir.MetricsBlock = {
    title: "Unitless Counts",
    unit: None,
    breakdown: [
      {
        label: "Alpha",
        value_milli: 1000L,
        raw_value: "1",
        tone: @ir.MetricTone::Ok,
      },
      {
        label: "Beta",
        value_milli: 3000L,
        raw_value: "3",
        tone: @ir.MetricTone::Accent,
      },
    ],
    bars: [
      {
        label: "Window",
        value: @ir.MetricBarValue::Range(
          min_milli=2000L,
          max_milli=5000L,
          raw_min="2",
          raw_max="5",
        ),
        note: None,
        tone: @ir.MetricTone::Warn,
      },
      {
        label: "Peak",
        value: @ir.MetricBarValue::Single(value_milli=10000L, raw="10"),
        note: None,
        tone: @ir.MetricTone::Ok,
      },
    ],
    threshold: Some({ value_milli: 5000L, raw_value: "5", label: None, }),
    span: { line: 40, col: 1, },
  }
  let body = fig_render_metrics_body(mb)
  let fig = fig_extract_figure(body, "ev-figure ev-metrics-figure")
  fig_assert_metrics_svgs_accessible_and_textless(fig)

  assert_true(
    fig.has_prefix(
      "<figcaption class=\"ev-figure-caption\">Unitless Counts</figcaption><svg class=\"ev-metric-stack\"",
    ),
  )
  assert_false(fig.contains("ev-figure-unit"))
  assert_true(fig.contains("<td class=\"ev-metric-num\">1</td>"))
  assert_true(fig.contains("<td class=\"ev-metric-num\">3</td>"))
  assert_true(fig.contains("<td class=\"ev-metric-num\">2\u{2013}5</td>"))
  assert_true(fig.contains("<td class=\"ev-metric-num\">10</td>"))
  assert_eq(
    count_substr(
      fig, "<line class=\"ev-metric-threshold\" x1=\"500\" y1=\"0\" x2=\"500\" y2=\"20\"",
    ),
    2,
  )
  assert_true(fig.contains("<p class=\"ev-metric-limit\">Limit: 5</p>"))
  assert_false(fig.contains("(beyond this scale)"))
}

///|
test "ev-metrics escapes XSS payloads in title, unit, breakdown, bars, notes, and threshold" {
  let payload = "</figcaption><script>alert(1)</script>\" onclick=\"evil()"
  let mb : @ir.MetricsBlock = {
    title: "Metrics " + payload,
    unit: Some("u" + payload),
    breakdown: [
      {
        label: "Seg " + payload,
        value_milli: 1000L,
        raw_value: "1" + payload,
        tone: @ir.MetricTone::Ok,
      },
    ],
    bars: [
      {
        label: "Bar " + payload,
        value: @ir.MetricBarValue::Range(
          min_milli=1000L,
          max_milli=2000L,
          raw_min="1" + payload,
          raw_max="2" + payload,
        ),
        note: Some("Note " + payload),
        tone: @ir.MetricTone::Accent,
      },
    ],
    threshold: Some({
      value_milli: 5000L,
      raw_value: "5" + payload,
      label: Some("Thr " + payload),
    }),
    span: { line: 50, col: 1, },
  }
  let body = fig_render_metrics_body(mb)
  let fig = fig_extract_figure(body, "ev-figure ev-metrics-figure")
  fig_assert_metrics_svgs_accessible_and_textless(fig)
  let escaped = "&lt;/figcaption&gt;&lt;script&gt;alert(1)&lt;/script&gt;&quot; onclick=&quot;evil()"
  assert_false(fig.contains("<script>"))
  assert_false(fig.contains("onclick=\"evil()"))
  assert_true(
    fig.contains(
      "<figcaption class=\"ev-figure-caption\">Metrics \{escaped} <span class=\"ev-figure-unit\">(u\{escaped})</span></figcaption>",
    ),
  )
  assert_true(fig.contains("Seg \{escaped}"))
  assert_true(fig.contains("1\{escaped} u\{escaped}"))
  assert_true(fig.contains("Bar \{escaped}"))
  assert_true(
    fig.contains("<span class=\"ev-metric-note\">Note \{escaped}</span>"),
  )
  assert_true(fig.contains("1\{escaped}\u{2013}2\{escaped} u\{escaped}"))
  assert_true(
    fig.contains(
      "<p class=\"ev-metric-limit\">Limit: Thr \{escaped}, 5\{escaped} u\{escaped} (beyond this scale)</p>",
    ),
  )
}

///|
test "ev-tree renders flat, compact, and large forms with ev-figure wrapper and ev-figure-caption" {
  let flat_tree : @ir.TreeBlock = {
    title: "Pipeline Stages",
    children: [
      { label: "Parse", note: Some("Layer 1"), children: [], },
      { label: "Render", note: None, children: [], },
    ],
    span: { line: 10, col: 1, },
  }
  let flat_body = fig_render_tree_body(flat_tree)
  let flat_fig = fig_extract_figure(
    flat_body, "ev-figure ev-tree-figure ev-tree-flat",
  )
  assert_true(
    flat_fig.has_prefix(
      "<figcaption class=\"ev-figure-caption\">Pipeline Stages</figcaption><ul class=\"ev-flat-list\">",
    ),
  )
  assert_true(
    flat_fig.contains(
      "<li class=\"ev-flat-item\"><span class=\"ev-tree-label\">Parse</span><span class=\"ev-tree-note\">Layer 1</span></li>",
    ),
  )
  assert_false(flat_fig.contains("<svg"))
  assert_false(flat_fig.contains("ev-tree-ortho"))

  let compact_tree : @ir.TreeBlock = {
    title: "Compiler",
    children: [
      {
        label: "Layer 1",
        note: Some("Validate"),
        children: [{ label: "IR", note: None, children: [], }],
      },
      { label: "Layer 2", note: None, children: [], },
    ],
    span: { line: 20, col: 1, },
  }
  let compact_body = fig_render_tree_body(compact_tree)
  let compact_fig = fig_extract_figure(
    compact_body, "ev-figure ev-tree-figure ev-tree-compact",
  )
  assert_true(
    compact_fig.has_prefix(
      "<figcaption class=\"ev-figure-caption\">Compiler</figcaption><div class=\"ev-svg-scroll\"><svg class=\"ev-tree-svg\"",
    ),
  )
  let laid = @layout.layout_compact_tree({
    label: "Compiler",
    note: None,
    children: [
      {
        label: "Layer 1",
        note: Some("Validate"),
        children: [{ label: "IR", note: None, children: [], }],
      },
      { label: "Layer 2", note: None, children: [], },
    ],
  })
  assert_true(compact_fig.contains("role=\"img\""))
  assert_true(
    compact_fig.contains("aria-labelledby=\"ev-tree-title-1 ev-tree-desc-1\""),
  )
  assert_true(compact_fig.contains("width=\"\{laid.width}\""))
  assert_true(compact_fig.contains("height=\"\{laid.height}\""))
  assert_true(
    compact_fig.contains("viewBox=\"0 0 \{laid.width} \{laid.height}\""),
  )
  assert_true(
    compact_fig.contains("<title id=\"ev-tree-title-1\">Compiler</title>"),
  )
  assert_true(compact_fig.contains("<desc id=\"ev-tree-desc-1\">"))
  assert_false(compact_fig.contains("ev-flat-list"))
  assert_false(compact_fig.contains("ev-tree-ortho"))

  let large_tree : @ir.TreeBlock = {
    title: "Oversized Tree",
    children: [
      {
        label: "A very long node label that exceeds twenty four display units",
        note: Some("Detail note"),
        children: [{ label: "Child", note: None, children: [], }],
      },
    ],
    span: { line: 30, col: 1, },
  }
  let large_body = fig_render_tree_body(large_tree)
  let large_fig = fig_extract_figure(
    large_body, "ev-figure ev-tree-figure ev-tree-large",
  )
  assert_true(
    large_fig.has_prefix(
      "<figcaption class=\"ev-figure-caption\">Oversized Tree</figcaption><ul class=\"ev-tree-ortho\">",
    ),
  )
  assert_true(large_fig.contains("ev-tree-ortho-item"))
  assert_true(large_fig.contains("ev-tree-ortho-node"))
  assert_true(large_fig.contains("Detail note"))
  assert_false(large_fig.contains("<svg"))
  assert_false(large_fig.contains("ev-flat-list"))
}
