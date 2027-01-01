///|
fn doc_frontmatter(
  title~ : String = "Adopt Zero-JS HTML Renderer",
  date~ : String = "2026-12-05",
  status~ : @ir.AdrStatus = @ir.AdrStatus::Accepted,
  affected_components~ : Array[String] = ["compiler", "docs"],
  tags~ : Array[String] = [],
  depends_on~ : Array[String] = [],
  supersedes~ : Array[String] = [],
  extra_fields~ : Array[@ir.ExtraField] = [],
) -> @ir.Frontmatter {
  {
    title,
    date,
    status,
    affected_components,
    tags,
    depends_on,
    supersedes,
    extra_fields,
  }
}

///|
fn doc_with_h1(doc : @ir.DocumentIR, h1 : String?) -> @ir.DocumentIR {
  { ..doc, doc_title_h1: h1, }
}

///|
fn doc_section(
  kind : @ir.SectionKind,
  heading : String,
  blocks : Array[@ir.Block],
) -> @ir.Section {
  { kind, heading, blocks, }
}

///|
fn doc_h3(raw : String) -> @ir.Block {
  @ir.Block::Heading(level=3, text=[@ir.Inline::Text(raw)], raw_text=raw)
}

///|
fn doc_p(text : String) -> @ir.Block {
  @ir.Block::Paragraph([@ir.Inline::Text(text)])
}

///|
fn doc_compare(
  verdict_label : String,
  other_label : String,
  criteria : Array[@ir.CompareCriterion],
  span_line : Int32,
) -> @ir.CompareBlock {
  {
    options: [
      { key: "opt_a", label: verdict_label, },
      { key: "opt_b", label: other_label, },
    ],
    criteria,
    verdict: "opt_a",
    verdict_index: 0,
    span: { line: span_line, col: 1, },
  }
}

///|
fn doc_repeat_char(ch : Char, count : Int32) -> String {
  let buf = StringBuilder(capacity=count)
  for _ in 0..<count {
    buf.write_char(ch)
  }
  buf.to_string()
}

///|
fn doc_extract_header(body : String) -> String raise {
  match extract_between(body, "<header ", "</header>") {
    Some(h) => "<header " + h + "</header>"
    None => fail("missing <header ...>...</header> in rendered body")
  }
}

///|
fn doc_extract_ev_out(body : String) -> String raise {
  let header = doc_extract_header(body)
  match extract_between(header, "<div class=\"ev-out\">", "</header>") {
    Some(s) => s
    None => fail("missing <div class=\"ev-out\"> in header")
  }
}

///|
fn doc_extract_index(body : String) -> String raise {
  match
    extract_between(
      body, "<nav class=\"ev-index\" aria-label=\"Sections\">", "</nav>",
    ) {
    Some(s) => s
    None => fail("missing <nav class=\"ev-index\" aria-label=\"Sections\">")
  }
}

///|
fn doc_extract_main(body : String) -> String raise {
  match extract_between(body, "<main class=\"ev-main\">", "</main>") {
    Some(s) => s
    None => fail("missing <main class=\"ev-main\">")
  }
}

///|
fn doc_assert_no_legacy_chrome(body : String) -> Unit raise {
  let legacy = [
    "<input", "<label", "ev-lens", "ev-kpi", "ev-tldr", "ev-dmap", "ev-quad", "ev-spotlight",
    "ev-rail", "ev-evidence-index", "ev-telemetry", "ev-badge-status", "ev-chip",
    "ev-dep-", "ev-options-summary", "ev-option-no", "ev-compare-ref",
  ]
  for pat in legacy {
    if body.contains(pat) {
      fail("rendered body must not contain removed legacy pattern: " + pat)
    }
  }
}

///|
fn doc_assert_all_internal_links_resolve(body : String) -> Unit raise {
  let ids : Map[String, Bool] = Map([])
  let targets : Array[String] = []
  let len = body.length()
  let mut i : Int32 = 0
  while i < len {
    if body.code_unit_at(i).to_int() == 0x3c {
      let tag_end = find_substr(body, ">", i + 1)
      assert_true(tag_end > i)
      let tag = slice_units(body, i, tag_end + 1)
      if !tag.has_prefix("</") {
        let id_pos = find_substr(tag, " id=\"", 0)
        if id_pos >= 0 {
          let val_start = id_pos + 5
          let val_end = find_substr(tag, "\"", val_start)
          assert_true(val_end > val_start)
          ids[slice_units(tag, val_start, val_end)] = true
        }
        let href_pos = find_substr(tag, " href=\"#", 0)
        if href_pos >= 0 {
          let val_start = href_pos + 8
          let val_end = find_substr(tag, "\"", val_start)
          assert_true(val_end > val_start)
          targets.push(slice_units(tag, val_start, val_end))
        }
      }
      i = tag_end + 1
    } else {
      i += 1
    }
  }
  for target in targets {
    if !ids.contains(target) {
      fail("unresolved internal link fragment: #" + target)
    }
  }
}

///|
fn doc_assert_details_open(body : String, expected_open : Bool) -> Unit raise {
  let mut pos : Int32 = 0
  while true {
    let start = find_substr(body, "<details", pos)
    if start < 0 {
      break
    }
    let tag_end = find_substr(body, ">", start + 8)
    assert_true(tag_end > start)
    let tag = slice_units(body, start, tag_end + 1)
    let has_open = tag.contains(" open>") || tag.contains(" open ")
    assert_eq(has_open, expected_open)
    pos = tag_end + 1
  }
}

///|
test "document header renders all four lifecycle states, notes, and omits note for unknown custom status" {
  let cases : Array[(@ir.AdrStatus, String, String, String?)] = [
    (@ir.AdrStatus::Accepted, "ev-is-accepted", "accepted", Some("Binding")),
    (
      @ir.AdrStatus::Proposed,
      "ev-is-proposed",
      "proposed",
      Some("Not binding yet"),
    ),
    (
      @ir.AdrStatus::Custom("Draft"),
      "ev-is-proposed",
      "Draft",
      Some("Not binding yet"),
    ),
    (
      @ir.AdrStatus::Superseded,
      "ev-is-inactive",
      "superseded",
      Some("Not binding"),
    ),
    (
      @ir.AdrStatus::Withdrawn,
      "ev-is-inactive",
      "withdrawn",
      Some("Not binding"),
    ),
    (
      @ir.AdrStatus::Custom("DEPRECATED"),
      "ev-is-inactive",
      "DEPRECATED",
      Some("Not binding"),
    ),
    (
      @ir.AdrStatus::Custom("rejected"),
      "ev-is-inactive",
      "rejected",
      Some("Not binding"),
    ),
    (@ir.AdrStatus::Custom("experimental"), "ev-is-other", "experimental", None),
  ]

  for entry in cases {
    let (status, header_cls, word, note) = entry
    let doc = minimal_doc(
      frontmatter=doc_frontmatter(status~, affected_components=[
        "compiler", "docs",
      ]),
      sections=[
        doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Body.")]),
      ],
    )
    let html = @render.render_html(doc, @ir.RenderOptions::default())
    assert_no_forbidden_patterns(html)
    let body = body_of(html)
    doc_assert_no_legacy_chrome(body)
    doc_assert_all_internal_links_resolve(body)

    assert_true(body.has_prefix("<div class=\"ev-page\">"))
    assert_true(body.contains("<div class=\"ev-body\">"))
    assert_true(
      body.contains("<nav class=\"ev-index\" aria-label=\"Sections\"><ol>"),
    )
    assert_true(body.contains("<main class=\"ev-main\">"))
    assert_true(body.contains("<header class=\"ev-lineage \{header_cls}\">"))
    assert_true(body.contains("<div class=\"ev-node\">"))

    match note {
      Some(note_text) =>
        assert_true(
          body.contains(
            "<p class=\"ev-state\"><strong class=\"ev-state-word\">\{word}</strong><span class=\"ev-state-note\">\{note_text}</span></p>",
          ),
        )
      None => {
        assert_true(
          body.contains(
            "<p class=\"ev-state\"><strong class=\"ev-state-word\">\{word}</strong></p>",
          ),
        )
        assert_false(body.contains("ev-state-note"))
      }
    }
    assert_true(
      body.contains(
        "<p class=\"ev-record\"><time datetime=\"2026-12-05\">2026-12-05</time><span class=\"ev-components\">compiler, docs</span></p>",
      ),
    )
  }

  // Empty affected_components omits ev-components from ev-record.
  let no_comp_doc = minimal_doc(
    frontmatter=doc_frontmatter(affected_components=[]),
  )
  let no_comp_body = body_of(
    @render.render_html(no_comp_doc, @ir.RenderOptions::default()),
  )
  assert_true(
    no_comp_body.contains(
      "<p class=\"ev-record\"><time datetime=\"2026-12-05\">2026-12-05</time></p>",
    ),
  )
  assert_false(no_comp_body.contains("ev-components"))
}

///|
test "document header assigns ev-title size class across all four title_step thresholds" {
  let t32 = doc_repeat_char('a', 32)
  let t33 = doc_repeat_char('b', 33)
  let t72 = doc_repeat_char('c', 72)
  let t73 = doc_repeat_char('d', 73)
  let t100 = doc_repeat_char('e', 100)
  let t101 = doc_repeat_char('f', 101)
  let t_ja_34 = doc_repeat_char('設', 17)
  let t_ja_102 = doc_repeat_char('計', 51)

  assert_eq(@layout.estimate_text_units(t32), 32)
  assert_eq(@layout.estimate_text_units(t33), 33)
  assert_eq(@layout.estimate_text_units(t72), 72)
  assert_eq(@layout.estimate_text_units(t73), 73)
  assert_eq(@layout.estimate_text_units(t100), 100)
  assert_eq(@layout.estimate_text_units(t101), 101)
  assert_eq(@layout.estimate_text_units(t_ja_34), 34)
  assert_eq(@layout.estimate_text_units(t_ja_102), 102)

  let cases : Array[(String, String)] = [
    (t32, "ev-title-xl"),
    (t33, "ev-title-l"),
    (t72, "ev-title-l"),
    (t73, "ev-title-m"),
    (t100, "ev-title-m"),
    (t101, "ev-title-s"),
    (t_ja_34, "ev-title-l"),
    (t_ja_102, "ev-title-s"),
  ]

  for pair in cases {
    let (title, cls) = pair
    let html = @render.render_html(
      minimal_doc(frontmatter=doc_frontmatter(title~)),
      @ir.RenderOptions::default(),
    )
    assert_no_forbidden_patterns(html)
    let body = body_of(html)
    assert_true(body.contains("<h1 class=\"ev-title \{cls}\">\{title}</h1>"))
  }
}

///|
test "document header renders ev-id only when doc_title_h1 begins with a valid ADR identifier" {
  let present_cases : Array[(String, String)] = [
    ("ADR-000024: Adopt Zero-JS Renderer", "ADR-000024"),
    ("adr 7：日本語タイトル", "adr 7"),
    ("ADR-12", "ADR-12"),
    ("Adr-99. Period delimiter", "Adr-99"),
    ("ADR 0042 Space delimiter", "ADR 0042"),
  ]
  for pair in present_cases {
    let (h1, expected_id) = pair
    let doc = doc_with_h1(
      minimal_doc(frontmatter=doc_frontmatter(date="2026-09-14")),
      Some(h1),
    )
    let html = @render.render_html(doc, @ir.RenderOptions::default())
    assert_no_forbidden_patterns(html)
    let body = body_of(html)
    assert_true(
      body.contains(
        "<p class=\"ev-record\"><span class=\"ev-id\">\{expected_id}</span><time datetime=\"2026-09-14\">2026-09-14</time>",
      ),
    )
  }

  let absent_cases : Array[String?] = [
    None,
    Some("Adopt Zero-JS Renderer"),
    Some("ADR-000024x: Invalid suffix"),
    Some("ADR--000024: Double hyphen"),
  ]
  for h1 in absent_cases {
    let doc = doc_with_h1(minimal_doc(frontmatter=doc_frontmatter()), h1)
    let html = @render.render_html(doc, @ir.RenderOptions::default())
    assert_no_forbidden_patterns(html)
    let body = body_of(html)
    assert_false(body.contains("ev-id"))
    assert_true(
      body.contains("<p class=\"ev-record\"><time datetime=\"2026-12-05\">"),
    )
  }
}

///|
test "document header renders ev-choice for up to the first three ev-compare blocks" {
  let no_cmp_body = body_of(
    @render.render_html(
      minimal_doc(frontmatter=doc_frontmatter()),
      @ir.RenderOptions::default(),
    ),
  )
  assert_false(no_cmp_body.contains("ev-choice"))

  let crit : Array[@ir.CompareCriterion] = [
    {
      name: "Safety",
      ratings: [@ir.CompareRating::High("high"), @ir.CompareRating::Low("low")],
    },
  ]
  let c1 = doc_compare("Single static binary", "Runtime script", crit, 10)
  let c2 = doc_compare("Linear WASM", "WasmGC", crit, 20)
  let c3 = doc_compare("Pure CSS", "Client JS", crit, 30)
  let c4 = doc_compare("Fourth choice omitted", "Other", crit, 40)

  let one_doc = minimal_doc(frontmatter=doc_frontmatter(), compares=[c1], sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [@ir.Block::Compare(c1)]),
  ])
  let one_html = @render.render_html(one_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(one_html)
  let one_body = body_of(one_html)
  doc_assert_all_internal_links_resolve(one_body)
  assert_eq(count_substr(one_body, "<p class=\"ev-choice\">"), 1)
  assert_true(
    one_body.contains(
      "<p class=\"ev-choice\">Recommended: <a href=\"#ev-cmp-1\">Single static binary</a></p>",
    ),
  )

  let four_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    compares=[c1, c2, c3, c4],
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [
        @ir.Block::Compare(c1),
        @ir.Block::Compare(c2),
        @ir.Block::Compare(c3),
        @ir.Block::Compare(c4),
      ]),
    ],
  )
  let four_html = @render.render_html(four_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(four_html)
  let four_body = body_of(four_html)
  doc_assert_all_internal_links_resolve(four_body)
  let header = doc_extract_header(four_body)
  assert_eq(count_substr(header, "<p class=\"ev-choice\">"), 3)
  assert_true(
    header.contains(
      "<p class=\"ev-choice\">Recommended: <a href=\"#ev-cmp-1\">Single static binary</a></p>",
    ),
  )
  assert_true(
    header.contains(
      "<p class=\"ev-choice\">Recommended: <a href=\"#ev-cmp-2\">Linear WASM</a></p>",
    ),
  )
  assert_true(
    header.contains(
      "<p class=\"ev-choice\">Recommended: <a href=\"#ev-cmp-3\">Pure CSS</a></p>",
    ),
  )
  assert_false(header.contains("#ev-cmp-4"))
  assert_false(header.contains("Fourth choice omitted"))
}

///|
test "document header ev-in omits when empty, lists up to 6 ids, and collapses 7+ ids into ev-meta-more" {
  let empty_body = body_of(
    @render.render_html(
      minimal_doc(frontmatter=doc_frontmatter(supersedes=[], depends_on=[])),
      @ir.RenderOptions::default(),
    ),
  )
  assert_false(empty_body.contains("\"ev-in\""))

  // 1 supersedes and 6 depends_on: both rendered directly without ev-meta-more.
  let six_doc = minimal_doc(
    frontmatter=doc_frontmatter(supersedes=["000007"], depends_on=[
      "000001", "000002", "000003", "000004", "000005", "000006",
    ]),
  )
  let six_html = @render.render_html(six_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(six_html)
  let six_body = body_of(six_html)
  doc_assert_all_internal_links_resolve(six_body)
  let six_header = doc_extract_header(six_body)
  assert_true(six_header.contains("<div class=\"ev-in\">"))
  assert_false(six_header.contains("ev-meta-more"))
  assert_true(
    six_header.contains(
      "<div class=\"ev-edge ev-edge-supersedes\"><p class=\"ev-edge-label\">Supersedes</p><ul class=\"ev-edge-list\"><li><a class=\"ev-edge-id\" href=\"#ev-ref-000007\">000007</a></li></ul></div>",
    ),
  )
  assert_true(
    six_header.contains(
      "<div class=\"ev-edge ev-edge-depends\"><p class=\"ev-edge-label\">Depends on</p><ul class=\"ev-edge-list\"><li><a class=\"ev-edge-id\" href=\"#ev-ref-000001\">000001</a></li>",
    ),
  )
  assert_true(
    six_header.contains(
      "<li><a class=\"ev-edge-id\" href=\"#ev-ref-000006\">000006</a></li></ul></div>",
    ),
  )
  let sup_pos = find_substr(six_header, "ev-edge-supersedes", 0)
  let dep_pos = find_substr(six_header, "ev-edge-depends", 0)
  assert_true(sup_pos > 0 && dep_pos > sup_pos)

  // 7 depends_on ids: collapsed into details.ev-meta-more without repeating label inside.
  let seven_doc = minimal_doc(
    frontmatter=doc_frontmatter(
      supersedes=[
        "000011", "000012", "000013", "000014", "000015", "000016", "000017",
      ],
      depends_on=[
        "000001", "000002", "000003", "000004", "000005", "000006", "000007",
      ],
    ),
  )
  let seven_html = @render.render_html(seven_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(seven_html)
  let seven_body = body_of(seven_html)
  doc_assert_all_internal_links_resolve(seven_body)
  doc_assert_details_open(seven_body, false)
  let seven_header = doc_extract_header(seven_body)
  assert_true(
    seven_header.contains(
      "<div class=\"ev-edge ev-edge-supersedes\"><details class=\"ev-meta-more\"><summary class=\"ev-edge-label\">Supersedes (7)</summary><ul class=\"ev-edge-list\"><li><a class=\"ev-edge-id\" href=\"#ev-ref-000011\">000011</a></li>",
    ),
  )
  assert_true(
    seven_header.contains(
      "<div class=\"ev-edge ev-edge-depends\"><details class=\"ev-meta-more\"><summary class=\"ev-edge-label\">Depends on (7)</summary><ul class=\"ev-edge-list\"><li><a class=\"ev-edge-id\" href=\"#ev-ref-000001\">000001</a></li>",
    ),
  )
  assert_false(seven_header.contains("<p class=\"ev-edge-label\">"))

  // expand_all sets open on ev-meta-more.
  let expanded_html = @render.render_html(seven_doc, { expand_all: true, })
  assert_no_forbidden_patterns(expanded_html)
  let expanded_body = body_of(expanded_html)
  doc_assert_details_open(expanded_body, true)
  let expanded_header = doc_extract_header(expanded_body)
  assert_eq(
    count_substr(expanded_header, "<details class=\"ev-meta-more\" open>"),
    2,
  )
}

///|
test "document header ev-out reports empty unknowns, 1-3 items, 4+ items with N more, and unlocated spans" {
  // Zero unknowns, zero revisit, zero weak -> ev-open-none only.
  let clear_html = @render.render_html(
    minimal_doc(frontmatter=doc_frontmatter()),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(clear_html)
  let clear_out = doc_extract_ev_out(body_of(clear_html))
  assert_false(clear_out.contains("ev-open-revisit"))
  assert_false(clear_out.contains("ev-open-weak"))
  assert_true(
    clear_out.contains(
      "<div class=\"ev-open ev-open-unknowns ev-open-none\"><p class=\"ev-open-title\"><span>No unknowns recorded</span></p></div>",
    ),
  )

  // 1-3 items located in Consequences: revisit under H3, 3 unknowns in list, no "N more".
  let three_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    revisit_thresholds=[doc_p("Revisit when bundle exceeds 200KB")],
    unknown_items=["Unknown alpha", "Unknown beta", "Unknown gamma"],
    sections=[
      doc_section(@ir.SectionKind::Consequences, "Consequences", [
        doc_h3("Unknowns"),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Unknown alpha")]),
          @ir.ListItem::simple([@ir.Inline::Text("Unknown beta")]),
          @ir.ListItem::simple([@ir.Inline::Text("Unknown gamma")]),
        ]),
        doc_h3("Revisit Threshold"),
        doc_p("Revisit when bundle exceeds 200KB"),
      ]),
    ],
  )
  let three_html = @render.render_html(three_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(three_html)
  let three_body = body_of(three_html)
  doc_assert_all_internal_links_resolve(three_body)
  let three_out = doc_extract_ev_out(three_body)
  assert_true(
    three_out.contains(
      "<div class=\"ev-open ev-open-revisit\"><p class=\"ev-open-title\"><span>Revisit if</span></p><ul class=\"ev-open-list\"><li><a class=\"ev-open-link\" href=\"#ev-s1-h2\"><span class=\"ev-open-text\">Revisit when bundle exceeds 200KB</span></a></li></ul></div>",
    ),
  )
  assert_true(
    three_out.contains(
      "<div class=\"ev-open ev-open-unknowns\"><p class=\"ev-open-title\"><span>Unknowns</span><span class=\"ev-open-count\">3</span></p><ul class=\"ev-open-list\">",
    ),
  )
  assert_true(
    three_out.contains(
      "<li><a class=\"ev-open-link\" href=\"#ev-s1-b2-i1\"><span class=\"ev-open-text\">Unknown alpha</span></a></li>",
    ),
  )
  assert_true(
    three_out.contains(
      "<li><a class=\"ev-open-link\" href=\"#ev-s1-b2-i2\"><span class=\"ev-open-text\">Unknown beta</span></a></li>",
    ),
  )
  assert_true(
    three_out.contains(
      "<li><a class=\"ev-open-link\" href=\"#ev-s1-b2-i3\"><span class=\"ev-open-text\">Unknown gamma</span></a></li>",
    ),
  )
  assert_false(three_out.contains("ev-open-more"))
  assert_true(
    find_substr(three_out, "ev-open-revisit", 0) <
    find_substr(three_out, "ev-open-unknowns", 0),
  )

  // 5 unknown items + 4 revisit items -> first 3 shown, then "N more" linking to 4th item.
  let many_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    revisit_thresholds=[
      @ir.Block::BulletList([
        @ir.ListItem::simple([@ir.Inline::Text("Gate one")]),
        @ir.ListItem::simple([@ir.Inline::Text("Gate two")]),
        @ir.ListItem::simple([@ir.Inline::Text("Gate three")]),
        @ir.ListItem::simple([@ir.Inline::Text("Gate four")]),
      ]),
    ],
    unknown_items=["U1", "U2", "U3", "U4 hidden", "U5 hidden"],
    sections=[
      doc_section(@ir.SectionKind::Consequences, "Consequences", [
        doc_h3("Unknowns"),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("U1")]),
          @ir.ListItem::simple([@ir.Inline::Text("U2")]),
          @ir.ListItem::simple([@ir.Inline::Text("U3")]),
          @ir.ListItem::simple([@ir.Inline::Text("U4 hidden")]),
          @ir.ListItem::simple([@ir.Inline::Text("U5 hidden")]),
        ]),
        doc_h3("Revisit Threshold"),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Gate one")]),
          @ir.ListItem::simple([@ir.Inline::Text("Gate two")]),
          @ir.ListItem::simple([@ir.Inline::Text("Gate three")]),
          @ir.ListItem::simple([@ir.Inline::Text("Gate four")]),
        ]),
      ]),
    ],
  )
  let many_html = @render.render_html(many_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(many_html)
  let many_body = body_of(many_html)
  doc_assert_all_internal_links_resolve(many_body)
  let many_out = doc_extract_ev_out(many_body)
  assert_true(many_out.contains("<span class=\"ev-open-count\">5</span>"))
  assert_true(
    many_out.contains(
      "<li><a class=\"ev-open-link ev-open-more\" href=\"#ev-s1-b2-i4\">2 more</a></li>",
    ),
  )
  assert_false(many_out.contains("U4 hidden"))
  assert_false(many_out.contains("U5 hidden"))
  assert_true(
    many_out.contains(
      "<li><a class=\"ev-open-link ev-open-more\" href=\"#ev-s1-b4-i4\">1 more</a></li>",
    ),
  )
  assert_false(many_out.contains("Gate four"))

  // Unlocated text (absent from Consequences/Context/Evidence) renders as <span class="ev-open-link">.
  // Paragraph before any H3 in Consequences links to section anchor #ev-s2.
  let span_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    revisit_thresholds=[doc_p("Unlocated revisit gate")],
    unknown_items=["Only in decision body", "Top-level consequence note"],
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [
        doc_p("Only in decision body"),
      ]),
      doc_section(@ir.SectionKind::Consequences, "Consequences", [
        doc_p("Top-level consequence note"),
      ]),
    ],
  )
  let span_html = @render.render_html(span_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(span_html)
  let span_body = body_of(span_html)
  doc_assert_all_internal_links_resolve(span_body)
  let span_out = doc_extract_ev_out(span_body)
  assert_true(
    span_out.contains(
      "<li><span class=\"ev-open-link\"><span class=\"ev-open-text\">Unlocated revisit gate</span></span></li>",
    ),
  )
  assert_true(
    span_out.contains(
      "<li><span class=\"ev-open-link\"><span class=\"ev-open-text\">Only in decision body</span></span></li>",
    ),
  )
  assert_true(
    span_out.contains(
      "<li><a class=\"ev-open-link\" href=\"#ev-s2\"><span class=\"ev-open-text\">Top-level consequence note</span></a></li>",
    ),
  )
}

///|
test "document header ev-out shows references as bare ids and leaves other brackets alone" {
  let body = body_of(
    @render.render_html(
      minimal_doc(unknown_items=[
        "See [[000003]] and [[000006]]", "Open [[ and [[a b]] and [[]] and [[x]",
      ]),
      @ir.RenderOptions::default(),
    ),
  )
  assert_true(
    body.contains("<span class=\"ev-open-text\">See 000003 and 000006</span>"),
  )
  assert_true(
    body.contains(
      "<span class=\"ev-open-text\">Open [[ and [[a b]] and [[]] and [[x]</span>",
    ),
  )
}

///|
test "document header ev-out renders singular and plural unknown-cell rows, weak ratings, and no-tradeoffs groups" {
  let cmp_clean = doc_compare(
    "Option A",
    "Option B",
    [
      {
        name: "Safety",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Mid("mid"),
        ],
      },
    ],
    10,
  )
  let cmp_one_q = doc_compare(
    "Option C",
    "Option D",
    [
      {
        name: "Portability",
        ratings: [@ir.CompareRating::Unknown, @ir.CompareRating::Mid("mid")],
      },
    ],
    20,
  )

  // Singular ? cell row links to the first compare containing a ? cell (#ev-cmp-2).
  // A weak_cell with reason "unknown_rating" alone does NOT produce ev-open-weak.
  let singular_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    compares=[cmp_clean, cmp_one_q],
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [
        @ir.Block::Compare(cmp_clean),
        @ir.Block::Compare(cmp_one_q),
      ]),
    ],
    audit={
      weak_cells: [
        {
          compare_index: 1,
          criterion_index: 0,
          criterion_name: "Portability",
          verdict_rating: @ir.CompareRating::Unknown,
          reason: "unknown_rating",
        },
      ],
      uncritical_verdicts: [],
      unknown_cell_count: 1,
      has_cons_tradeoffs: true,
    },
  )
  let singular_html = @render.render_html(
    singular_doc,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(singular_html)
  let singular_body = body_of(singular_html)
  doc_assert_all_internal_links_resolve(singular_body)
  let singular_out = doc_extract_ev_out(singular_body)
  assert_false(singular_out.contains("ev-open-weak"))
  assert_true(
    singular_out.contains(
      "<div class=\"ev-open ev-open-unknowns\"><p class=\"ev-open-title\"><span>Unknowns</span><span class=\"ev-open-count\">1</span></p><ul class=\"ev-open-list\"><li><a class=\"ev-open-link\" href=\"#ev-cmp-2\"><span class=\"ev-open-text\">1 cell rated ? in the comparison</span></a></li></ul></div>",
    ),
  )

  // Plural ? cell row + 4 text items + 2 non-unknown weak ratings + revisit:
  // total unknown count = 4 + 2 = 6; ? row comes after 3 text items and before "1 more".
  let cmp_two_q = doc_compare(
    "Static",
    "Dynamic",
    [
      {
        name: "Cost",
        ratings: [
          @ir.CompareRating::Low("low"),
          @ir.CompareRating::High("high"),
        ],
      },
      {
        name: "Speed",
        ratings: [@ir.CompareRating::Mid("中"), @ir.CompareRating::High("高")],
      },
      {
        name: "Future",
        ratings: [@ir.CompareRating::Unknown, @ir.CompareRating::Unknown],
      },
    ],
    30,
  )
  let plural_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    compares=[cmp_two_q],
    revisit_thresholds=[doc_p("Revisit if latency regresses")],
    unknown_items=["Unk1", "Unk2", "Unk3", "Unk4 extra"],
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [
        @ir.Block::Compare(cmp_two_q),
      ]),
      doc_section(@ir.SectionKind::Consequences, "Consequences", [
        doc_h3("Unknowns"),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Unk1")]),
          @ir.ListItem::simple([@ir.Inline::Text("Unk2")]),
          @ir.ListItem::simple([@ir.Inline::Text("Unk3")]),
          @ir.ListItem::simple([@ir.Inline::Text("Unk4 extra")]),
        ]),
        doc_h3("Revisit Threshold"),
        doc_p("Revisit if latency regresses"),
      ]),
    ],
    audit={
      weak_cells: [
        {
          compare_index: 0,
          criterion_index: 0,
          criterion_name: "Cost",
          verdict_rating: @ir.CompareRating::Low("low"),
          reason: "low_rating",
        },
        {
          compare_index: 0,
          criterion_index: 1,
          criterion_name: "Speed",
          verdict_rating: @ir.CompareRating::Mid("中"),
          reason: "lower_than_alternative",
        },
        {
          compare_index: 0,
          criterion_index: 2,
          criterion_name: "Future",
          verdict_rating: @ir.CompareRating::Unknown,
          reason: "unknown_rating",
        },
      ],
      uncritical_verdicts: [],
      unknown_cell_count: 2,
      has_cons_tradeoffs: true,
    },
  )
  let plural_html = @render.render_html(
    plural_doc,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(plural_html)
  let plural_body = body_of(plural_html)
  doc_assert_all_internal_links_resolve(plural_body)
  let plural_out = doc_extract_ev_out(plural_body)

  // Group order: revisit < weak < unknowns.
  let pos_rev = find_substr(plural_out, "ev-open-revisit", 0)
  let pos_weak = find_substr(plural_out, "ev-open-weak", 0)
  let pos_unk = find_substr(plural_out, "ev-open-unknowns", 0)
  assert_true(pos_rev >= 0 && pos_weak > pos_rev && pos_unk > pos_weak)

  // Weak ratings excludes unknown_rating -> count 2.
  assert_true(
    plural_out.contains(
      "<div class=\"ev-open ev-open-weak\"><p class=\"ev-open-title\"><span>Weak ratings</span><span class=\"ev-open-count\">2</span></p><ul class=\"ev-open-list\"><li><a class=\"ev-open-link\" href=\"#ev-cmp-1\"><span class=\"ev-open-text\">Cost: low</span></a></li><li><a class=\"ev-open-link\" href=\"#ev-cmp-1\"><span class=\"ev-open-text\">Speed: 中</span></a></li></ul></div>",
    ),
  )

  // Unknowns count = 4 + 2 = 6; order: Unk1 < Unk2 < Unk3 < ? row < "1 more".
  assert_true(
    plural_out.contains(
      "<p class=\"ev-open-title\"><span>Unknowns</span><span class=\"ev-open-count\">6</span></p>",
    ),
  )
  let p_u3 = find_substr(plural_out, "Unk3", pos_unk)
  let p_qrow = find_substr(
    plural_out, "<li><a class=\"ev-open-link\" href=\"#ev-cmp-1\"><span class=\"ev-open-text\">2 cells rated ? in the comparison</span></a></li>",
    pos_unk,
  )
  let p_more = find_substr(
    plural_out, "<li><a class=\"ev-open-link ev-open-more\" href=\"#ev-s2-b2-i4\">1 more</a></li>",
    pos_unk,
  )
  assert_true(p_u3 > pos_unk && p_qrow > p_u3 && p_more > p_qrow)
  assert_false(plural_out.contains("Unk4 extra"))

  // No-tradeoffs group when uncritical_verdicts is non-empty and weak_cells is empty.
  let uncrit_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    compares=[cmp_clean],
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [
        @ir.Block::Compare(cmp_clean),
      ]),
    ],
    audit={
      weak_cells: [],
      uncritical_verdicts: [
        { compare_index: 0, verdict_key: "opt_a", verdict_label: "Option A", },
      ],
      unknown_cell_count: 0,
      has_cons_tradeoffs: false,
    },
  )
  let uncrit_html = @render.render_html(
    uncrit_doc,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(uncrit_html)
  let uncrit_body = body_of(uncrit_html)
  doc_assert_all_internal_links_resolve(uncrit_body)
  let uncrit_out = doc_extract_ev_out(uncrit_body)
  assert_true(
    uncrit_out.contains(
      "<div class=\"ev-open ev-open-weak\"><p class=\"ev-open-title\"><span>No tradeoffs recorded</span></p><ul class=\"ev-open-list\"><li><a class=\"ev-open-link\" href=\"#ev-cmp-1\"><span class=\"ev-open-text\">Every criterion rates the recommended option highest</span></a></li></ul></div>",
    ),
  )

  // Both weak cell (compare 0) and uncritical verdict (compare 1): weak item first, sentence last.
  let cmp_low = doc_compare(
    "Compact",
    "Verbose",
    [
      {
        name: "Cost",
        ratings: [
          @ir.CompareRating::Low("low"),
          @ir.CompareRating::High("high"),
        ],
      },
    ],
    40,
  )
  let both_doc = minimal_doc(
    frontmatter=doc_frontmatter(),
    compares=[cmp_low, cmp_clean],
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [
        @ir.Block::Compare(cmp_low),
        @ir.Block::Compare(cmp_clean),
      ]),
    ],
    audit={
      weak_cells: [
        {
          compare_index: 0,
          criterion_index: 0,
          criterion_name: "Cost",
          verdict_rating: @ir.CompareRating::Low("low"),
          reason: "low_rating",
        },
      ],
      uncritical_verdicts: [
        { compare_index: 1, verdict_key: "opt_a", verdict_label: "Option A", },
      ],
      unknown_cell_count: 0,
      has_cons_tradeoffs: false,
    },
  )
  let both_html = @render.render_html(both_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(both_html)
  let both_body = body_of(both_html)
  doc_assert_all_internal_links_resolve(both_body)
  let both_out = doc_extract_ev_out(both_body)
  let pos_wtitle = find_substr(both_out, "<span>Weak ratings</span>", 0)
  let pos_witem = find_substr(
    both_out, "<li><a class=\"ev-open-link\" href=\"#ev-cmp-1\"><span class=\"ev-open-text\">Cost: low</span></a></li>",
    0,
  )
  let pos_uncrit = find_substr(
    both_out, "<li><a class=\"ev-open-link\" href=\"#ev-cmp-2\"><span class=\"ev-open-text\">Every criterion rates the recommended option highest</span></a></li>",
    0,
  )
  assert_true(
    pos_wtitle >= 0 && pos_witem > pos_wtitle && pos_uncrit > pos_witem,
  )
}

///|
test "document index lists sections in display order, clause details counts and wording, and omits details for Consequences" {
  let doc = minimal_doc(frontmatter=doc_frontmatter(depends_on=["000001"]), sections=[
    doc_section(@ir.SectionKind::Context, "Context", [
      doc_h3("Background"),
      doc_p("Context A."),
      doc_h3("Constraints"),
      doc_p("Context B."),
    ]),
    doc_section(@ir.SectionKind::Decision, "Decision", [
      doc_h3("1. Core Format"),
      doc_p("Format detail."),
      doc_h3("2. Security Policy"),
      doc_p("Policy detail."),
      doc_h3("3. Output Layout"),
      doc_p("Layout detail."),
    ]),
    doc_section(@ir.SectionKind::Consequences, "Consequences", [
      doc_h3("Pros"),
      doc_p("Simple."),
      doc_h3("Cons"),
      doc_p("Static."),
      doc_h3("Risks"),
      doc_p("Limited."),
    ]),
    doc_section(@ir.SectionKind::Evidence, "Evidence", [
      doc_h3("Benchmarks"),
      doc_p("Fast."),
    ]),
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_all_internal_links_resolve(body)
  doc_assert_details_open(body, false)

  let idx = doc_extract_index(body)
  let p_dec = find_substr(
    idx, "<a class=\"ev-index-link\" href=\"#ev-s2\">Decision</a>", 0,
  )
  let p_con = find_substr(
    idx, "<a class=\"ev-index-link\" href=\"#ev-s3\">Consequences</a>", 0,
  )
  let p_ctx = find_substr(
    idx, "<a class=\"ev-index-link\" href=\"#ev-s1\">Context</a>", 0,
  )
  let p_evi = find_substr(
    idx, "<a class=\"ev-index-link\" href=\"#ev-s4\">Evidence</a>", 0,
  )
  let p_rel = find_substr(
    idx, "<a class=\"ev-index-link\" href=\"#ev-related\">Related ADRs</a>", 0,
  )
  assert_true(
    p_dec >= 0 &&
    p_con > p_dec &&
    p_ctx > p_con &&
    p_evi > p_ctx &&
    p_rel > p_evi,
  )

  // Decision gets "3 clauses"; Context gets "2 subsections"; Consequences and 1-H3 Evidence get none.
  assert_eq(count_substr(idx, "<details class=\"ev-index-more\">"), 2)
  assert_true(
    idx.contains(
      "<details class=\"ev-index-more\"><summary>3 clauses</summary><ol><li><a href=\"#ev-s2-h1\">1. Core Format</a></li><li><a href=\"#ev-s2-h2\">2. Security Policy</a></li><li><a href=\"#ev-s2-h3\">3. Output Layout</a></li></ol></details>",
    ),
  )
  assert_true(
    idx.contains(
      "<details class=\"ev-index-more\"><summary>2 subsections</summary><ol><li><a href=\"#ev-s1-h1\">Background</a></li><li><a href=\"#ev-s1-h2\">Constraints</a></li></ol></details>",
    ),
  )
  assert_false(idx.contains("#ev-s3-h1"))
  assert_false(idx.contains("#ev-s4-h1"))

  // expand_all adds open to every ev-index-more details element.
  let exp_body = body_of(@render.render_html(doc, { expand_all: true, }))
  doc_assert_details_open(exp_body, true)
  let exp_idx = doc_extract_index(exp_body)
  assert_eq(count_substr(exp_idx, "<details class=\"ev-index-more\" open>"), 2)
}

///|
test "document orders sections for accepted and superseded statuses and promotes Other when Decision is absent" {
  let sections : Array[@ir.Section] = [
    doc_section(@ir.SectionKind::Status, "Status", [
      doc_p("Substantive status explanation."),
    ]),
    doc_section(@ir.SectionKind::Context, "Context", [doc_p("Ctx.")]),
    doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
    doc_section(@ir.SectionKind::Alternatives, "Alternatives", [doc_p("Alt.")]),
    doc_section(@ir.SectionKind::Consequences, "Consequences", [doc_p("Con.")]),
    doc_section(@ir.SectionKind::Evidence, "Evidence", [doc_p("Evi.")]),
    doc_section(@ir.SectionKind::Other("Migration"), "Migration", [
      doc_p("Mig."),
    ]),
    doc_section(@ir.SectionKind::Related, "Related ADRs", [doc_p("Rel.")]),
  ]

  // Accepted: Decision, Alternatives, Consequences, Context, Evidence, Other, Status, Related.
  let acc_html = @render.render_html(
    minimal_doc(
      frontmatter=doc_frontmatter(status=@ir.AdrStatus::Accepted),
      sections~,
    ),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(acc_html)
  let acc_body = body_of(acc_html)
  doc_assert_all_internal_links_resolve(acc_body)
  let acc_main = doc_extract_main(acc_body)
  let acc_markers = [
    "<section class=\"ev-section ev-section-decision\"><h2 class=\"ev-section-title\" id=\"ev-s3\">Decision</h2>",
    "<section class=\"ev-section ev-section-alternatives\"><h2 class=\"ev-section-title\" id=\"ev-s4\">Alternatives</h2>",
    "<section class=\"ev-section ev-section-consequences\"><h2 class=\"ev-section-title\" id=\"ev-s5\">Consequences</h2>",
    "<section class=\"ev-section ev-section-context\"><h2 class=\"ev-section-title\" id=\"ev-s2\">Context</h2>",
    "<section class=\"ev-section ev-section-evidence\"><h2 class=\"ev-section-title\" id=\"ev-s6\">Evidence</h2>",
    "<section class=\"ev-section ev-section-other\"><h2 class=\"ev-section-title\" id=\"ev-s7\">Migration</h2>",
    "<section class=\"ev-section ev-section-status\"><h2 class=\"ev-section-title\" id=\"ev-s1\">Status</h2>",
    "<section class=\"ev-section ev-section-related\"><h2 class=\"ev-section-title\" id=\"ev-s8\">Related ADRs</h2>",
  ]
  let mut cursor : Int32 = -1
  for m in acc_markers {
    let pos = find_substr(acc_main, m, 0)
    assert_true(pos > cursor)
    cursor = pos
  }

  // Superseded (Inactive): Status moves first before Decision.
  let sup_html = @render.render_html(
    minimal_doc(
      frontmatter=doc_frontmatter(status=@ir.AdrStatus::Superseded),
      sections~,
    ),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(sup_html)
  let sup_body = body_of(sup_html)
  doc_assert_all_internal_links_resolve(sup_body)
  let sup_main = doc_extract_main(sup_body)
  let sup_markers = [
    "<section class=\"ev-section ev-section-status\"><h2 class=\"ev-section-title\" id=\"ev-s1\">Status</h2>",
    "<section class=\"ev-section ev-section-decision\"><h2 class=\"ev-section-title\" id=\"ev-s3\">Decision</h2>",
    "<section class=\"ev-section ev-section-alternatives\"><h2 class=\"ev-section-title\" id=\"ev-s4\">Alternatives</h2>",
    "<section class=\"ev-section ev-section-consequences\"><h2 class=\"ev-section-title\" id=\"ev-s5\">Consequences</h2>",
    "<section class=\"ev-section ev-section-context\"><h2 class=\"ev-section-title\" id=\"ev-s2\">Context</h2>",
    "<section class=\"ev-section ev-section-evidence\"><h2 class=\"ev-section-title\" id=\"ev-s6\">Evidence</h2>",
    "<section class=\"ev-section ev-section-other\"><h2 class=\"ev-section-title\" id=\"ev-s7\">Migration</h2>",
    "<section class=\"ev-section ev-section-related\"><h2 class=\"ev-section-title\" id=\"ev-s8\">Related ADRs</h2>",
  ]
  cursor = -1
  for m in sup_markers {
    let pos = find_substr(sup_main, m, 0)
    assert_true(pos > cursor)
    cursor = pos
  }

  // No Decision section: Other comes first (after Status when Inactive).
  let no_dec_sections : Array[@ir.Section] = [
    doc_section(@ir.SectionKind::Status, "Status", [doc_p("Status details.")]),
    doc_section(@ir.SectionKind::Context, "Context", [doc_p("Ctx.")]),
    doc_section(@ir.SectionKind::Other("Summary"), "Summary", [doc_p("Sum.")]),
  ]
  let no_dec_acc_main = doc_extract_main(
    body_of(
      @render.render_html(
        minimal_doc(
          frontmatter=doc_frontmatter(status=@ir.AdrStatus::Accepted),
          sections=no_dec_sections,
        ),
        @ir.RenderOptions::default(),
      ),
    ),
  )
  assert_true(
    find_substr(no_dec_acc_main, "id=\"ev-s3\"", 0) <
    find_substr(no_dec_acc_main, "id=\"ev-s2\"", 0),
  )
  assert_true(
    find_substr(no_dec_acc_main, "id=\"ev-s2\"", 0) <
    find_substr(no_dec_acc_main, "id=\"ev-s1\"", 0),
  )

  let no_dec_sup_main = doc_extract_main(
    body_of(
      @render.render_html(
        minimal_doc(
          frontmatter=doc_frontmatter(status=@ir.AdrStatus::Superseded),
          sections=no_dec_sections,
        ),
        @ir.RenderOptions::default(),
      ),
    ),
  )
  assert_true(
    find_substr(no_dec_sup_main, "id=\"ev-s1\"", 0) <
    find_substr(no_dec_sup_main, "id=\"ev-s3\"", 0),
  )
  assert_true(
    find_substr(no_dec_sup_main, "id=\"ev-s3\"", 0) <
    find_substr(no_dec_sup_main, "id=\"ev-s2\"", 0),
  )
}

///|
test "document omits echo-only Status and Date sections while preserving section_index numbering" {
  let echo_doc = minimal_doc(
    frontmatter=doc_frontmatter(
      status=@ir.AdrStatus::Accepted,
      date="2026-12-05",
    ),
    sections=[
      doc_section(@ir.SectionKind::Status, "Status", [doc_p("  ACCEPTED  ")]),
      doc_section(@ir.SectionKind::Other("Date"), "Date", [doc_p("2026-12-05")]),
      doc_section(@ir.SectionKind::Decision, "Decision", [
        doc_p("Actual decision content."),
      ]),
      doc_section(@ir.SectionKind::Context, "Context", [
        doc_p("Background context."),
      ]),
    ],
  )
  let echo_html = @render.render_html(echo_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(echo_html)
  let echo_body = body_of(echo_html)
  doc_assert_all_internal_links_resolve(echo_body)
  let echo_main = doc_extract_main(echo_body)
  let echo_idx = doc_extract_index(echo_body)

  assert_false(echo_main.contains("ev-section-status"))
  assert_false(echo_main.contains("ev-section-other"))
  assert_false(echo_body.contains("ev-s1"))
  assert_false(echo_body.contains("ev-s2"))
  assert_true(
    echo_main.contains(
      "<section class=\"ev-section ev-section-decision\"><h2 class=\"ev-section-title\" id=\"ev-s3\">Decision</h2>",
    ),
  )
  assert_true(
    echo_main.contains(
      "<section class=\"ev-section ev-section-context\"><h2 class=\"ev-section-title\" id=\"ev-s4\">Context</h2>",
    ),
  )
  assert_true(
    echo_idx.contains("<a class=\"ev-index-link\" href=\"#ev-s3\">Decision</a>"),
  )
  assert_true(
    echo_idx.contains("<a class=\"ev-index-link\" href=\"#ev-s4\">Context</a>"),
  )

  // Non-echo Status and Date sections are kept.
  let kept_doc = minimal_doc(
    frontmatter=doc_frontmatter(
      status=@ir.AdrStatus::Accepted,
      date="2026-12-05",
    ),
    sections=[
      doc_section(@ir.SectionKind::Status, "Status", [
        doc_p("Accepted after security review."),
      ]),
      doc_section(@ir.SectionKind::Other("Date"), "Date", [
        doc_p("2026-12-05 (amended 2026-12-10)"),
      ]),
      doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
    ],
  )
  let kept_main = doc_extract_main(
    body_of(@render.render_html(kept_doc, @ir.RenderOptions::default())),
  )
  assert_true(kept_main.contains("ev-section-status"))
  assert_true(kept_main.contains("Accepted after security review."))
  assert_true(kept_main.contains("ev-section-other"))
  assert_true(kept_main.contains("2026-12-05 (amended 2026-12-10)"))
}

///|
test "document renders every authored block exactly once across all section kinds" {
  let cmp = doc_compare(
    "MARK_CMP_VERDICT",
    "MARK_CMP_OTHER",
    [
      {
        name: "MARK_CMP_CRIT",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Low("low"),
        ],
      },
    ],
    50,
  )
  let doc = minimal_doc(
    frontmatter=doc_frontmatter(depends_on=["000003"]),
    compares=[cmp],
    sections=[
      doc_section(@ir.SectionKind::Status, "Status", [doc_p("MARK_STATUS_NOTE")]),
      doc_section(@ir.SectionKind::Context, "Context", [
        doc_p("MARK_CTX_PARA"),
        @ir.Block::CodeBlock(lang="bash", code="echo MARK_CTX_CODE"),
      ]),
      doc_section(@ir.SectionKind::Decision, "Decision", [
        doc_p("MARK_DEC_LEDE"),
        doc_h3("1. Core"),
        doc_p("MARK_DEC_CORE_BODY"),
        @ir.Block::Compare(cmp),
        doc_h3("Alternatives Considered"),
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Promoted Alt (Rejected):")]),
            @ir.Inline::Text(" MARK_PROMOTED_ALT"),
          ]),
        ]),
        doc_h3("2. Rollout"),
        doc_p("MARK_DEC_ROLLOUT"),
      ]),
      doc_section(@ir.SectionKind::Alternatives, "Alternatives", [
        doc_p("MARK_ALT_INTRO"),
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Direct Alt (Adopted):")]),
            @ir.Inline::Text(" MARK_DIRECT_ALT"),
          ]),
        ]),
      ]),
      doc_section(@ir.SectionKind::Consequences, "Consequences", [
        doc_p("MARK_CONSEQ_INTRO"),
        doc_h3("Pros"),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("MARK_CONSEQ_PRO")]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Risks:")]),
            @ir.Inline::Text(" MARK_CONSEQ_MOVED_RISK"),
          ]),
        ]),
        doc_h3("Unclassified"),
        doc_p("MARK_CONSEQ_UNCLASS"),
      ]),
      doc_section(@ir.SectionKind::Evidence, "Evidence", [
        @ir.Block::Table(headers=[[@ir.Inline::Text("Metric")]], rows=[
          [[@ir.Inline::Text("MARK_EVID_CELL")]],
        ]),
      ]),
      doc_section(@ir.SectionKind::Other("Appendix"), "Appendix", [
        doc_p("MARK_OTHER_PARA"),
      ]),
      doc_section(@ir.SectionKind::Related, "Related ADRs", [
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::AdrRef("000003"),
            @ir.Inline::Text(": MARK_REL_DESC"),
          ]),
          @ir.ListItem::simple([@ir.Inline::Text("MARK_REL_LEFTOVER")]),
        ]),
        doc_p("MARK_REL_AFTER"),
      ]),
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_no_legacy_chrome(body)
  doc_assert_all_internal_links_resolve(body)

  let markers = [
    "MARK_STATUS_NOTE", "MARK_CTX_PARA", "MARK_CTX_CODE", "MARK_DEC_LEDE", "MARK_DEC_CORE_BODY",
    "MARK_CMP_CRIT", "MARK_CMP_OTHER", "MARK_PROMOTED_ALT", "MARK_DEC_ROLLOUT", "MARK_ALT_INTRO",
    "MARK_DIRECT_ALT", "MARK_CONSEQ_INTRO", "MARK_CONSEQ_PRO", "MARK_CONSEQ_MOVED_RISK",
    "MARK_CONSEQ_UNCLASS", "MARK_EVID_CELL", "MARK_OTHER_PARA", "MARK_REL_DESC",
    "MARK_REL_LEFTOVER", "MARK_REL_AFTER",
  ]
  for marker in markers {
    assert_eq(count_substr(body, marker), 1)
  }
  let main_html = doc_extract_main(body)
  assert_eq(count_substr(main_html, "<table class=\"ev-compare-table\">"), 1)
}

///|
test "document promotes alternatives H3 inside Decision to its own section and excludes it from clauses" {
  let doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Context, "Context", [doc_p("Ctx.")]),
    doc_section(@ir.SectionKind::Decision, "Decision", [
      doc_p("Core decision lede."),
      doc_h3("1. Architecture"),
      doc_p("MARK_ARCH"),
      doc_h3("Alternatives Considered"),
      @ir.Block::BulletList([
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Legacy JS (Rejected):")]),
          @ir.Inline::Text(" Violates zero-JS."),
        ]),
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Pure HTML (Adopted):")]),
          @ir.Inline::Text(" Deterministic."),
        ]),
      ]),
      doc_h3("2. Rollout"),
      doc_p("MARK_ROLL"),
    ]),
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_all_internal_links_resolve(body)

  // Index has Decision (2 clauses: h1 and h3, NOT h2), then promoted Alternatives (#ev-s2-h2), then Context.
  let idx = doc_extract_index(body)
  assert_true(
    idx.contains(
      "<details class=\"ev-index-more\"><summary>2 clauses</summary><ol><li><a href=\"#ev-s2-h1\">1. Architecture</a></li><li><a href=\"#ev-s2-h3\">2. Rollout</a></li></ol></details>",
    ),
  )
  let idx_dec = find_substr(idx, "href=\"#ev-s2\"", 0)
  let idx_alt = find_substr(
    idx, "<a class=\"ev-index-link\" href=\"#ev-s2-h2\">Alternatives Considered</a>",
    0,
  )
  let idx_ctx = find_substr(idx, "href=\"#ev-s1\"", 0)
  assert_true(idx_dec >= 0 && idx_alt > idx_dec && idx_ctx > idx_alt)

  // Decision section keeps h1 and h3, excludes promoted H3 from ev-clauses and body.
  let main_html = doc_extract_main(body)
  let dec_sec = match
    extract_between(
      main_html, "<section class=\"ev-section ev-section-decision\">", "</section>",
    ) {
    Some(s) => s
    None => fail("missing Decision section")
  }
  assert_true(
    dec_sec.contains(
      "<ol class=\"ev-clauses\"><li class=\"ev-clause\"><a href=\"#ev-s2-h1\"><span class=\"ev-no\">1.</span><span>Architecture</span></a></li><li class=\"ev-clause\"><a href=\"#ev-s2-h3\"><span class=\"ev-no\">2.</span><span>Rollout</span></a></li></ol>",
    ),
  )
  assert_false(dec_sec.contains("Alternatives Considered"))
  assert_false(dec_sec.contains("ev-s2-h2"))
  assert_false(dec_sec.contains("Legacy JS"))
  assert_true(dec_sec.contains("MARK_ARCH"))
  assert_true(dec_sec.contains("MARK_ROLL"))

  // Promoted section renders as its own ev-section-alternatives with id="ev-s2-h2" and no duplicate H3.
  let alt_sec = match
    extract_between(
      main_html, "<section class=\"ev-section ev-section-alternatives\">", "</section>",
    ) {
    Some(s) => s
    None => fail("missing promoted Alternatives section")
  }
  assert_true(
    alt_sec.has_prefix(
      "<h2 class=\"ev-section-title\" id=\"ev-s2-h2\">Alternatives Considered</h2>",
    ),
  )
  assert_false(alt_sec.contains("<h3"))
  assert_true(alt_sec.contains("<ul class=\"ev-options\">"))
  assert_true(alt_sec.contains("id=\"ev-s2-b5-i1\""))
  assert_true(alt_sec.contains("id=\"ev-s2-b5-i2\""))
  assert_true(alt_sec.contains("ev-option-rejected"))
  assert_true(alt_sec.contains("ev-option-adopted"))

  // Japanese alternatives heading inside Decision is also promoted.
  let ja_doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Decision, "決定", [
      doc_h3("1. 方針"),
      doc_p("本文。"),
      doc_h3("検討した代替案"),
      doc_p("代替案の説明。"),
    ]),
  ])
  let ja_main = doc_extract_main(
    body_of(@render.render_html(ja_doc, @ir.RenderOptions::default())),
  )
  assert_true(
    ja_main.contains(
      "<section class=\"ev-section ev-section-alternatives\"><h2 class=\"ev-section-title\" id=\"ev-s1-h2\">検討した代替案</h2>",
    ),
  )
}

///|
test "document Decision renders ev-lede, H3 ordinal spans, and numbered, plain, and mixed ev-clauses" {
  // 1. Numbered clauses + ev-lede on first paragraph only + H3 ordinal spans.
  let numbered_doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [
      doc_p("Lead summary sentence."),
      doc_p("Second intro paragraph."),
      doc_h3("1. Scope"),
      doc_p("Scope details."),
      doc_h3("2） 安全性"),
      doc_p("Safety details."),
    ]),
    doc_section(@ir.SectionKind::Context, "Context", [
      doc_p("Context first paragraph is not lede."),
    ]),
  ])
  let numbered_html = @render.render_html(
    numbered_doc,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(numbered_html)
  let numbered_body = body_of(numbered_html)
  doc_assert_all_internal_links_resolve(numbered_body)

  assert_true(
    numbered_body.contains(
      "<p class=\"ev-paragraph ev-lede\">Lead summary sentence.</p>",
    ),
  )
  assert_true(
    numbered_body.contains(
      "<p class=\"ev-paragraph\">Second intro paragraph.</p>",
    ),
  )
  assert_true(
    numbered_body.contains(
      "<p class=\"ev-paragraph\">Context first paragraph is not lede.</p>",
    ),
  )
  assert_eq(count_substr(numbered_body, "ev-lede"), 1)

  let clauses_html = "<ol class=\"ev-clauses\"><li class=\"ev-clause\"><a href=\"#ev-s1-h1\"><span class=\"ev-no\">1.</span><span>Scope</span></a></li><li class=\"ev-clause\"><a href=\"#ev-s1-h2\"><span class=\"ev-no\">2）</span><span>安全性</span></a></li></ol>"
  let h3_1 = "<h3 class=\"ev-heading ev-h3\" id=\"ev-s1-h1\"><span class=\"ev-no\">1.</span> Scope</h3>"
  let h3_2 = "<h3 class=\"ev-heading ev-h3\" id=\"ev-s1-h2\"><span class=\"ev-no\">2）</span> 安全性</h3>"
  assert_true(numbered_body.contains(clauses_html))
  assert_true(numbered_body.contains(h3_1))
  assert_true(numbered_body.contains(h3_2))
  let pos_second_p = find_substr(numbered_body, "Second intro paragraph.", 0)
  let pos_clauses = find_substr(numbered_body, clauses_html, 0)
  let pos_h3_1 = find_substr(numbered_body, h3_1, 0)
  assert_true(
    pos_second_p > 0 && pos_clauses > pos_second_p && pos_h3_1 > pos_clauses,
  )

  // 2. Plain clauses (no leading ordinals, including decimal "1.5" which is not an ordinal).
  let plain_doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [
      doc_h3("Scope"),
      doc_p("A."),
      doc_h3("1.5 Decimal Heading"),
      doc_p("B."),
    ]),
  ])
  let plain_html = @render.render_html(plain_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(plain_html)
  let plain_body = body_of(plain_html)
  assert_false(plain_body.contains("ev-lede"))
  assert_false(plain_body.contains("\"ev-no\""))
  assert_true(
    plain_body.contains(
      "<ol class=\"ev-clauses ev-clauses-plain\"><li class=\"ev-clause\"><a href=\"#ev-s1-h1\"><span>Scope</span></a></li><li class=\"ev-clause\"><a href=\"#ev-s1-h2\"><span>1.5 Decimal Heading</span></a></li></ol>",
    ),
  )
  assert_true(
    plain_body.contains(
      "<h3 class=\"ev-heading ev-h3\" id=\"ev-s1-h2\">1.5 Decimal Heading</h3>",
    ),
  )

  // 3. Mixed clauses (some have ordinals, others get empty <span class="ev-no"></span>).
  let mixed_doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [
      doc_h3("1. Scope"),
      doc_p("A."),
      doc_h3("Notes"),
      doc_p("B."),
    ]),
  ])
  let mixed_html = @render.render_html(mixed_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(mixed_html)
  let mixed_body = body_of(mixed_html)
  assert_false(mixed_body.contains("ev-clauses-plain"))
  assert_true(
    mixed_body.contains(
      "<ol class=\"ev-clauses\"><li class=\"ev-clause\"><a href=\"#ev-s1-h1\"><span class=\"ev-no\">1.</span><span>Scope</span></a></li><li class=\"ev-clause\"><a href=\"#ev-s1-h2\"><span class=\"ev-no\"></span><span>Notes</span></a></li></ol>",
    ),
  )

  // 4. Single H3 does not emit ev-clauses.
  let single_h3_body = body_of(
    @render.render_html(
      minimal_doc(frontmatter=doc_frontmatter(), sections=[
        doc_section(@ir.SectionKind::Decision, "Decision", [
          doc_h3("1. Only One"),
          doc_p("Body."),
        ]),
      ]),
      @ir.RenderOptions::default(),
    ),
  )
  assert_false(single_h3_body.contains("ev-clauses"))
}

///|
test "document Alternatives renders Rejected, Adopted, and plain options with nested sub-options and no summary line" {
  let doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Alternatives, "Alternatives", [
      doc_p("Introductory alternatives note."),
      @ir.Block::BulletList([
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Option A (Rejected):")]),
          @ir.Inline::Text(" Too slow for CI."),
        ]),
        {
          inlines: [
            @ir.Inline::Strong([@ir.Inline::Text("Option B (Adopted):")]),
            @ir.Inline::Text(" Single static output."),
          ],
          children: [
            @ir.Block::BulletList([
              @ir.ListItem::simple([
                @ir.Inline::Strong([@ir.Inline::Text("Sub 1 (Adopted):")]),
                @ir.Inline::Text(" Inline CSS."),
              ]),
              @ir.ListItem::simple([
                @ir.Inline::Strong([@ir.Inline::Text("Sub 2 (Rejected):")]),
                @ir.Inline::Text(" External stylesheet."),
              ]),
            ]),
          ],
        },
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Option C:")]),
          @ir.Inline::Text(" 棄却。保守コストが高い。"),
        ]),
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Option D:")]),
          @ir.Inline::Text(" Neutral baseline."),
        ]),
      ]),
      @ir.Block::OrderedList([
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Step Alpha (Adopted):")]),
          @ir.Inline::Text(" Ordered option."),
        ]),
      ]),
    ]),
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_no_legacy_chrome(body)
  doc_assert_all_internal_links_resolve(body)

  assert_false(body.contains("ev-options-summary"))
  assert_false(body.contains("ev-option-no"))
  assert_true(
    body.contains(
      "<p class=\"ev-paragraph\">Introductory alternatives note.</p>",
    ),
  )
  assert_true(
    body.contains(
      "<ul class=\"ev-options\"><li class=\"ev-option ev-option-rejected\" id=\"ev-s1-b2-i1\"><div class=\"ev-option-title\">Option A<span class=\"ev-verdict\"><span aria-hidden=\"true\">✕</span> Rejected</span></div><div class=\"ev-option-body\"><p class=\"ev-paragraph\">Too slow for CI.</p></div></li>",
    ),
  )
  assert_true(
    body.contains(
      "<li class=\"ev-option ev-option-adopted\" id=\"ev-s1-b2-i2\"><div class=\"ev-option-title\">Option B<span class=\"ev-verdict\"><span aria-hidden=\"true\">✓</span> Adopted</span></div><div class=\"ev-option-body\"><p class=\"ev-paragraph\">Single static output.</p>",
    ),
  )
  assert_true(body.contains("ev-options ev-options-sub"))
  assert_true(
    body.contains(
      "<div class=\"ev-option-title\">Sub 1<span class=\"ev-verdict\"><span aria-hidden=\"true\">✓</span> Adopted</span></div>",
    ),
  )
  assert_true(
    body.contains(
      "<div class=\"ev-option-title\">Sub 2<span class=\"ev-verdict\"><span aria-hidden=\"true\">✕</span> Rejected</span></div>",
    ),
  )
  // Rest starting with verdict word + Japanese period keeps the word in the body.
  assert_true(
    body.contains(
      "<li class=\"ev-option ev-option-rejected\" id=\"ev-s1-b2-i3\"><div class=\"ev-option-title\">Option C<span class=\"ev-verdict\"><span aria-hidden=\"true\">✕</span> Rejected</span></div><div class=\"ev-option-body\"><p class=\"ev-paragraph\">棄却。保守コストが高い。</p></div></li>",
    ),
  )
  // Unmarked option has ev-option-plain and no ev-verdict.
  assert_true(
    body.contains(
      "<li class=\"ev-option ev-option-plain\" id=\"ev-s1-b2-i4\"><div class=\"ev-option-title\">Option D</div><div class=\"ev-option-body\"><p class=\"ev-paragraph\">Neutral baseline.</p></div></li>",
    ),
  )
  // Ordered source list produces <ol class="ev-options">.
  assert_true(
    body.contains(
      "<ol class=\"ev-options\"><li class=\"ev-option ev-option-adopted\" id=\"ev-s1-b3-i1\">",
    ),
  )
}

///|
test "document Consequences renders ledger entries of all five kinds with ids, lead_rest list, plain inner lists, and unclassified flow" {
  // 1. All five slot kinds via H3 + moved-out bold-lead item + plain inner list + unclassified flow.
  let h3_doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Consequences, "Consequences", [
      doc_p("Flow intro before ledger."),
      doc_h3("Pros"),
      @ir.Block::BulletList([
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Speed:")]),
          @ir.Inline::Text(" Fast compile."),
        ]),
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Size:")]),
          @ir.Inline::Text(" Compact HTML."),
        ]),
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Risks:")]),
          @ir.Inline::Text(" Moved out risk item."),
        ]),
      ]),
      doc_h3("Cons / Tradeoffs"),
      doc_p("No dynamic sorting."),
      doc_h3("Unknowns"),
      @ir.Block::BulletList([
        @ir.ListItem::simple([@ir.Inline::Text("Print margin behavior")]),
      ]),
      doc_h3("Revisit Threshold"),
      doc_p("Revisit if file exceeds 200KB."),
      doc_h3("Operational Notes"),
      doc_p("Unclassified trailing prose."),
    ]),
    doc_section(@ir.SectionKind::Context, "Context", [
      @ir.Block::BulletList([
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Host:")]),
          @ir.Inline::Text(" Wasmtime."),
        ]),
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Target:")]),
          @ir.Inline::Text(" Linear WASM."),
        ]),
      ]),
    ]),
  ])
  let h3_html = @render.render_html(h3_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(h3_html)
  let h3_body = body_of(h3_html)
  doc_assert_all_internal_links_resolve(h3_body)

  let conseq_sec = match
    extract_between(
      h3_body, "<section class=\"ev-section ev-section-consequences\">", "</section>",
    ) {
    Some(s) => s
    None => fail("missing Consequences section")
  }
  assert_eq(count_substr(conseq_sec, "<div class=\"ev-ledger\">"), 1)
  assert_false(conseq_sec.contains("ev-lead-list"))
  assert_true(
    conseq_sec.contains(
      "<p class=\"ev-paragraph\">Flow intro before ledger.</p>",
    ),
  )
  assert_true(
    conseq_sec.contains(
      "<div class=\"ev-entry ev-entry-gain\" id=\"ev-s1-h1\"><h3 class=\"ev-entry-title\">Pros</h3>",
    ),
  )
  assert_true(conseq_sec.contains("id=\"ev-s1-b3-i1\""))
  assert_true(conseq_sec.contains("id=\"ev-s1-b3-i2\""))
  assert_true(
    conseq_sec.contains(
      "<div class=\"ev-entry ev-entry-risk\" id=\"ev-s1-b3-i3\"><h3 class=\"ev-entry-title\">Risks</h3><ul class=\"ev-list\"><li>Moved out risk item.</li></ul></div>",
    ),
  )
  assert_true(
    conseq_sec.contains(
      "<div class=\"ev-entry ev-entry-loss\" id=\"ev-s1-h2\"><h3 class=\"ev-entry-title\">Cons / Tradeoffs</h3>",
    ),
  )
  assert_true(
    conseq_sec.contains(
      "<div class=\"ev-entry ev-entry-unknown\" id=\"ev-s1-h3\"><h3 class=\"ev-entry-title\">Unknowns</h3>",
    ),
  )
  assert_true(
    conseq_sec.contains(
      "<div class=\"ev-entry ev-entry-revisit\" id=\"ev-s1-h4\"><h3 class=\"ev-entry-title\">Revisit Threshold</h3>",
    ),
  )
  // Unclassified H3 and paragraph remain outside the ledger as ordinary flow.
  let pos_ledger = find_substr(conseq_sec, "<div class=\"ev-ledger\">", 0)
  let pos_unclass_h3 = find_substr(
    conseq_sec, "<h3 class=\"ev-heading ev-h3\" id=\"ev-s1-h5\">Operational Notes</h3>",
    0,
  )
  let pos_unclass_p = find_substr(conseq_sec, "Unclassified trailing prose.", 0)
  assert_true(
    pos_ledger > 0 &&
    pos_unclass_h3 > pos_ledger &&
    pos_unclass_p > pos_unclass_h3,
  )
  // Bold-lead list in Context still keeps ev-lead-list.
  let ctx_sec = match
    extract_between(
      h3_body, "<section class=\"ev-section ev-section-context\">", "</section>",
    ) {
    Some(s) => s
    None => fail("missing Context section")
  }
  assert_true(ctx_sec.contains("ev-lead-list"))

  // 2. Top-level bold-lead list outside classified H3: lead_rest as one-item list before children,
  //    and remaining unclassified list item kept as flow after the ledger.
  let bold_doc = minimal_doc(frontmatter=doc_frontmatter(), sections=[
    doc_section(@ir.SectionKind::Consequences, "Consequences", [
      @ir.Block::BulletList([
        {
          inlines: [
            @ir.Inline::Strong([@ir.Inline::Text("Pros:")]),
            @ir.Inline::Text(" Single binary."),
          ],
          children: [
            @ir.Block::BulletList([
              @ir.ListItem::simple([@ir.Inline::Text("No runtime deps")]),
            ]),
          ],
        },
        @ir.ListItem::simple([
          @ir.Inline::Strong([@ir.Inline::Text("Cons:")]),
          @ir.Inline::Text(" Static CSS only."),
        ]),
        @ir.ListItem::simple([@ir.Inline::Text("Unclassified leftover bullet.")]),
      ]),
    ]),
  ])
  let bold_html = @render.render_html(bold_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(bold_html)
  let bold_body = body_of(bold_html)
  doc_assert_all_internal_links_resolve(bold_body)

  assert_true(
    bold_body.contains(
      "<div class=\"ev-entry ev-entry-gain\" id=\"ev-s1-b1-i1\"><h3 class=\"ev-entry-title\">Pros</h3><ul class=\"ev-list\"><li>Single binary.</li></ul><ul class=\"ev-list\"><li>No runtime deps</li></ul></div>",
    ),
  )
  assert_true(
    bold_body.contains(
      "<div class=\"ev-entry ev-entry-loss\" id=\"ev-s1-b1-i2\"><h3 class=\"ev-entry-title\">Cons</h3><ul class=\"ev-list\"><li>Static CSS only.</li></ul></div>",
    ),
  )
  let pos_cons_end = find_substr(
    bold_body, "Static CSS only.</li></ul></div>", 0,
  )
  let pos_leftover = find_substr(
    bold_body, "<li id=\"ev-s1-b1-i3\">Unclassified leftover bullet.</li>", 0,
  )
  assert_true(pos_cons_end > 0 && pos_leftover > pos_cons_end)
}

///|
test "document Related renders unified table in priority order, omits unused Description column, generates ev-related, keeps leftovers, and excludes self" {
  // 1. Explicit Related section: 3 relations, priority dedup, sort order, qualifier, leftovers, self excluded.
  let doc = doc_with_h1(
    minimal_doc(
      frontmatter=doc_frontmatter(supersedes=["000002"], depends_on=[
        "000010", "000002", "000003",
      ]),
      adr_refs=["000024", "000020", "000010", "000005"],
      sections=[
        doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
        doc_section(@ir.SectionKind::Related, "Related ADRs", [
          @ir.Block::BulletList([
            @ir.ListItem::simple([
              @ir.Inline::AdrRef("000002"),
              @ir.Inline::Text(" (legacy): Replaces old pipeline."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::AdrRef("000003"),
              @ir.Inline::Text(": Core contract."),
            ]),
            @ir.ListItem::simple([@ir.Inline::Text("Leftover related note.")]),
          ]),
          doc_p("Trailing related note."),
        ]),
      ],
    ),
    Some("ADR-000024: Self Exclusion"),
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_all_internal_links_resolve(body)

  let rel_sec = match
    extract_between(
      body, "<section class=\"ev-section ev-section-related\">", "</section>",
    ) {
    Some(s) => s
    None => fail("missing Related section")
  }
  assert_true(
    rel_sec.has_prefix(
      "<h2 class=\"ev-section-title\" id=\"ev-s2\">Related ADRs</h2><div class=\"ev-table-scroll\"><table class=\"ev-ref-table\"><thead><tr><th scope=\"col\">ADR</th><th scope=\"col\">Relation</th><th scope=\"col\">Description</th></tr></thead><tbody>",
    ),
  )
  let r_sup = "<tr id=\"ev-ref-000002\"><th scope=\"row\">000002</th><td>supersedes</td><td>(legacy) Replaces old pipeline.</td></tr>"
  let r_dep1 = "<tr id=\"ev-ref-000003\"><th scope=\"row\">000003</th><td>depends-on</td><td>Core contract.</td></tr>"
  let r_dep2 = "<tr id=\"ev-ref-000010\"><th scope=\"row\">000010</th><td>depends-on</td><td></td></tr>"
  let r_men1 = "<tr id=\"ev-ref-000005\"><th scope=\"row\">000005</th><td>mentioned</td><td></td></tr>"
  let r_men2 = "<tr id=\"ev-ref-000020\"><th scope=\"row\">000020</th><td>mentioned</td><td></td></tr>"
  let p1 = find_substr(rel_sec, r_sup, 0)
  let p2 = find_substr(rel_sec, r_dep1, 0)
  let p3 = find_substr(rel_sec, r_dep2, 0)
  let p4 = find_substr(rel_sec, r_men1, 0)
  let p5 = find_substr(rel_sec, r_men2, 0)
  assert_true(p1 > 0 && p2 > p1 && p3 > p2 && p4 > p3 && p5 > p4)

  // Self number 000024 excluded; consumed ref rows not repeated; leftovers and trailing paragraph follow table.
  assert_false(rel_sec.contains("000024"))
  assert_eq(count_substr(rel_sec, "Replaces old pipeline."), 1)
  assert_eq(count_substr(rel_sec, "Core contract."), 1)
  let tbl_end = find_substr(rel_sec, "</table></div>", 0)
  let p_left = find_substr(rel_sec, "Leftover related note.", 0)
  let p_trail = find_substr(rel_sec, "Trailing related note.", 0)
  assert_true(tbl_end > 0 && p_left > tbl_end && p_trail > p_left)

  // 2. No Related section + frontmatter refs -> generated last section #ev-related with Description column omitted.
  let gen_doc = minimal_doc(
    frontmatter=doc_frontmatter(supersedes=["000007"], depends_on=["000003"]),
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
    ],
  )
  let gen_html = @render.render_html(gen_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(gen_html)
  let gen_body = body_of(gen_html)
  doc_assert_all_internal_links_resolve(gen_body)
  let gen_idx = doc_extract_index(gen_body)
  assert_true(
    gen_idx.contains(
      "<a class=\"ev-index-link\" href=\"#ev-related\">Related ADRs</a>",
    ),
  )
  assert_true(
    gen_body.contains(
      "<section class=\"ev-section ev-section-related\"><h2 class=\"ev-section-title\" id=\"ev-related\">Related ADRs</h2><div class=\"ev-table-scroll\"><table class=\"ev-ref-table\"><thead><tr><th scope=\"col\">ADR</th><th scope=\"col\">Relation</th></tr></thead><tbody><tr id=\"ev-ref-000007\"><th scope=\"row\">000007</th><td>supersedes</td></tr><tr id=\"ev-ref-000003\"><th scope=\"row\">000003</th><td>depends-on</td></tr></tbody></table></div></section>",
    ),
  )
  assert_false(gen_body.contains("Description"))

  // 3. No Related section and zero rows -> no ev-related section generated.
  let none_body = body_of(
    @render.render_html(
      minimal_doc(frontmatter=doc_frontmatter(), sections=[
        doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
      ]),
      @ir.RenderOptions::default(),
    ),
  )
  assert_false(none_body.contains("ev-section-related"))
  assert_false(none_body.contains("ev-related"))
}

///|
test "document renders inline ADR refs as links, as spans when unlinked or inside links, in clause titles, and emits no double brackets" {
  let doc = doc_with_h1(
    minimal_doc(
      frontmatter=doc_frontmatter(depends_on=["000007"]),
      adr_refs=["000007", "bad<id>"],
      sections=[
        doc_section(@ir.SectionKind::Decision, "Decision", [
          @ir.Block::Paragraph([
            @ir.Inline::Text("Linked "),
            @ir.Inline::AdrRef("000007"),
            @ir.Inline::Text(" self "),
            @ir.Inline::AdrRef("000024"),
            @ir.Inline::Text(" absent "),
            @ir.Inline::AdrRef("000099"),
            @ir.Inline::Text(" unsafe "),
            @ir.Inline::AdrRef("bad<id>"),
            @ir.Inline::Text(" wrapped "),
            @ir.Inline::Link(
              text=[@ir.Inline::Text("See "), @ir.Inline::AdrRef("000007")],
              url="https://example.com/spec",
            ),
          ]),
          @ir.Block::Heading(
            level=3,
            text=[
              @ir.Inline::Text("1. Align "),
              @ir.Inline::AdrRef("000007"),
              @ir.Inline::Text(" with "),
              @ir.Inline::Link(
                text=[@ir.Inline::Text("spec")],
                url="https://example.com/nested",
              ),
            ],
            raw_text="1. Align [[000007]] with spec",
          ),
          doc_p("Clause one body."),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("2. Review "), @ir.Inline::AdrRef("000099")],
            raw_text="2. Review [[000099]]",
          ),
          doc_p("Clause two body."),
        ]),
      ],
    ),
    Some("ADR-000024: Inline Refs"),
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_all_internal_links_resolve(body)

  // Zero [[ or ]] brackets anywhere in the body.
  assert_false(body.contains("[["))
  assert_false(body.contains("]]"))

  // Linked ADR ref when row exists; span for self/absent/unsafe ids and inside links.
  assert_true(
    body.contains(
      "Linked <a class=\"ev-adr-ref\" href=\"#ev-ref-000007\">000007</a> self <span class=\"ev-adr-ref\">000024</span> absent <span class=\"ev-adr-ref\">000099</span> unsafe <span class=\"ev-adr-ref\">bad&lt;id&gt;</span> wrapped <a class=\"ev-link ev-link-external\" href=\"https://example.com/spec\" rel=\"noopener noreferrer\">See <span class=\"ev-adr-ref\">000007</span></a>",
    ),
  )
  // Unsafe id gets no anchor id on its related table row.
  assert_false(body.contains("id=\"ev-ref-bad"))
  assert_true(body.contains("<tr><th scope=\"row\">bad&lt;id&gt;</th>"))

  // Clause titles inside ev-clauses contain plain text with no nested links and no brackets.
  let clauses = match
    extract_between(body, "<ol class=\"ev-clauses\">", "</ol>") {
    Some(s) => s
    None => fail("missing ev-clauses")
  }
  assert_eq(count_substr(clauses, "<a "), 2)
  assert_true(clauses.contains("000007"))
  assert_true(clauses.contains("spec"))
  assert_true(clauses.contains("000099"))
  assert_false(clauses.contains("href=\"#ev-ref-000007\""))
  assert_false(clauses.contains("https://example.com/nested"))
  assert_false(clauses.contains("[["))
}

///|
test "document renders ev-compare in place once with ev-cmp figure id and omits id when unlisted or duplicated" {
  let crit : Array[@ir.CompareCriterion] = [
    {
      name: "Portability",
      ratings: [@ir.CompareRating::High("high"), @ir.CompareRating::Low("low")],
    },
  ]
  let cmp1 = doc_compare("WASM Linear", "Native", crit, 10)
  let cmp2 = doc_compare("CSS Only", "JS Bundle", crit, 30)
  let cmp_unlisted = doc_compare("Unlisted A", "Unlisted B", crit, 50)

  let doc = minimal_doc(frontmatter=doc_frontmatter(), compares=[cmp1, cmp2], sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [
      doc_p("BEFORE_CMP1"),
      @ir.Block::Compare(cmp1),
      doc_p("AFTER_CMP1"),
    ]),
    doc_section(@ir.SectionKind::Alternatives, "Alternatives", [
      doc_p("BEFORE_CMP2"),
      @ir.Block::Compare(cmp2),
    ]),
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_no_legacy_chrome(body)
  doc_assert_all_internal_links_resolve(body)

  assert_eq(count_substr(body, "<table class=\"ev-compare-table\">"), 2)
  let p_before1 = find_substr(body, "BEFORE_CMP1", 0)
  let p_cmp1 = find_substr(
    body, "<figure class=\"ev-compare-figure\" id=\"ev-cmp-1\">", 0,
  )
  let p_after1 = find_substr(body, "AFTER_CMP1", 0)
  let p_before2 = find_substr(body, "BEFORE_CMP2", 0)
  let p_cmp2 = find_substr(
    body, "<figure class=\"ev-compare-figure\" id=\"ev-cmp-2\">", 0,
  )
  assert_true(
    p_before1 > 0 &&
    p_cmp1 > p_before1 &&
    p_after1 > p_cmp1 &&
    p_before2 > p_after1 &&
    p_cmp2 > p_before2,
  )

  // Duplicate and unlisted compare blocks get no figure id.
  let edge_doc = minimal_doc(frontmatter=doc_frontmatter(), compares=[cmp1], sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [
      @ir.Block::Compare(cmp1),
      @ir.Block::Compare(cmp1),
      @ir.Block::Compare(cmp_unlisted),
    ]),
  ])
  let edge_html = @render.render_html(edge_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(edge_html)
  let edge_body = body_of(edge_html)
  assert_eq(
    count_substr(
      edge_body, "<figure class=\"ev-compare-figure\" id=\"ev-cmp-1\">",
    ),
    1,
  )
  assert_eq(count_substr(edge_body, "<figure class=\"ev-compare-figure\">"), 2)
  assert_eq(count_substr(edge_body, "<table class=\"ev-compare-table\">"), 3)
}

///|
test "document renders ev-foot tags footer inside main only when tags exist" {
  let with_tags_html = @render.render_html(
    minimal_doc(frontmatter=doc_frontmatter(tags=["html", "csp"]), sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
    ]),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(with_tags_html)
  let with_tags_body = body_of(with_tags_html)
  let with_tags_main = doc_extract_main(with_tags_body)
  assert_true(
    with_tags_main.has_suffix(
      "<footer class=\"ev-foot\">Tags: html, csp</footer>",
    ),
  )

  let escaped_html = @render.render_html(
    minimal_doc(frontmatter=doc_frontmatter(tags=["a<b", "c&d"])),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(escaped_html)
  assert_true(
    doc_extract_main(body_of(escaped_html)).has_suffix(
      "<footer class=\"ev-foot\">Tags: a&lt;b, c&amp;d</footer>",
    ),
  )

  let no_tags_html = @render.render_html(
    minimal_doc(frontmatter=doc_frontmatter(tags=[])),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(no_tags_html)
  let no_tags_body = body_of(no_tags_html)
  assert_false(no_tags_body.contains("ev-foot"))
  assert_false(no_tags_body.contains("<footer"))
}

///|
test "document Other frontmatter renders exact markup for Scalar, empty Scalar, Items, empty Items, and Raw in order" {
  let doc = minimal_doc(
    frontmatter=doc_frontmatter(extra_fields=[
      { key: "owner", value: @ir.ExtraValue::Scalar("platform"), },
      { key: "blank", value: @ir.ExtraValue::Scalar(""), },
      { key: "amends", value: @ir.ExtraValue::Items(["000001", "000002"]), },
      { key: "empty_items", value: @ir.ExtraValue::Items([]), },
      {
        key: "contacts",
        value: @ir.ExtraValue::Raw("  - name: Aoi\n    role: lead"),
      },
    ]),
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_all_internal_links_resolve(body)

  let expected_section = "<section class=\"ev-section\"><h2 class=\"ev-section-title\" id=\"ev-other-frontmatter\">Other frontmatter</h2><ul class=\"ev-list ev-lead-list\">" +
    "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>owner</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\">platform</p></div></li>" +
    "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>blank</strong></div><div class=\"ev-lead-val\"></div></li>" +
    "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>amends</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\"><code class=\"ev-inline-code\">000001</code>, <code class=\"ev-inline-code\">000002</code></p></div></li>" +
    "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>empty_items</strong></div><div class=\"ev-lead-val\"></div></li>" +
    "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>contacts</strong></div><div class=\"ev-lead-val\"><pre class=\"ev-code-block\"><code>  - name: Aoi\n    role: lead</code></pre></div></li>" +
    "</ul></section>"
  assert_true(body.contains(expected_section))
}

///|
test "document Other frontmatter appears after last ordinary section and generated Related ADRs, before Tags footer, with resolving last index entry" {
  let doc = minimal_doc(
    frontmatter=doc_frontmatter(depends_on=["000003"], tags=["html", "csp"], extra_fields=[
      { key: "owner", value: @ir.ExtraValue::Scalar("platform"), },
    ]),
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
      doc_section(@ir.SectionKind::Context, "Context", [doc_p("Ctx.")]),
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_all_internal_links_resolve(body)

  let main = doc_extract_main(body)
  let p_ctx = find_substr(main, "id=\"ev-s2\"", 0)
  let p_rel = find_substr(main, "id=\"ev-related\"", 0)
  let p_other = find_substr(main, "id=\"ev-other-frontmatter\"", 0)
  let p_foot = find_substr(
    main, "<footer class=\"ev-foot\">Tags: html, csp</footer>", 0,
  )
  assert_true(p_ctx > 0 && p_rel > p_ctx && p_other > p_rel && p_foot > p_other)
  assert_true(
    main.has_suffix(
      "<section class=\"ev-section\"><h2 class=\"ev-section-title\" id=\"ev-other-frontmatter\">Other frontmatter</h2><ul class=\"ev-list ev-lead-list\"><li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>owner</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\">platform</p></div></li></ul></section><footer class=\"ev-foot\">Tags: html, csp</footer>",
    ),
  )

  let idx = doc_extract_index(body)
  assert_true(
    idx.has_suffix(
      "<li><a class=\"ev-index-link\" href=\"#ev-related\">Related ADRs</a></li><li><a class=\"ev-index-link\" href=\"#ev-other-frontmatter\">Other frontmatter</a></li></ol>",
    ),
  )
}

///|
test "document Other frontmatter markup is identical for expand_all true and false and contains no details" {
  let fields : Array[@ir.ExtraField] = [
    { key: "owner", value: @ir.ExtraValue::Scalar("platform"), },
    {
      key: "reviewers",
      value: @ir.ExtraValue::Items([
        "r1", "r2", "r3", "r4", "r5", "r6", "r7", "r8",
      ]),
    },
    { key: "contacts", value: @ir.ExtraValue::Raw("  lead: Aoi"), },
    { key: "k4", value: @ir.ExtraValue::Scalar("v4"), },
    { key: "k5", value: @ir.ExtraValue::Scalar("v5"), },
    { key: "k6", value: @ir.ExtraValue::Scalar("v6"), },
    { key: "k7", value: @ir.ExtraValue::Scalar("v7"), },
    { key: "k8", value: @ir.ExtraValue::Scalar("v8"), },
  ]
  let doc = minimal_doc(frontmatter=doc_frontmatter(extra_fields=fields), sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
  ])
  let collapsed_body = body_of(@render.render_html(doc, { expand_all: false, }))
  let expanded_body = body_of(@render.render_html(doc, { expand_all: true, }))
  let sec_collapsed = match
    extract_between(
      collapsed_body, "<section class=\"ev-section\"><h2 class=\"ev-section-title\" id=\"ev-other-frontmatter\">",
      "</section>",
    ) {
    Some(s) => s
    None => fail("missing Other frontmatter section when expand_all=false")
  }
  let sec_expanded = match
    extract_between(
      expanded_body, "<section class=\"ev-section\"><h2 class=\"ev-section-title\" id=\"ev-other-frontmatter\">",
      "</section>",
    ) {
    Some(s) => s
    None => fail("missing Other frontmatter section when expand_all=true")
  }
  assert_eq(sec_collapsed, sec_expanded)
  assert_false(sec_collapsed.contains("<details"))
}

///|
test "document Other frontmatter escapes HTML and preserves Markdown in keys and all three value kinds with no inline style" {
  let payload = "<script>alert(\"x\")</script> & 'q' **x** [[000001]]"
  let escaped = "&lt;script&gt;alert(&quot;x&quot;)&lt;/script&gt; &amp; &#39;q&#39; **x** [[000001]]"
  let doc = minimal_doc(
    frontmatter=doc_frontmatter(extra_fields=[
      {
        key: "key " + payload,
        value: @ir.ExtraValue::Scalar("val " + payload),
      },
      {
        key: "list",
        value: @ir.ExtraValue::Items(["item " + payload, "ok>1"]),
      },
      { key: "raw", value: @ir.ExtraValue::Raw("raw " + payload), },
    ]),
    sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_false(contains_ci(html, "style="))
  let body = body_of(html)
  let sec = match
    extract_between(
      body, "<section class=\"ev-section\"><h2 class=\"ev-section-title\" id=\"ev-other-frontmatter\">",
      "</section>",
    ) {
    Some(s) => s
    None => fail("missing Other frontmatter section")
  }
  assert_true(
    sec.contains(
      "<div class=\"ev-lead-key\"><strong>key " +
      escaped +
      "</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\">val " +
      escaped +
      "</p></div>",
    ),
  )
  assert_true(
    sec.contains(
      "<p class=\"ev-paragraph\"><code class=\"ev-inline-code\">item " +
      escaped +
      "</code>, <code class=\"ev-inline-code\">ok&gt;1</code></p>",
    ),
  )
  assert_true(
    sec.contains(
      "<pre class=\"ev-code-block\"><code>raw " + escaped + "</code></pre>",
    ),
  )
  assert_false(sec.contains("<strong>x</strong>"))
  assert_false(sec.contains("ev-adr-ref"))
}

///|
test "document with empty extra_fields omits Other frontmatter heading and anchor" {
  let doc = minimal_doc(frontmatter=doc_frontmatter(extra_fields=[]), sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_false(html.contains("Other frontmatter"))
  assert_false(html.contains("ev-other-frontmatter"))
}

///|
test "document stylesheet is identical with and without extra_fields" {
  let without_extra = @render.render_html(
    minimal_doc(frontmatter=doc_frontmatter(extra_fields=[]), sections=[
      doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
    ]),
    @ir.RenderOptions::default(),
  )
  let with_extra = @render.render_html(
    minimal_doc(
      frontmatter=doc_frontmatter(extra_fields=[
        { key: "owner", value: @ir.ExtraValue::Scalar("platform"), },
        { key: "amends", value: @ir.ExtraValue::Items(["000001"]), },
        { key: "contacts", value: @ir.ExtraValue::Raw("  lead: Aoi"), },
      ]),
      sections=[
        doc_section(@ir.SectionKind::Decision, "Decision", [doc_p("Dec.")]),
      ],
    ),
    @ir.RenderOptions::default(),
  )
  let css_without = match
    extract_between(without_extra, "<style>", "</style>") {
    Some(s) => s
    None => fail("missing <style> without extra_fields")
  }
  let css_with = match extract_between(with_extra, "<style>", "</style>") {
    Some(s) => s
    None => fail("missing <style> with extra_fields")
  }
  assert_true(!css_without.is_empty())
  assert_eq(css_with, css_without)
}

///|
test "document renders LabeledAdrRef as link when related, span when unlinked, escapes label, and shows label in index headings" {
  let doc = minimal_doc(frontmatter=doc_frontmatter(depends_on=["000007"]), sections=[
    doc_section(@ir.SectionKind::Decision, "Decision", [
      @ir.Block::Paragraph([
        @ir.Inline::Text("Linked "),
        @ir.Inline::LabeledAdrRef(id="000007", label="ADR-7 <core>&\"'"),
        @ir.Inline::Text(" absent "),
        @ir.Inline::LabeledAdrRef(
          id="000099",
          label="See [[000099]] & **bold**",
        ),
      ]),
      @ir.Block::Heading(
        level=3,
        text=[
          @ir.Inline::Text("1. Follow "),
          @ir.Inline::LabeledAdrRef(id="000007", label="Core Contract"),
        ],
        raw_text="1. Follow [[000007|Core Contract]]",
      ),
      doc_p("Clause one."),
      @ir.Block::Heading(
        level=3,
        text=[
          @ir.Inline::Text("2. Defer "),
          @ir.Inline::LabeledAdrRef(id="000099", label="Future <Spec>"),
        ],
        raw_text="2. Defer [[000099|Future <Spec>]]",
      ),
      doc_p("Clause two."),
    ]),
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  doc_assert_all_internal_links_resolve(body)

  assert_true(
    body.contains(
      "Linked <a class=\"ev-adr-ref\" href=\"#ev-ref-000007\">ADR-7 &lt;core&gt;&amp;&quot;&#39;</a> absent <span class=\"ev-adr-ref\">See [[000099]] &amp; **bold**</span>",
    ),
  )
  assert_false(body.contains("<strong>bold</strong>"))

  let idx = doc_extract_index(body)
  assert_true(idx.contains(">1. Follow Core Contract</a>"))
  assert_true(idx.contains(">2. Defer Future &lt;Spec&gt;</a>"))
  assert_false(idx.contains("000007"))
  assert_false(idx.contains("000099"))
}

///|
test "document header excerpts keep brackets for literal_refs and drop brackets for ADR refs" {
  let doc = {
    ..minimal_doc(unknown_items=["Check [[PM-2026-009]] against [[000002]]"]),
    literal_refs: ["[[PM-2026-009]]"],
  }
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  assert_true(
    body.contains(
      "<span class=\"ev-open-text\">Check [[PM-2026-009]] against 000002</span>",
    ),
  )
}

///|
test "document header excerpt with many distinct literal tokens stays linear" {
  let tokens = Array::makei(100_000, fn(i) { "[[x\{i}]]" })
  let doc = {
    ..minimal_doc(unknown_items=[tokens.join(" ")]),
    literal_refs: tokens,
  }
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_true(html.contains("[[x0]] [[x1]]"))
  assert_true(html.contains("[[x99998]] [[x99999]]</span>"))
}
