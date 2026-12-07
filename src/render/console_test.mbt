///|
test "R1: lens panels emit deterministic section, H3, and top-level list item anchors while Source Archive emits none" {
  let doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Status,
      heading: "Status",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Proposed.")])],
    },
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [
        @ir.Block::Paragraph([@ir.Inline::Text("Core decision intro.")]),
        @ir.Block::Heading(
          level=3,
          text=[@ir.Inline::Text("Subheading One")],
          raw_text="Subheading One",
        ),
        @ir.Block::BulletList([
          {
            inlines: [@ir.Inline::Text("Top bullet 1")],
            children: [
              @ir.Block::BulletList([
                @ir.ListItem::simple([@ir.Inline::Text("Nested bullet A")]),
                @ir.ListItem::simple([@ir.Inline::Text("Nested bullet B")]),
              ]),
            ],
          },
          @ir.ListItem::simple([@ir.Inline::Text("Top bullet 2")]),
        ]),
        @ir.Block::Heading(
          level=3,
          text=[@ir.Inline::Text("Subheading Two")],
          raw_text="Subheading Two",
        ),
        @ir.Block::OrderedList([
          @ir.ListItem::simple([@ir.Inline::Text("Step 1")]),
          @ir.ListItem::simple([@ir.Inline::Text("Step 2")]),
        ]),
      ],
    },
    {
      kind: @ir.SectionKind::Evidence,
      heading: "Evidence",
      blocks: [
        @ir.Block::Heading(
          level=3,
          text=[@ir.Inline::Text("Benchmarks")],
          raw_text="Benchmarks",
        ),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Item 1")]),
        ]),
      ],
    },
    {
      kind: @ir.SectionKind::Related,
      heading: "Related",
      blocks: [
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::AdrRef("000003")]),
        ]),
      ],
    },
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_eq(html, @render.render_html(doc, @ir.RenderOptions::default()))
  let body = body_of(html)

  let panel1 = match
    extract_between(body, "id=\"ev-panel-1\"", "id=\"ev-panel-4\"") {
    Some(s) => s
    None => fail("missing panel 1")
  }
  assert_true(panel1.contains("id=\"ev-s1\""))
  assert_true(panel1.contains("id=\"ev-s2\""))
  assert_true(panel1.contains("id=\"ev-s2-h1\""))
  assert_true(panel1.contains("id=\"ev-s2-h2\""))
  // Block 3 in Decision (index 2 -> b3) is the top-level BulletList
  assert_true(panel1.contains("id=\"ev-s2-b3-i1\""))
  assert_true(panel1.contains("id=\"ev-s2-b3-i2\""))
  // Block 5 in Decision (index 4 -> b5) is the top-level OrderedList
  assert_true(panel1.contains("id=\"ev-s2-b5-i1\""))
  assert_true(panel1.contains("id=\"ev-s2-b5-i2\""))
  // Nested list items must NOT receive id attributes
  assert_true(panel1.contains("<li>Nested bullet A</li>"))
  assert_true(panel1.contains("<li>Nested bullet B</li>"))

  let panel4 = match
    extract_between(body, "id=\"ev-panel-4\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 4")
  }
  assert_true(panel4.contains("id=\"ev-s3\""))
  assert_true(panel4.contains("id=\"ev-s3-h1\""))
  assert_true(panel4.contains("id=\"ev-s3-b2-i1\""))

  // Related section in Lens 5 gets anchors, but Source Archive must NEVER emit anchors
  let panel5_start = find_substr(body, "id=\"ev-panel-5\"", 0)
  assert_true(panel5_start >= 0)
  let panel5 = slice_units(body, panel5_start, body.length())
  let archive_start = find_substr(panel5, "<section class=\"ev-sections\"", 0)
  assert_true(archive_start >= 0)
  let before_archive = slice_units(panel5, 0, archive_start)
  let archive = slice_units(panel5, archive_start, panel5.length())
  assert_true(before_archive.contains("id=\"ev-s4\""))
  assert_true(before_archive.contains("id=\"ev-s4-b1-i1\""))
  assert_false(archive.contains("id=\"ev-s"))

  // CSS includes scroll-margin-top for anchor jump clearance
  assert_true(@render.builtin_stylesheet().contains("scroll-margin-top:"))
}

///|
test "R2: lens panels use two-track ev-lens-layout and emit right rail only when >= 2 links" {
  // Lens 1 has 2 sections (Status + Decision with 2 H3s) -> rail emitted (>= 2 links)
  // Lens 2 has 1 Alternatives section with 0 H3s -> NO rail emitted (1 link)
  // Lens 4 has 1 Evidence section with 1 H3 -> rail emitted (1 + 1 = 2 links)
  let doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Status,
      heading: "Status",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Accepted.")])],
    },
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [
        @ir.Block::Heading(
          level=3,
          text=[@ir.Inline::Text("First <Part>")],
          raw_text="First <Part>",
        ),
        @ir.Block::Paragraph([@ir.Inline::Text("Body 1.")]),
        @ir.Block::Heading(
          level=3,
          text=[@ir.Inline::Text("Second Part")],
          raw_text="Second Part",
        ),
        @ir.Block::Paragraph([@ir.Inline::Text("Body 2.")]),
      ],
    },
    {
      kind: @ir.SectionKind::Alternatives,
      heading: "Alternatives",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Only one heading.")])],
    },
    {
      kind: @ir.SectionKind::Evidence,
      heading: "Evidence",
      blocks: [
        @ir.Block::Heading(
          level=3,
          text=[@ir.Inline::Text("Measurements")],
          raw_text="Measurements",
        ),
        @ir.Block::Paragraph([@ir.Inline::Text("Measured 12ms.")]),
      ],
    },
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  let panel1 = match
    extract_between(body, "id=\"ev-panel-1\"", "id=\"ev-panel-2\"") {
    Some(s) => s
    None => fail("missing panel 1")
  }
  assert_true(
    panel1.contains(
      "<div class=\"ev-lens-layout\"><div class=\"ev-lens-main\">",
    ),
  )
  assert_true(
    panel1.contains(
      "<nav class=\"ev-rail\" aria-label=\"On this lens\"><p class=\"ev-rail-title\">On this lens</p><ol class=\"ev-rail-list\">",
    ),
  )
  assert_true(panel1.contains("<li><a href=\"#ev-s1\">Status</a></li>"))
  assert_true(
    panel1.contains(
      "<li><a href=\"#ev-s2\">Decision</a><ol><li><a href=\"#ev-s2-h1\">First &lt;Part&gt;</a></li><li><a href=\"#ev-s2-h2\">Second Part</a></li></ol></li>",
    ),
  )

  let panel2 = match
    extract_between(body, "id=\"ev-panel-2\"", "id=\"ev-panel-4\"") {
    Some(s) => s
    None => fail("missing panel 2")
  }
  assert_true(
    panel2.contains(
      "<div class=\"ev-lens-layout\"><div class=\"ev-lens-main\">",
    ),
  )
  assert_false(panel2.contains("<nav class=\"ev-rail\""))

  let panel4 = match
    extract_between(body, "id=\"ev-panel-4\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 4")
  }
  assert_true(
    panel4.contains("<nav class=\"ev-rail\" aria-label=\"On this lens\">"),
  )
  assert_true(
    panel4.contains(
      "<li><a href=\"#ev-s4\">Evidence</a><ol><li><a href=\"#ev-s4-h1\">Measurements</a></li></ol></li>",
    ),
  )

  let css = @render.builtin_stylesheet()
  assert_true(css.contains("min-width: 60rem"))
  assert_true(css.contains("minmax(0, 1fr) 15rem"))
  assert_true(css.contains("position: sticky;"))
  assert_true(css.contains(".ev-console-expanded .ev-rail"))
}

///|
test "R3: Unknowns card omitted at 0 unknowns, TL;DR grid omitted when empty, active card shown when > 0" {
  // Case 1: 0 unknowns, 0 compares, 0 revisit_thresholds -> no ev-tldr at all
  let empty_tldr_doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Done.")])],
    },
  ])
  let empty_html = @render.render_html(
    empty_tldr_doc,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(empty_html)
  let empty_body = body_of(empty_html)
  assert_false(empty_body.contains("No explicit unknowns recorded."))
  assert_false(empty_body.contains("ev-unknowns-card"))
  assert_false(empty_body.contains("ev-unknowns-clear"))
  assert_false(empty_body.contains("<section class=\"ev-tldr\""))
  assert_false(empty_body.contains("ev-tldr-grid"))

  // Case 2: 0 unknowns, but revisit threshold present -> TL;DR grid rendered WITHOUT Unknowns card
  let revisit_only_doc = minimal_doc(revisit_thresholds=[
    @ir.Block::Paragraph([@ir.Inline::Text("Revisit when p99 > 50ms.")]),
  ])
  let revisit_html = @render.render_html(
    revisit_only_doc,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(revisit_html)
  let revisit_body = body_of(revisit_html)
  assert_true(revisit_body.contains("<section class=\"ev-tldr\""))
  assert_true(revisit_body.contains("ev-revisit-card"))
  assert_false(revisit_body.contains("ev-unknowns-card"))
  assert_false(revisit_body.contains("No explicit unknowns recorded."))

  // Case 3: unknown_items > 0 -> Unknowns card shown
  let with_unknown_doc = minimal_doc(unknown_items=[
    "Pending benchmark on ARM64",
  ])
  let with_unknown_html = @render.render_html(
    with_unknown_doc,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(with_unknown_html)
  let with_unknown_body = body_of(with_unknown_html)
  assert_true(with_unknown_body.contains("ev-unknowns-card ev-unknowns-active"))
  assert_true(with_unknown_body.contains("Pending benchmark on ARM64"))
  assert_false(with_unknown_body.contains("No explicit unknowns recorded."))

  // Case 4: unknown_cell_count > 0 only -> Unknowns card shown
  let with_cell_doc = minimal_doc(audit={
    weak_cells: [],
    uncritical_verdicts: [],
    unknown_cell_count: 1,
    has_cons_tradeoffs: true,
  })
  let with_cell_body = body_of(
    @render.render_html(with_cell_doc, @ir.RenderOptions::default()),
  )
  assert_true(with_cell_body.contains("ev-unknowns-card ev-unknowns-active"))
  assert_true(with_cell_body.contains("1 unknown rating cell (?)"))
}

///|
test "R4: header compacts depends-on and supersedes into ev-meta-more details at >= 7 ids only" {
  let six_ids = ["000001", "000002", "000003", "000004", "000005", "000006"]
  let seven_ids = [
    "000001", "000002", "000003", "000004", "000005", "000006", "000007",
  ]

  // 6 ids: unchanged, no <details class="ev-meta-more">
  let doc6 = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=six_ids, supersedes=six_ids),
  )
  let html6 = @render.render_html(doc6, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html6)
  let body6 = body_of(html6)
  assert_false(body6.contains("ev-meta-more"))
  assert_true(body6.contains("[[000006]]"))

  // 7 ids, default expand_all=false: collapsed <details class="ev-meta-more">
  let doc7 = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=seven_ids, supersedes=seven_ids),
  )
  let html7 = @render.render_html(doc7, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html7)
  let body7 = body_of(html7)
  assert_true(
    body7.contains(
      "<details class=\"ev-meta-more\"><summary>Depends on: 7 ADRs</summary><span class=\"ev-chip-group\"",
    ),
  )
  assert_true(
    body7.contains(
      "<details class=\"ev-meta-more\"><summary>Supersedes: 7 ADRs</summary><span class=\"ev-chip-group\"",
    ),
  )
  assert_false(body7.contains("<details class=\"ev-meta-more\" open>"))
  assert_true(body7.contains("[[000007]]"))

  // 7 ids, expand_all=true: <details class="ev-meta-more" open>
  let html7_exp = @render.render_html(doc7, { expand_all: true, })
  assert_no_forbidden_patterns(html7_exp)
  let body7_exp = body_of(html7_exp)
  assert_true(
    body7_exp.contains(
      "<details class=\"ev-meta-more\" open><summary>Depends on: 7 ADRs</summary>",
    ),
  )
  assert_true(
    body7_exp.contains(
      "<details class=\"ev-meta-more\" open><summary>Supersedes: 7 ADRs</summary>",
    ),
  )
}

///|
test "R5: ev-lead-list accepts outside delimiters, Strong-only items with children, and OrderedList" {
  let doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [
        // BulletList with outside delimiters (：, :, 。, .) and Strong-only with children
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("設計方針")]),
            @ir.Inline::Text("：単一バイナリで配布する。"),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Runtime")]),
            @ir.Inline::Text(": Pure WASM core."),
          ]),
          {
            inlines: [@ir.Inline::Strong([@ir.Inline::Text("Nested Group")])],
            children: [
              @ir.Block::BulletList([
                @ir.ListItem::simple([@ir.Inline::Text("Child detail")]),
              ]),
            ],
          },
        ]),
        // OrderedList with outside and inside delimiters -> becomes ev-lead-list
        @ir.Block::OrderedList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Phase One")]),
            @ir.Inline::Text(". Collect explicit headings."),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Phase Two")]),
            @ir.Inline::Text("。Render structured cards."),
          ]),
        ]),
        // Doubled outside delimiters and Strong-only without children must NOT become ev-lead-list
        @ir.Block::OrderedList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("BadOne")]),
            @ir.Inline::Text(":: doubled colon"),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("StandaloneOnly")]),
          ]),
        ]),
      ],
    },
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_eq(html, @render.render_html(doc, @ir.RenderOptions::default()))
  let body = body_of(html)

  let panel1 = match
    extract_between(body, "id=\"ev-panel-1\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 1")
  }
  assert_eq(count_substr(panel1, "<ul class=\"ev-list ev-lead-list\">"), 1)
  assert_eq(
    count_substr(panel1, "<ol class=\"ev-list ev-list-ordered ev-lead-list\">"),
    1,
  )
  // Outside delimiters are stripped from .ev-lead-val
  assert_true(
    panel1.contains(
      "<div class=\"ev-lead-key\"><strong>設計方針</strong></div><div class=\"ev-lead-val\">単一バイナリで配布する。</div>",
    ),
  )
  assert_true(
    panel1.contains(
      "<div class=\"ev-lead-key\"><strong>Runtime</strong></div><div class=\"ev-lead-val\">Pure WASM core.</div>",
    ),
  )
  assert_true(
    panel1.contains(
      "<div class=\"ev-lead-key\"><strong>Nested Group</strong></div><div class=\"ev-lead-val\"><ul class=\"ev-list\"><li>Child detail</li></ul></div>",
    ),
  )
  assert_true(
    panel1.contains(
      "<div class=\"ev-lead-key\"><strong>Phase One</strong></div><div class=\"ev-lead-val\">Collect explicit headings.</div>",
    ),
  )
  assert_true(
    panel1.contains(
      "<div class=\"ev-lead-key\"><strong>Phase Two</strong></div><div class=\"ev-lead-val\">Render structured cards.</div>",
    ),
  )
  // Third list stays a plain ordered list
  assert_true(panel1.contains("<ol class=\"ev-list ev-list-ordered\">"))
  assert_false(panel1.contains("<strong>BadOne</strong></div>"))
  assert_false(panel1.contains("<strong>StandaloneOnly</strong></div>"))
  // Top-level lead list items receive deterministic b/i anchors; nested child items do not
  assert_true(panel1.contains("<li class=\"ev-lead-row\" id=\"ev-s1-b1-i1\">"))
  assert_true(panel1.contains("<li class=\"ev-lead-row\" id=\"ev-s1-b1-i3\">"))
  assert_true(panel1.contains("<li class=\"ev-lead-row\" id=\"ev-s1-b2-i1\">"))
  assert_true(panel1.contains("<li>Child detail</li>"))
}

///|
test "R1/R2: structured Lens 3 preserves spotlight checkbox sibling and emits Consequences anchors and rail" {
  let doc = minimal_doc(
    sections=[
      {
        kind: @ir.SectionKind::Consequences,
        heading: "Consequences",
        blocks: [
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("Operational Impact")],
            raw_text="Operational Impact",
          ),
          @ir.Block::BulletList([
            @ir.ListItem::simple([@ir.Inline::Text("Lower memory usage.")]),
          ]),
        ],
      },
    ],
    pros=[@ir.Block::Paragraph([@ir.Inline::Text("Zero runtime JS.")])],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_eq(html, @render.render_html(doc, @ir.RenderOptions::default()))
  let body = body_of(html)

  let panel3 = match
    extract_between(body, "id=\"ev-panel-3\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 3")
  }
  assert_true(
    panel3.contains(
      "<div class=\"ev-lens-layout\"><div class=\"ev-lens-main\"><input type=\"checkbox\" id=\"ev-spotlight-unknowns\" class=\"ev-spotlight-input\"><div class=\"ev-panel-toolbar\">",
    ),
  )
  assert_true(
    panel3.contains("<summary class=\"ev-conseq-summary\" id=\"ev-s1\">"),
  )
  assert_true(panel3.contains("id=\"ev-s1-h1\""))
  assert_true(panel3.contains("id=\"ev-s1-b2-i1\""))
  assert_true(
    panel3.contains("<nav class=\"ev-rail\" aria-label=\"On this lens\">"),
  )
  assert_true(
    panel3.contains(
      "<li><a href=\"#ev-s1\">Consequences</a><ol><li><a href=\"#ev-s1-h1\">Operational Impact</a></li></ol></li>",
    ),
  )
}

///|
test "R6: builtin_stylesheet defines all turn-2 component classes with ADR-000011 palette and print/forced-colors rules" {
  let css = @render.builtin_stylesheet()
  assert_false(contains_ci(css, "</style"))
  assert_false(contains_ci(css, "url("))
  assert_false(contains_ci(css, "@import"))
  assert_false(contains_ci(css, "prefers-color-scheme"))
  assert_false(contains_ci(css, "transition: all"))

  let required_selectors = [
    ".ev-lens-layout", ".ev-lens-main", ".ev-rail", ".ev-rail-title", ".ev-rail-list",
    ".ev-kpis", ".ev-kpi", ".ev-kpi-value", ".ev-kpi-label", ".ev-kpi-sub", ".ev-kpi-alert",
    ".ev-kpi-decisions", ".ev-kpi-options", ".ev-kpi-tradeoffs", ".ev-kpi-unknowns",
    ".ev-kpi-evidence", ".ev-kpi-related", ".ev-dmap-wrap", ".ev-dmap-heading", "ol.ev-dmap",
    ".ev-dmap-item", "a.ev-dmap-card", ".ev-dmap-no", ".ev-dmap-title", ".ev-dmap-stats",
    ".ev-dmap-stat", ".ev-dmap-refs", ".ev-dmap-ref", ".ev-dmap-more", ".ev-options-summary",
    "ol.ev-options", "li.ev-option", ".ev-option-rejected", ".ev-option-adopted",
    ".ev-option-plain", ".ev-option-head", ".ev-option-no", ".ev-option-title", ".ev-option-body",
    ".ev-options-sub", ".ev-verdict", ".ev-verdict-rejected", ".ev-verdict-adopted",
    ".ev-verdict-glyph", "table.ev-evidence-index", "table.ev-ref-table", ".ev-edge",
    ".ev-edge-depends-on", ".ev-edge-supersedes", ".ev-edge-ref", ".ev-meta-more",
  ]
  for sel in required_selectors {
    if !css.contains(sel) {
      fail("missing required CSS selector: " + sel)
    }
  }
}

///|
test "R7: KPI strip uses non-link span for Unknowns when Lens 3 is inactive and counts non-list tradeoff blocks" {
  let no_lens3_doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Single paragraph.")])],
      },
    ],
  )
  let html1 = @render.render_html(no_lens3_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html1)
  let body1 = body_of(html1)
  assert_true(
    body1.contains(
      "<span class=\"ev-kpi ev-kpi-unknowns\"><span class=\"ev-kpi-value\">0</span><span class=\"ev-kpi-label\">Unknowns</span></span>",
    ),
  )
  assert_false(body1.contains("ev-kpi-alert"))
  assert_false(body1.contains("ev-kpi-decisions"))
  assert_false(body1.contains("ev-kpi-options"))
  assert_false(body1.contains("ev-kpi-tradeoffs"))
  assert_false(body1.contains("ev-kpi-evidence"))
  assert_false(body1.contains("ev-kpi-related"))

  // Tradeoffs counts list items for lists and 1 per non-list block.
  let tradeoffs_doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    pros=[
      @ir.Block::Paragraph([@ir.Inline::Text("Single gain paragraph.")]),
      @ir.Block::BulletList([
        @ir.ListItem::simple([@ir.Inline::Text("Gain A")]),
        @ir.ListItem::simple([@ir.Inline::Text("Gain B")]),
      ]),
    ],
    cons_tradeoffs=[@ir.Block::Paragraph([@ir.Inline::Text("One loss.")])],
    risks=[
      @ir.Block::OrderedList([
        @ir.ListItem::simple([@ir.Inline::Text("Risk 1")]),
      ]),
    ],
  )
  let html2 = @render.render_html(tradeoffs_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html2)
  let body2 = body_of(html2)
  assert_true(
    body2.contains(
      "<label class=\"ev-kpi ev-kpi-tradeoffs\" for=\"ev-lens-3\"><span class=\"ev-kpi-value\">5</span><span class=\"ev-kpi-label\">Tradeoffs</span><span class=\"ev-kpi-sub\">3 gains · 1 losses · 1 risks</span></label>",
    ),
  )
  assert_true(
    body2.contains("<label class=\"ev-kpi ev-kpi-unknowns\" for=\"ev-lens-3\">"),
  )
}

///|
test "R8: decision map links bold-lead list anchors, truncates >6 refs with ev-dmap-more, adds first rail entry, and escapes XSS" {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [
          @ir.Block::BulletList([
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Rule <1>")]),
              @ir.Inline::Text(": "),
              @ir.Inline::AdrRef("0001"),
              @ir.Inline::Text(" "),
              @ir.Inline::AdrRef("0002"),
              @ir.Inline::Text(" "),
              @ir.Inline::AdrRef("0003"),
              @ir.Inline::Text(" "),
              @ir.Inline::AdrRef("0004"),
              @ir.Inline::Text(" "),
              @ir.Inline::AdrRef("0005"),
              @ir.Inline::Text(" "),
              @ir.Inline::AdrRef("0006"),
              @ir.Inline::Text(" "),
              @ir.Inline::AdrRef("0007"),
              @ir.Inline::Text(" "),
              @ir.Inline::AdrRef("0008"),
              @ir.Inline::Text(" "),
              @ir.Inline::Code("core/a.mbt:10"),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Rule 2")]),
              @ir.Inline::Text(": Keep output deterministic."),
            ]),
          ]),
        ],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_eq(html, @render.render_html(doc, @ir.RenderOptions::default()))
  let body = body_of(html)

  assert_true(body.contains("href=\"#ev-s1-b1-i1\""))
  assert_true(body.contains("href=\"#ev-s1-b1-i2\""))
  assert_true(body.contains("id=\"ev-s1-b1-i1\""))
  assert_true(body.contains("id=\"ev-s1-b1-i2\""))
  assert_true(
    body.contains("<span class=\"ev-dmap-title\">Rule &lt;1&gt;</span>"),
  )
  assert_true(body.contains("<span class=\"ev-dmap-ref\">[[0006]]</span>"))
  assert_false(body.contains("<span class=\"ev-dmap-ref\">[[0007]]</span>"))
  assert_true(
    body.contains("<span class=\"ev-dmap-ref ev-dmap-more\">+2</span>"),
  )
  assert_true(
    body.contains(
      "<ol class=\"ev-rail-list\"><li><a href=\"#ev-dmap\">Decision map</a></li><li><a href=\"#ev-s1\">Decision</a></li></ol>",
    ),
  )
}

///|
test "R9: option cards omit verdict counts when all unmarked, preserve non-option blocks, and escape XSS" {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Alternatives,
        heading: "Alternatives",
        blocks: [
          @ir.Block::Paragraph([@ir.Inline::Text("Intro note.")]),
          @ir.Block::BulletList([
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Option <A>")]),
              @ir.Inline::Text(": Neutral description."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Option B")]),
              @ir.Inline::Text(": Another neutral option."),
            ]),
          ]),
        ],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  let panel2 = match
    extract_between(body, "id=\"ev-panel-2\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 2")
  }
  assert_true(panel2.contains("<p class=\"ev-paragraph\">Intro note.</p>"))
  assert_true(panel2.contains("<p class=\"ev-options-summary\">2 options</p>"))
  assert_false(panel2.contains("rejected"))
  assert_false(panel2.contains("adopted"))
  // Block index 1 (0-based) -> b2 in anchor ID
  assert_true(
    panel2.contains(
      "<li class=\"ev-option ev-option-plain\" id=\"ev-s1-b2-i1\">",
    ),
  )
  assert_true(
    panel2.contains("<span class=\"ev-option-title\">Option &lt;A&gt;</span>"),
  )
}

///|
test "R10: related table classifies supersedes, depends-on, and ref edges with qualifier and leftovers" {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=["0002"], supersedes=["0001"]),
    sections=[
      {
        kind: @ir.SectionKind::Related,
        heading: "Related",
        blocks: [
          @ir.Block::BulletList([
            @ir.ListItem::simple([
              @ir.Inline::AdrRef("0001"),
              @ir.Inline::Text(": Replaced contract."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::AdrRef("0002"),
              @ir.Inline::Text(" (core): Dependency."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::AdrRef("0099"),
              @ir.Inline::Text(" (<note>): Reference only."),
            ]),
            @ir.ListItem::simple([@ir.Inline::Text("Freeform trailing note")]),
          ]),
        ],
      },
    ],
    adr_refs=["0001", "0002", "0099"],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  let panel5_start = find_substr(body, "id=\"ev-panel-5\"", 0)
  assert_true(panel5_start >= 0)
  let panel5 = slice_units(body, panel5_start, body.length())
  let archive_start = find_substr(panel5, "<section class=\"ev-sections\"", 0)
  let before_archive = slice_units(panel5, 0, archive_start)

  assert_true(
    before_archive.contains(
      "<tr id=\"ev-s1-b1-i1\"><th scope=\"row\"><span class=\"ev-adr-ref\">[[0001]]</span></th><td><span class=\"ev-edge ev-edge-supersedes\">supersedes</span></td><td>Replaced contract.</td></tr>",
    ),
  )
  assert_true(
    before_archive.contains(
      "<tr id=\"ev-s1-b1-i2\"><th scope=\"row\"><span class=\"ev-adr-ref\">[[0002]]</span></th><td><span class=\"ev-edge ev-edge-depends-on\">depends-on</span></td><td>(core) Dependency.</td></tr>",
    ),
  )
  assert_true(
    before_archive.contains(
      "<tr id=\"ev-s1-b1-i3\"><th scope=\"row\"><span class=\"ev-adr-ref\">[[0099]]</span></th><td><span class=\"ev-edge ev-edge-ref\">ref</span></td><td>(&lt;note&gt;) Reference only.</td></tr>",
    ),
  )
  assert_true(
    before_archive.contains(
      "<ul class=\"ev-list\"><li>Freeform trailing note</li></ul>",
    ),
  )
}

///|
test "F1: decision map and option cards omit numeral chip when title starts with ASCII ordinal and keep titles verbatim" {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("1. First numbered decision")],
            raw_text="1. First numbered decision",
          ),
          @ir.Block::Paragraph([@ir.Inline::Text("Body 1.")]),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("2．Fullwidth period decision")],
            raw_text="2．Fullwidth period decision",
          ),
          @ir.Block::Paragraph([@ir.Inline::Text("Body 2.")]),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("3) Paren decision")],
            raw_text="3) Paren decision",
          ),
          @ir.Block::Paragraph([@ir.Inline::Text("Body 3.")]),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("10）Fullwidth paren decision")],
            raw_text="10）Fullwidth paren decision",
          ),
          @ir.Block::Paragraph([@ir.Inline::Text("Body 4.")]),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("Unnumbered decision")],
            raw_text="Unnumbered decision",
          ),
          @ir.Block::Paragraph([@ir.Inline::Text("Body 5.")]),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("100ms latency budget")],
            raw_text="100ms latency budget",
          ),
          @ir.Block::Paragraph([@ir.Inline::Text("Body 6.")]),
        ],
      },
      {
        kind: @ir.SectionKind::Alternatives,
        heading: "Alternatives",
        blocks: [
          @ir.Block::BulletList([
            @ir.ListItem::simple([
              @ir.Inline::Strong([
                @ir.Inline::Text("1. Numbered option (rejected)"),
              ]),
              @ir.Inline::Text(": Too slow."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("2) Paren option (adopted)")]),
              @ir.Inline::Text(": Fast enough."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("3．Fullwidth dot option")]),
              @ir.Inline::Text(": Neutral."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([
                @ir.Inline::Text("4）Fullwidth paren option"),
              ]),
              @ir.Inline::Text(": Neutral."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Plain option")]),
              @ir.Inline::Text(": Neutral."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("2026 baseline")]),
              @ir.Inline::Text(": Neutral."),
            ]),
          ]),
        ],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_eq(html, @render.render_html(doc, @ir.RenderOptions::default()))
  let body = body_of(html)

  // Decision map: 4 ordinal-prefixed headings omit .ev-dmap-no; 2 others keep it.
  let dmap = match extract_between(body, "id=\"ev-dmap\"", "</ol></nav>") {
    Some(s) => s
    None => fail("missing ev-dmap")
  }
  assert_eq(count_substr(dmap, "class=\"ev-dmap-no\""), 2)
  assert_true(
    dmap.contains(
      "<a class=\"ev-dmap-card\" href=\"#ev-s1-h1\"><span class=\"ev-dmap-title\">1. First numbered decision</span>",
    ),
  )
  assert_true(
    dmap.contains(
      "<a class=\"ev-dmap-card\" href=\"#ev-s1-h2\"><span class=\"ev-dmap-title\">2．Fullwidth period decision</span>",
    ),
  )
  assert_true(
    dmap.contains(
      "<a class=\"ev-dmap-card\" href=\"#ev-s1-h3\"><span class=\"ev-dmap-title\">3) Paren decision</span>",
    ),
  )
  assert_true(
    dmap.contains(
      "<a class=\"ev-dmap-card\" href=\"#ev-s1-h4\"><span class=\"ev-dmap-title\">10）Fullwidth paren decision</span>",
    ),
  )
  assert_true(
    dmap.contains(
      "<a class=\"ev-dmap-card\" href=\"#ev-s1-h5\"><span class=\"ev-dmap-no\">5</span><span class=\"ev-dmap-title\">Unnumbered decision</span>",
    ),
  )
  assert_true(
    dmap.contains(
      "<a class=\"ev-dmap-card\" href=\"#ev-s1-h6\"><span class=\"ev-dmap-no\">6</span><span class=\"ev-dmap-title\">100ms latency budget</span>",
    ),
  )

  // Option cards: 4 ordinal-prefixed titles omit .ev-option-no; 2 others keep it.
  let panel2 = match
    extract_between(body, "id=\"ev-panel-2\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 2")
  }
  assert_eq(count_substr(panel2, "class=\"ev-option-no\""), 2)
  assert_true(
    panel2.contains(
      "<div class=\"ev-option-head\"><span class=\"ev-option-title\">1. Numbered option</span>",
    ),
  )
  assert_true(
    panel2.contains(
      "<div class=\"ev-option-head\"><span class=\"ev-option-title\">2) Paren option</span>",
    ),
  )
  assert_true(
    panel2.contains(
      "<div class=\"ev-option-head\"><span class=\"ev-option-title\">3．Fullwidth dot option</span>",
    ),
  )
  assert_true(
    panel2.contains(
      "<div class=\"ev-option-head\"><span class=\"ev-option-title\">4）Fullwidth paren option</span>",
    ),
  )
  assert_true(
    panel2.contains(
      "<div class=\"ev-option-head\"><span class=\"ev-option-no\">5</span><span class=\"ev-option-title\">Plain option</span>",
    ),
  )
  assert_true(
    panel2.contains(
      "<div class=\"ev-option-head\"><span class=\"ev-option-no\">6</span><span class=\"ev-option-title\">2026 baseline</span>",
    ),
  )
}

///|
test "F2: BUILTIN_CSS styles links in evidence index and new components with accent token and left-aligns captions" {
  let css = @render.builtin_stylesheet()
  assert_false(contains_ci(css, "</style"))
  assert_false(contains_ci(css, "url("))
  assert_false(contains_ci(css, "@import"))
  assert_false(contains_ci(css, "prefers-color-scheme"))
  assert_false(contains_ci(css, "transition: all"))

  assert_true(css.contains(".ev-evidence-index a"))
  assert_true(css.contains(".ev-ref-table a"))
  assert_true(css.contains(".ev-evidence-index caption"))
  assert_true(css.contains(".ev-ref-table caption"))

  let ev_link_rule = match
    extract_between(css, "table.ev-evidence-index a,", "}") {
    Some(r) => r
    None => fail("missing table.ev-evidence-index a link rule")
  }
  assert_true(ev_link_rule.contains("color: var(--ev-accent);"))
  assert_true(ev_link_rule.contains("text-decoration: none;"))

  let ev_hover_rule = match
    extract_between(css, "table.ev-evidence-index a:hover,", "}") {
    Some(r) => r
    None => fail("missing table.ev-evidence-index a:hover rule")
  }
  assert_true(ev_hover_rule.contains("color: var(--ev-accent-hover);"))
  assert_true(ev_hover_rule.contains("text-decoration: underline;"))

  let ev_focus_rule = match
    extract_between(css, "table.ev-evidence-index a:focus-visible,", "}") {
    Some(r) => r
    None => fail("missing table.ev-evidence-index a:focus-visible rule")
  }
  assert_true(ev_focus_rule.contains("outline: 2px solid var(--ev-accent);"))

  let ev_caption_rule = match
    extract_between(css, "table.ev-evidence-index caption,", "}") {
    Some(r) => r
    None => fail("missing table.ev-evidence-index caption rule")
  }
  assert_true(ev_caption_rule.contains("caption-side: top;"))
  assert_true(ev_caption_rule.contains("text-align: left;"))
}

///|
test "F3: ev-lead-list is decided per list and renders whole list stacked when any bold lead exceeds 40 units" {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [
          // List 1 (BulletList): first bold lead exceeds 40 units, others short -> whole list stacked
          @ir.Block::BulletList([
            @ir.ListItem::simple([
              @ir.Inline::Strong([
                @ir.Inline::Text(
                  "This first bold lead phrase definitely exceeds forty display width units",
                ),
              ]),
              @ir.Inline::Text(": Long lead body."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Short A")]),
              @ir.Inline::Text(": Short A body."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Short B")]),
              @ir.Inline::Text(": Short B body."),
            ]),
          ]),
          // List 2 (OrderedList): middle CJK bold lead exceeds 40 units -> whole list stacked
          @ir.Block::OrderedList([
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Step One")]),
              @ir.Inline::Text(": First step."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([
                @ir.Inline::Text(
                  "これは四十表示単位を確実に超える非常に長い太字リード見出しです",
                ),
              ]),
              @ir.Inline::Text("：長いリードの本文。"),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Step Three")]),
              @ir.Inline::Text(": Third step."),
            ]),
          ]),
          // List 3 (BulletList): all short leads -> renders 2-column ev-lead-list
          @ir.Block::BulletList([
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Fast")]),
              @ir.Inline::Text(": Runs in milliseconds."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Safe")]),
              @ir.Inline::Text(": Zero runtime scripts."),
            ]),
          ]),
        ],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_eq(html, @render.render_html(doc, @ir.RenderOptions::default()))
  let body = body_of(html)
  let panel1 = match
    extract_between(body, "id=\"ev-panel-1\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 1")
  }

  // Only List 3 gets ev-lead-list; List 1 and List 2 stay stacked plain lists.
  assert_eq(count_substr(panel1, "ev-lead-list"), 1)
  assert_eq(count_substr(panel1, "<div class=\"ev-lead-key\">"), 2)
  assert_false(panel1.contains("<strong>Short A</strong></div>"))
  assert_false(panel1.contains("<strong>Short B</strong></div>"))
  assert_false(panel1.contains("<strong>Step One</strong></div>"))
  assert_false(panel1.contains("<strong>Step Three</strong></div>"))
  assert_true(
    panel1.contains(
      "<li id=\"ev-s1-b1-i2\"><strong>Short A</strong>: Short A body.</li>",
    ),
  )
  assert_true(
    panel1.contains(
      "<li id=\"ev-s1-b2-i1\"><strong>Step One</strong>: First step.</li>",
    ),
  )
  assert_true(
    panel1.contains(
      "<div class=\"ev-lead-key\"><strong>Fast</strong></div><div class=\"ev-lead-val\">Runs in milliseconds.</div>",
    ),
  )
  assert_true(
    panel1.contains(
      "<div class=\"ev-lead-key\"><strong>Safe</strong></div><div class=\"ev-lead-val\">Zero runtime scripts.</div>",
    ),
  )
}

///|
test "F4: compacted ev-meta-more details does not repeat Depends on or Supersedes label inside chip group" {
  let seven_ids = [
    "000001", "000002", "000003", "000004", "000005", "000006", "000007",
  ]
  let doc7 = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=seven_ids, supersedes=seven_ids),
  )
  for expand_all in [false, true] {
    let html = @render.render_html(doc7, { expand_all, })
    assert_no_forbidden_patterns(html)
    let body = body_of(html)
    let header = match extract_between(body, "<header ", "</header>") {
      Some(h) => h
      None => fail("missing header")
    }
    assert_eq(count_substr(header, "Depends on:"), 1)
    assert_eq(count_substr(header, "Supersedes:"), 1)
    assert_false(
      header.contains("<span class=\"ev-chip-label\">Depends on:</span>"),
    )
    assert_false(
      header.contains("<span class=\"ev-chip-label\">Supersedes:</span>"),
    )
    assert_true(
      header.contains(
        "<summary>Depends on: 7 ADRs</summary><span class=\"ev-chip-group\" aria-label=\"Depends on\"><span class=\"ev-chip ev-chip-ref\">[[000001]]</span>",
      ),
    )
    assert_true(
      header.contains(
        "<summary>Supersedes: 7 ADRs</summary><span class=\"ev-chip-group\" aria-label=\"Supersedes\"><span class=\"ev-chip ev-chip-ref ev-chip-supersedes\">[[000001]]</span>",
      ),
    )
  }
}

///|
test "ev-lead-list uses outline split_lead so form-e leads follow per-list 40-unit rule" {
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [
          // List 1 (OrderedList): item 1 is a form-e lead whose key exceeds 40 units;
          // items 2-3 have short form-b leads -> whole list must render stacked (no ev-lead-list).
          @ir.Block::OrderedList([
            {
              inlines: [
                @ir.Inline::Strong([
                  @ir.Inline::Text(
                    "containerd v2.3.7 モジュールキャッシュの一次コード事実",
                  ),
                ]),
                @ir.Inline::Text("（"),
                @ir.Inline::Code("go.mod:9"),
                @ir.Inline::Text(" の "),
                @ir.Inline::Code("x"),
                @ir.Inline::Text("）："),
              ],
              children: [
                @ir.Block::BulletList([
                  @ir.ListItem::simple([@ir.Inline::Text("Child observation.")]),
                ]),
              ],
            },
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Alpha")]),
              @ir.Inline::Text("：Short second item."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Beta")]),
              @ir.Inline::Text("：Short third item."),
            ]),
          ]),
          // List 2 (OrderedList): 3 short form-e / form-b leads (<= 40 units) -> 2-column for all.
          @ir.Block::OrderedList([
            {
              inlines: [
                @ir.Inline::Strong([@ir.Inline::Text("一次コード事実")]),
                @ir.Inline::Text("（"),
                @ir.Inline::Code("go.mod:9"),
                @ir.Inline::Text(" の "),
                @ir.Inline::Code("x"),
                @ir.Inline::Text("）："),
              ],
              children: [
                @ir.Block::BulletList([
                  @ir.ListItem::simple([@ir.Inline::Text("Primary fact.")]),
                ]),
              ],
            },
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Cache Spec")]),
              @ir.Inline::Text("("),
              @ir.Inline::Code("spec.md"),
              @ir.Inline::Text("): Inline detail."),
            ]),
            @ir.ListItem::simple([
              @ir.Inline::Strong([@ir.Inline::Text("Fallback")]),
              @ir.Inline::Text("：Short fallback body."),
            ]),
          ]),
        ],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  assert_eq(html, @render.render_html(doc, @ir.RenderOptions::default()))
  let body = body_of(html)
  let panel1 = match
    extract_between(body, "id=\"ev-panel-1\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 1")
  }

  // Only List 2 renders as ev-lead-list; List 1 renders completely stacked with no ev-lead-list markup.
  assert_eq(count_substr(panel1, "ev-lead-list"), 1)
  assert_eq(count_substr(panel1, "<ol class=\"ev-list ev-list-ordered\">"), 1)
  assert_eq(
    count_substr(panel1, "<ol class=\"ev-list ev-list-ordered ev-lead-list\">"),
    1,
  )
  assert_eq(count_substr(panel1, "<div class=\"ev-lead-key\">"), 3)
  assert_false(panel1.contains("ev-lead-row-plain"))

  // List 1 items stay stacked verbatim.
  assert_true(
    panel1.contains(
      "<li id=\"ev-s1-b1-i1\"><strong>containerd v2.3.7 モジュールキャッシュの一次コード事実</strong>（<code class=\"ev-inline-code\">go.mod:9</code> の <code class=\"ev-inline-code\">x</code>）：<ul class=\"ev-list\"><li>Child observation.</li></ul></li>",
    ),
  )
  assert_true(
    panel1.contains(
      "<li id=\"ev-s1-b1-i2\"><strong>Alpha</strong>：Short second item.</li>",
    ),
  )
  assert_true(
    panel1.contains(
      "<li id=\"ev-s1-b1-i3\"><strong>Beta</strong>：Short third item.</li>",
    ),
  )
  assert_false(panel1.contains("<strong>Alpha</strong></div>"))
  assert_false(panel1.contains("<strong>Beta</strong></div>"))

  // List 2 items all render in 2-column grid with form-e parenthetical preserved verbatim in rest.
  assert_true(
    panel1.contains(
      "<li class=\"ev-lead-row\" id=\"ev-s1-b2-i1\"><div class=\"ev-lead-key\"><strong>一次コード事実</strong></div><div class=\"ev-lead-val\">（<code class=\"ev-inline-code\">go.mod:9</code> の <code class=\"ev-inline-code\">x</code>）：<ul class=\"ev-list\"><li>Primary fact.</li></ul></div></li>",
    ),
  )
  assert_true(
    panel1.contains(
      "<li class=\"ev-lead-row\" id=\"ev-s1-b2-i2\"><div class=\"ev-lead-key\"><strong>Cache Spec</strong></div><div class=\"ev-lead-val\">(<code class=\"ev-inline-code\">spec.md</code>): Inline detail.</div></li>",
    ),
  )
  assert_true(
    panel1.contains(
      "<li class=\"ev-lead-row\" id=\"ev-s1-b2-i3\"><div class=\"ev-lead-key\"><strong>Fallback</strong></div><div class=\"ev-lead-val\">Short fallback body.</div></li>",
    ),
  )
}
