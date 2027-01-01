///|
fn para(inlines : Array[@ir.Inline]) -> @ir.Block {
  @ir.Block::Paragraph(inlines)
}

///|
fn sec(
  kind : @ir.SectionKind,
  heading : String,
  blocks : Array[@ir.Block],
) -> @ir.Section {
  { kind, heading, blocks, }
}

///|
fn make_doc(
  status~ : @ir.AdrStatus = @ir.AdrStatus::Accepted,
  date~ : String = "2026-09-14",
  doc_title_h1~ : String? = None,
  depends_on~ : Array[String] = [],
  supersedes~ : Array[String] = [],
  adr_refs~ : Array[String] = [],
  sections~ : Array[@ir.Section] = [],
) -> @ir.DocumentIR {
  {
    frontmatter: {
      title: "Sample ADR",
      date,
      status,
      affected_components: ["compiler"],
      tags: [],
      depends_on,
      supersedes,
      extra_fields: [],
    },
    doc_title_h1,
    sections,
    compares: [],
    trees: [],
    flows: [],
    metrics: [],
    unknowns: [],
    unknown_items: [],
    revisit_thresholds: [],
    pros: [],
    cons_tradeoffs: [],
    risks: [],
    adr_refs,
    literal_refs: [],
    audit: {
      weak_cells: [],
      uncritical_verdicts: [],
      unknown_cell_count: 0,
      has_cons_tradeoffs: false,
    },
  }
}

///|
test "classify_slot_key matches allowlist and longest boundary prefix" {
  assert_eq(@outline.classify_slot_key("Pros"), Some(@outline.SlotKind::Pros))
  assert_eq(
    @outline.classify_slot_key("  得るもの  "),
    Some(@outline.SlotKind::Pros),
  )
  assert_eq(
    @outline.classify_slot_key("Cons / Tradeoffs"),
    Some(@outline.SlotKind::ConsTradeoffs),
  )
  assert_eq(
    @outline.classify_slot_key("失うもの・制約"),
    Some(@outline.SlotKind::ConsTradeoffs),
  )
  assert_eq(
    @outline.classify_slot_key("Accepted Risks"),
    Some(@outline.SlotKind::Risks),
  )
  assert_eq(
    @outline.classify_slot_key("リスクと対策"),
    Some(@outline.SlotKind::Risks),
  )
  assert_eq(
    @outline.classify_slot_key("Unknowns"),
    Some(@outline.SlotKind::Unknowns),
  )
  assert_eq(
    @outline.classify_slot_key("未確認事項（補足）"),
    Some(@outline.SlotKind::Unknowns),
  )
  assert_eq(
    @outline.classify_slot_key("Revisit Threshold"),
    Some(@outline.SlotKind::RevisitThreshold),
  )
  assert_eq(
    @outline.classify_slot_key("決定を覆す条件（Threshold）"),
    Some(@outline.SlotKind::RevisitThreshold),
  )
  assert_eq(
    @outline.classify_slot_key("見直し条件/次回"),
    Some(@outline.SlotKind::RevisitThreshold),
  )

  // Non-boundary continuation, trailing punctuation, wrong case, and unknown words fail.
  assert_eq(@outline.classify_slot_key("Prosperity"), None)
  assert_eq(@outline.classify_slot_key("Pros:"), None)
  assert_eq(@outline.classify_slot_key("pros"), None)
  assert_eq(@outline.classify_slot_key("Migration Notes"), None)
  assert_eq(@outline.classify_slot_key("   "), None)
}

///|
test "classify_slot_heading strips one trailing punctuation mark" {
  assert_eq(
    @outline.classify_slot_heading("Pros:"),
    Some(@outline.SlotKind::Pros),
  )
  assert_eq(
    @outline.classify_slot_heading("  リスク。 "),
    Some(@outline.SlotKind::Risks),
  )
  assert_eq(
    @outline.classify_slot_heading("未確認："),
    Some(@outline.SlotKind::Unknowns),
  )
  assert_eq(
    @outline.classify_slot_heading("Tradeoffs."),
    Some(@outline.SlotKind::ConsTradeoffs),
  )
  assert_eq(
    @outline.classify_slot_heading("Revisit Threshold (Q4):"),
    Some(@outline.SlotKind::RevisitThreshold),
  )

  // Only one trailing punctuation mark is stripped.
  assert_eq(@outline.classify_slot_heading("Pros::"), None)
  assert_eq(@outline.classify_slot_heading("リスク。。"), None)
  assert_eq(@outline.classify_slot_heading("Other Heading:"), None)
}

///|
test "is_alternatives_heading matches exact allowlist" {
  let valid = [
    "Alternatives", "Considered Alternatives", "Alternatives Considered", "Options Considered",
    "検討した代替案", "代替案と棄却理由",
  ]
  for heading in valid {
    assert_eq(@outline.is_alternatives_heading(heading), true)
  }

  let invalid = [
    "", "Decision", "alternatives", "Alternatives:", "検討した代替案（補足）",
    "Consequences",
  ]
  for heading in invalid {
    assert_eq(@outline.is_alternatives_heading(heading), false)
  }
}

///|
test "effect_of maps standard and custom statuses case-insensitively" {
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Accepted),
    @outline.Effect::Binding,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Proposed),
    @outline.Effect::Pending,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Superseded),
    @outline.Effect::Inactive,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Withdrawn),
    @outline.Effect::Inactive,
  )

  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("draft")),
    @outline.Effect::Pending,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("Draft")),
    @outline.Effect::Pending,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("DRAFT")),
    @outline.Effect::Pending,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("deprecated")),
    @outline.Effect::Inactive,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("Deprecated")),
    @outline.Effect::Inactive,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("rejected")),
    @outline.Effect::Inactive,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("REJECTED")),
    @outline.Effect::Inactive,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("experimental")),
    @outline.Effect::Unstated,
  )
  assert_eq(
    @outline.effect_of(@ir.AdrStatus::Custom("")),
    @outline.Effect::Unstated,
  )
}

///|
test "adr_id_from_h1 extracts verbatim prefix ID and rejects malformed headers" {
  assert_eq(@outline.adr_id_from_h1(None), None)
  assert_eq(
    @outline.adr_id_from_h1(Some("ADR-000024: Single continuous layout")),
    Some("ADR-000024"),
  )
  assert_eq(
    @outline.adr_id_from_h1(Some("adr-0001：日本語タイトル")),
    Some("adr-0001"),
  )
  assert_eq(@outline.adr_id_from_h1(Some("Adr 42 Space form")), Some("Adr 42"))
  assert_eq(@outline.adr_id_from_h1(Some("ADR-7. Dotted title")), Some("ADR-7"))
  assert_eq(@outline.adr_id_from_h1(Some("ADR-000013")), Some("ADR-000013"))

  assert_eq(@outline.adr_id_from_h1(Some("")), None)
  assert_eq(@outline.adr_id_from_h1(Some("Plain Title")), None)
  assert_eq(@outline.adr_id_from_h1(Some("ADR-")), None)
  assert_eq(@outline.adr_id_from_h1(Some("ADR  0001: two spaces")), None)
  assert_eq(@outline.adr_id_from_h1(Some("ADR_0001: underscore")), None)
  assert_eq(@outline.adr_id_from_h1(Some("ADR-0001a: trailing letter")), None)
  assert_eq(@outline.adr_id_from_h1(Some("ADR-0001-suffix")), None)
  assert_eq(@outline.adr_id_from_h1(Some("See ADR-0001: not prefix")), None)
}

///|
test "split_leading_ordinal handles ASCII and full-width marks and rejects decimals" {
  assert_eq(
    @outline.split_leading_ordinal([txt("1. First clause")]),
    Some(("1.", [txt("First clause")])),
  )
  assert_eq(
    @outline.split_leading_ordinal([txt("12．全角ピリオド")]),
    Some(("12．", [txt("全角ピリオド")])),
  )
  assert_eq(
    @outline.split_leading_ordinal([txt("3) ASCII paren")]),
    Some(("3)", [txt("ASCII paren")])),
  )
  assert_eq(
    @outline.split_leading_ordinal([txt("4）\u{3000}全角括弧")]),
    Some(("4）", [txt("全角括弧")])),
  )
  assert_eq(
    @outline.split_leading_ordinal([
      txt("2. "),
      code_inl("ev-flow"),
      txt(" layout"),
    ]),
    Some(("2.", [code_inl("ev-flow"), txt(" layout")])),
  )
  assert_eq(
    @outline.split_leading_ordinal([txt("5."), txt("  delayed space")]),
    Some(("5.", [txt("delayed space")])),
  )

  // Decimal numbers, non-Text starts, full-width digits, and plain prose return None.
  assert_eq(@outline.split_leading_ordinal([txt("1.5 x")]), None)
  assert_eq(@outline.split_leading_ordinal([txt("1．5 x")]), None)
  assert_eq(@outline.split_leading_ordinal([txt("1)2")]), None)
  assert_eq(@outline.split_leading_ordinal([]), None)
  assert_eq(
    @outline.split_leading_ordinal([code_inl("1."), txt(" code")]),
    None,
  )
  assert_eq(@outline.split_leading_ordinal([strong([txt("1. Bold")])]), None)
  assert_eq(@outline.split_leading_ordinal([txt("１. Fullwidth digit")]), None)
  assert_eq(@outline.split_leading_ordinal([txt("No ordinal")]), None)
  assert_eq(@outline.split_leading_ordinal([txt("1 Missing mark")]), None)
}

///|
test "document_parts orders sections by kind with stable source order" {
  let doc = make_doc(sections=[
    sec(@ir.SectionKind::Related, "Related ADRs", [para([txt("Rel")])]),
    sec(@ir.SectionKind::Status, "Status", [para([txt("Accepted for v1")])]),
    sec(@ir.SectionKind::Other("Appendix A"), "Appendix A", [para([txt("A")])]),
    sec(@ir.SectionKind::Evidence, "Evidence", [para([txt("Ev")])]),
    sec(@ir.SectionKind::Context, "Context", [para([txt("Ctx 1")])]),
    sec(@ir.SectionKind::Consequences, "Consequences", [para([txt("Cons")])]),
    sec(@ir.SectionKind::Alternatives, "Alternatives", [para([txt("Alt")])]),
    sec(@ir.SectionKind::Decision, "Decision", [para([txt("Dec")])]),
    sec(@ir.SectionKind::Other("Appendix B"), "Appendix B", [para([txt("B")])]),
    sec(@ir.SectionKind::Context, "More Context", [para([txt("Ctx 2")])]),
  ])
  let expected : Array[@outline.DocPart] = [
    {
      section_index: 8,
      kind: @ir.SectionKind::Decision,
      heading: [txt("Decision")],
      heading_text: "Decision",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 7,
      kind: @ir.SectionKind::Alternatives,
      heading: [txt("Alternatives")],
      heading_text: "Alternatives",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 6,
      kind: @ir.SectionKind::Consequences,
      heading: [txt("Consequences")],
      heading_text: "Consequences",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 5,
      kind: @ir.SectionKind::Context,
      heading: [txt("Context")],
      heading_text: "Context",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 10,
      kind: @ir.SectionKind::Context,
      heading: [txt("More Context")],
      heading_text: "More Context",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 4,
      kind: @ir.SectionKind::Evidence,
      heading: [txt("Evidence")],
      heading_text: "Evidence",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 3,
      kind: @ir.SectionKind::Other("Appendix A"),
      heading: [txt("Appendix A")],
      heading_text: "Appendix A",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 9,
      kind: @ir.SectionKind::Other("Appendix B"),
      heading: [txt("Appendix B")],
      heading_text: "Appendix B",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 2,
      kind: @ir.SectionKind::Status,
      heading: [txt("Status")],
      heading_text: "Status",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
    {
      section_index: 1,
      kind: @ir.SectionKind::Related,
      heading: [txt("Related ADRs")],
      heading_text: "Related ADRs",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
  ]
  assert_eq(@outline.document_parts(doc), expected)
}

///|
test "document_parts puts Status first when inactive and Other first without Decision" {
  // Inactive with Decision: Status moves ahead of Decision.
  let inactive_doc = make_doc(status=@ir.AdrStatus::Superseded, sections=[
    sec(@ir.SectionKind::Context, "Context", [para([txt("Ctx")])]),
    sec(@ir.SectionKind::Decision, "Decision", [para([txt("Dec")])]),
    sec(@ir.SectionKind::Status, "Status", [
      para([txt("Superseded by "), adr_ref("000020")]),
    ]),
  ])
  let inactive_parts = @outline.document_parts(inactive_doc)
  assert_eq(inactive_parts.map(fn(p) { p.section_index }), [3, 2, 1])

  // Active without Decision: Other moves first.
  let no_dec_doc = make_doc(status=@ir.AdrStatus::Accepted, sections=[
    sec(@ir.SectionKind::Status, "Status", [para([txt("Accepted with note")])]),
    sec(@ir.SectionKind::Context, "Context", [para([txt("Ctx")])]),
    sec(@ir.SectionKind::Consequences, "Consequences", [para([txt("Cons")])]),
    sec(@ir.SectionKind::Other("Summary"), "Summary", [para([txt("Sum")])]),
  ])
  let no_dec_parts = @outline.document_parts(no_dec_doc)
  assert_eq(no_dec_parts.map(fn(p) { p.section_index }), [4, 3, 2, 1])

  // Inactive without Decision: Status first, then Other.
  let both_doc = make_doc(status=@ir.AdrStatus::Custom("Deprecated"), sections=[
    sec(@ir.SectionKind::Context, "Context", [para([txt("Ctx")])]),
    sec(@ir.SectionKind::Other("Notes"), "Notes", [para([txt("N")])]),
    sec(@ir.SectionKind::Status, "Status", [para([txt("Deprecated in 2026")])]),
  ])
  let both_parts = @outline.document_parts(both_doc)
  assert_eq(both_parts.map(fn(p) { p.section_index }), [3, 2, 1])
}

///|
test "document_parts promotes alternatives H3 at end and in middle of Decision" {
  // Promoted H3 at the end of Decision, containing an H4 that stays in scope.
  let end_doc = make_doc(sections=[
    sec(@ir.SectionKind::Context, "Context", [para([txt("Background")])]),
    sec(@ir.SectionKind::Decision, "Decision", [
      para([txt("Lede")]),
      h3("1. Main rule"),
      para([txt("Rule body")]),
      h3("検討した代替案"),
      @ir.Block::BulletList([
        li([strong([txt("案 A:")]), txt("却下。不採用")]),
      ]),
      h4("Extra note"),
      para([txt("Still inside promoted alternatives")]),
    ]),
  ])
  let expected_end : Array[@outline.DocPart] = [
    {
      section_index: 2,
      kind: @ir.SectionKind::Decision,
      heading: [txt("Decision")],
      heading_text: "Decision",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 3, first_h3: 1, }],
    },
    {
      section_index: 2,
      kind: @ir.SectionKind::Alternatives,
      heading: [txt("検討した代替案")],
      heading_text: "検討した代替案",
      promoted_h3: 2,
      ranges: [{ start: 4, end: 7, first_h3: 3, }],
    },
    {
      section_index: 1,
      kind: @ir.SectionKind::Context,
      heading: [txt("Context")],
      heading_text: "Context",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 1, first_h3: 1, }],
    },
  ]
  assert_eq(@outline.document_parts(end_doc), expected_end)

  // Promoted H3 in the middle of Decision splits Decision into two ranges with
  // preserved H3 ordinals; an Alternatives H3 inside Context is not promoted.
  let mid_doc = make_doc(sections=[
    sec(@ir.SectionKind::Context, "Context", [
      h3("Alternatives"),
      para([txt("Stays in Context")]),
    ]),
    sec(@ir.SectionKind::Decision, "Decision", [
      h3("1. First clause"),
      para([txt("First body")]),
      @ir.Block::Heading(
        level=3,
        text=[txt("Alternatives Considered")],
        raw_text=" Alternatives Considered ",
      ),
      para([txt("Option X rejected")]),
      h3("2. Second clause"),
      para([txt("Second body")]),
    ]),
  ])
  let expected_mid : Array[@outline.DocPart] = [
    {
      section_index: 2,
      kind: @ir.SectionKind::Decision,
      heading: [txt("Decision")],
      heading_text: "Decision",
      promoted_h3: 0,
      ranges: [
        { start: 0, end: 2, first_h3: 1, },
        { start: 4, end: 6, first_h3: 3, },
      ],
    },
    {
      section_index: 2,
      kind: @ir.SectionKind::Alternatives,
      heading: [txt("Alternatives Considered")],
      heading_text: "Alternatives Considered",
      promoted_h3: 2,
      ranges: [{ start: 3, end: 4, first_h3: 3, }],
    },
    {
      section_index: 1,
      kind: @ir.SectionKind::Context,
      heading: [txt("Context")],
      heading_text: "Context",
      promoted_h3: 0,
      ranges: [{ start: 0, end: 2, first_h3: 1, }],
    },
  ]
  assert_eq(@outline.document_parts(mid_doc), expected_mid)
}

///|
test "document_parts omits echo-only Status and Date while preserving section_index" {
  let echo_doc = make_doc(status=@ir.AdrStatus::Accepted, date="2026-09-14", sections=[
    sec(@ir.SectionKind::Status, "Status", [para([txt("  ACCEPTED  ")])]),
    sec(@ir.SectionKind::Other("Date"), "Date", [para([txt("2026-09-14")])]),
    sec(@ir.SectionKind::Context, "Context", [para([txt("Background")])]),
    sec(@ir.SectionKind::Decision, "Decision", [para([txt("Choice")])]),
  ])
  let echo_parts = @outline.document_parts(echo_doc)
  assert_eq(echo_parts.length(), 2)
  assert_eq(echo_parts[0].section_index, 4)
  assert_eq(echo_parts[0].kind, @ir.SectionKind::Decision)
  assert_eq(echo_parts[1].section_index, 3)
  assert_eq(echo_parts[1].kind, @ir.SectionKind::Context)

  // Status with additional text or extra blocks is kept; Date with extra text is kept.
  let kept_doc = make_doc(status=@ir.AdrStatus::Accepted, date="2026-09-14", sections=[
    sec(@ir.SectionKind::Status, "Status", [
      para([txt("Accepted (effective immediately)")]),
    ]),
    sec(@ir.SectionKind::Other("Date"), "Date", [
      para([txt("2026-09-14 (revised)")]),
    ]),
    sec(@ir.SectionKind::Decision, "Decision", [para([txt("Choice")])]),
  ])
  let kept_parts = @outline.document_parts(kept_doc)
  assert_eq(kept_parts.map(fn(p) { p.section_index }), [3, 2, 1])

  // Two-block Status where only the first echoes the status word is still kept.
  let two_block_status = make_doc(status=@ir.AdrStatus::Proposed, sections=[
    sec(@ir.SectionKind::Status, "Status", [
      para([txt("proposed")]),
      para([txt("Pending security sign-off")]),
    ]),
    sec(@ir.SectionKind::Decision, "Decision", [para([txt("Choice")])]),
  ])
  assert_eq(
    @outline.document_parts(two_block_status).map(fn(p) { p.section_index }),
    [2, 1],
  )
}

///|
test "consequence_parts turns classified H3 blocks into shared Ledger entries" {
  let blocks : Array[@ir.Block] = [
    h3("Pros"),
    @ir.Block::BulletList([li([txt("Fast")]), li([txt("Deterministic")])]),
    h4("Details"),
    para([txt("Zero runtime overhead")]),
    h3("Risks:"),
    para([txt("Larger binary")]),
    h2("Outer boundary"),
    para([txt("After H2")]),
  ]
  let expected : Array[@outline.ConsequencePart] = [
    @outline.ConsequencePart::Ledger([
      {
        kind: @outline.SlotKind::Pros,
        anchor: @outline.AnchorRef::Heading(1),
        title: [txt("Pros")],
        lead_rest: [],
        body: [
          {
            index: 1,
            block: @ir.Block::BulletList([
              li([txt("Fast")]),
              li([txt("Deterministic")]),
            ]),
            item_numbers: [1, 2],
          },
          { index: 2, block: h4("Details"), item_numbers: [], },
          {
            index: 3,
            block: para([txt("Zero runtime overhead")]),
            item_numbers: [],
          },
        ],
        children: [],
      },
      {
        kind: @outline.SlotKind::Risks,
        anchor: @outline.AnchorRef::Heading(2),
        title: [txt("Risks:")],
        lead_rest: [],
        body: [
          { index: 5, block: para([txt("Larger binary")]), item_numbers: [], },
        ],
        children: [],
      },
    ]),
    @outline.ConsequencePart::Flow({
      index: 6,
      block: h2("Outer boundary"),
      item_numbers: [],
    }),
    @outline.ConsequencePart::Flow({
      index: 7,
      block: para([txt("After H2")]),
      item_numbers: [],
    }),
  ]
  assert_eq(@outline.consequence_parts(blocks), expected)
}

///|
test "consequence_parts turns standalone bold-lead items into Ledger entries and keeps unclassified Flow items" {
  let plain_item = li([txt("General remark")])
  let note_item = li([strong([txt("Note:")]), txt(" Not a slot key")])
  let risk_child = para([txt("Mitigation plan")])
  let blocks : Array[@ir.Block] = [
    para([txt("Summary")]),
    @ir.Block::BulletList([
      li([strong([txt("Pros:")]), txt(" Low latency")]),
      plain_item,
      li([strong([txt("Risks")]), txt("： "), code_inl("oom")], children=[
        risk_child,
      ]),
      note_item,
    ]),
    @ir.Block::OrderedList([
      li([strong([txt("Unknowns:")]), txt(" Cold start")]),
    ]),
  ]
  let expected : Array[@outline.ConsequencePart] = [
    @outline.ConsequencePart::Flow({
      index: 0,
      block: para([txt("Summary")]),
      item_numbers: [],
    }),
    @outline.ConsequencePart::Ledger([
      {
        kind: @outline.SlotKind::Pros,
        anchor: @outline.AnchorRef::ListItem(2, 1),
        title: [txt("Pros")],
        lead_rest: [txt("Low latency")],
        body: [],
        children: [],
      },
      {
        kind: @outline.SlotKind::Risks,
        anchor: @outline.AnchorRef::ListItem(2, 3),
        title: [txt("Risks")],
        lead_rest: [code_inl("oom")],
        body: [],
        children: [risk_child],
      },
    ]),
    @outline.ConsequencePart::Flow({
      index: 1,
      block: @ir.Block::BulletList([plain_item, note_item]),
      item_numbers: [2, 4],
    }),
    @outline.ConsequencePart::Ledger([
      {
        kind: @outline.SlotKind::Unknowns,
        anchor: @outline.AnchorRef::ListItem(3, 1),
        title: [txt("Unknowns")],
        lead_rest: [txt("Cold start")],
        body: [],
        children: [],
      },
    ]),
  ]
  assert_eq(@outline.consequence_parts(blocks), expected)
}

///|
test "consequence_parts moves different-kind lead items out of H3 and keeps same-kind items" {
  let same_kind_item = li([strong([txt("Tradeoffs:")]), txt(" Longer build")])
  let plain_item = li([txt("Plain tradeoff item")])
  let risk_child = para([txt("Watch CI")])
  let blocks : Array[@ir.Block] = [
    h3("Cons / Tradeoffs"),
    @ir.Block::BulletList([
      same_kind_item,
      li([strong([txt("Risks:")]), txt(" Schema drift")], children=[risk_child]),
      plain_item,
      li([strong([txt("Unknowns:")]), txt(" Path limits")]),
    ]),
    para([txt("Closing note under Cons")]),
  ]
  let expected : Array[@outline.ConsequencePart] = [
    @outline.ConsequencePart::Ledger([
      {
        kind: @outline.SlotKind::ConsTradeoffs,
        anchor: @outline.AnchorRef::Heading(1),
        title: [txt("Cons / Tradeoffs")],
        lead_rest: [],
        body: [
          {
            index: 1,
            block: @ir.Block::BulletList([same_kind_item, plain_item]),
            item_numbers: [1, 3],
          },
          {
            index: 2,
            block: para([txt("Closing note under Cons")]),
            item_numbers: [],
          },
        ],
        children: [],
      },
      {
        kind: @outline.SlotKind::Risks,
        anchor: @outline.AnchorRef::ListItem(2, 2),
        title: [txt("Risks")],
        lead_rest: [txt("Schema drift")],
        body: [],
        children: [risk_child],
      },
      {
        kind: @outline.SlotKind::Unknowns,
        anchor: @outline.AnchorRef::ListItem(2, 4),
        title: [txt("Unknowns")],
        lead_rest: [txt("Path limits")],
        body: [],
        children: [],
      },
    ]),
  ]
  assert_eq(@outline.consequence_parts(blocks), expected)
}

///|
test "consequence_parts leaves unclassified H3 as Flow and drops H3 when all content moves out" {
  let blocks : Array[@ir.Block] = [
    h3("Migration Notes"),
    para([txt("Run migration script")]),
    // Classified H3 with no content to begin with is still emitted.
    h3("Pros"),
    // Classified H3 whose entire content moves out is dropped.
    h3("Cons"),
    @ir.Block::BulletList([
      li([strong([txt("Risks:")]), txt(" Only moved risk")]),
    ]),
    h3("Unknowns"),
    para([txt("Open question")]),
  ]
  let expected : Array[@outline.ConsequencePart] = [
    @outline.ConsequencePart::Flow({
      index: 0,
      block: h3("Migration Notes"),
      item_numbers: [],
    }),
    @outline.ConsequencePart::Flow({
      index: 1,
      block: para([txt("Run migration script")]),
      item_numbers: [],
    }),
    @outline.ConsequencePart::Ledger([
      {
        kind: @outline.SlotKind::Pros,
        anchor: @outline.AnchorRef::Heading(2),
        title: [txt("Pros")],
        lead_rest: [],
        body: [],
        children: [],
      },
      {
        kind: @outline.SlotKind::Risks,
        anchor: @outline.AnchorRef::ListItem(5, 1),
        title: [txt("Risks")],
        lead_rest: [txt("Only moved risk")],
        body: [],
        children: [],
      },
      {
        kind: @outline.SlotKind::Unknowns,
        anchor: @outline.AnchorRef::Heading(4),
        title: [txt("Unknowns")],
        lead_rest: [],
        body: [
          { index: 6, block: para([txt("Open question")]), item_numbers: [], },
        ],
        children: [],
      },
    ]),
  ]
  assert_eq(@outline.consequence_parts(blocks), expected)
}

///|
test "consequence_parts preserves every authored block and item without loss or duplication" {
  let kept_plain = li([txt("Unclassified bullet")])
  let kept_same = li([strong([txt("Benefits:")]), txt(" Small diff")])
  let blocks : Array[@ir.Block] = [
    para([txt("Intro")]),
    h3("Pros"),
    @ir.Block::BulletList([
      kept_same,
      li([strong([txt("Revisit Threshold:")]), txt(" Latency > 100ms")]),
    ]),
    @ir.Block::OrderedList([
      li([strong([txt("Unknowns:")]), txt(" Cache hit rate")]),
      kept_plain,
    ]),
  ]
  let parts = @outline.consequence_parts(blocks)
  let expected : Array[@outline.ConsequencePart] = [
    @outline.ConsequencePart::Flow({
      index: 0,
      block: para([txt("Intro")]),
      item_numbers: [],
    }),
    @outline.ConsequencePart::Ledger([
      {
        kind: @outline.SlotKind::Pros,
        anchor: @outline.AnchorRef::Heading(1),
        title: [txt("Pros")],
        lead_rest: [],
        body: [
          {
            index: 2,
            block: @ir.Block::BulletList([kept_same]),
            item_numbers: [1],
          },
          {
            index: 3,
            block: @ir.Block::OrderedList([kept_plain]),
            item_numbers: [2],
          },
        ],
        children: [],
      },
      {
        kind: @outline.SlotKind::RevisitThreshold,
        anchor: @outline.AnchorRef::ListItem(3, 2),
        title: [txt("Revisit Threshold")],
        lead_rest: [txt("Latency > 100ms")],
        body: [],
        children: [],
      },
      {
        kind: @outline.SlotKind::Unknowns,
        anchor: @outline.AnchorRef::ListItem(4, 1),
        title: [txt("Unknowns")],
        lead_rest: [txt("Cache hit rate")],
        body: [],
        children: [],
      },
    ]),
  ]
  assert_eq(parts, expected)
}

///|
test "slot_item_texts extracts trimmed plain text across lists paragraphs code and tables" {
  let blocks : Array[@ir.Block] = [
    h3("Ignored heading"),
    para([txt("  Paragraph "), code_inl("x"), txt("  ")]),
    para([txt("   ")]),
    @ir.Block::BulletList([
      li([txt("  Outer item  ")], children=[
        @ir.Block::BulletList([li([txt("Nested A")]), li([txt("  ")])]),
        @ir.Block::OrderedList([
          li([
            strong([txt("Nested B")]),
            txt(" "),
            link_inl("Docs", "https://example.com"),
          ]),
        ]),
      ]),
    ]),
    @ir.Block::CodeBlock(lang="sh", code="  echo ok  "),
    @ir.Block::CodeBlock(lang="sh", code="   "),
    @ir.Block::Table(headers=[[txt("Metric")], [txt("Limit")]], rows=[
      [[txt("  Latency  ")], [txt("500 ms")]],
      [[txt("   ")], [txt("")]],
      [[txt("Memory")], [code_inl("64 MiB")]],
    ]),
  ]
  assert_eq(@outline.slot_item_texts(blocks), [
    "Paragraph x", "Outer item", "Nested A", "Nested B Docs", "echo ok", "Latency / 500 ms",
    "Memory / 64 MiB",
  ])
  assert_eq(@outline.slot_item_texts([]), [])
}

///|
test "locate_text prioritizes Consequences then Context then Evidence and resolves anchors" {
  let sections : Array[@ir.Section] = [
    sec(@ir.SectionKind::Decision, "Decision", [
      para([txt("shared token only-in-decision")]),
    ]),
    sec(@ir.SectionKind::Evidence, "Evidence", [
      para([txt("ctx-and-ev only-in-ev")]),
    ]),
    sec(@ir.SectionKind::Context, "Context", [
      para([txt("Before H3 context")]),
      h3("Context H3"),
      para([txt("shared token ctx-and-ev")]),
    ]),
    sec(@ir.SectionKind::Consequences, "Consequences", [
      para([txt("Top-level before H3")]),
      h3("Risks"),
      h4("Subgroup"),
      para([txt("shared token under H3")]),
      @ir.Block::BulletList([
        li([txt("First bullet")]),
        li([txt("Second bullet")], children=[
          @ir.Block::BulletList([li([txt("Deep nested phrase")])]),
        ]),
      ]),
    ]),
  ]

  // Empty text and absent text return None; non-searched sections are skipped.
  assert_eq(@outline.locate_text(sections, ""), None)
  assert_eq(@outline.locate_text(sections, "does not exist"), None)
  assert_eq(@outline.locate_text(sections, "only-in-decision"), None)

  // Consequences beats Context (and Decision); paragraph below H3+H4 reports H3.
  assert_eq(
    @outline.locate_text(sections, "shared token"),
    Some({ section_index: 4, anchor: Some(@outline.AnchorRef::Heading(1)), }),
  )

  // Paragraph before any H3 reports anchor None.
  assert_eq(
    @outline.locate_text(sections, "Top-level before H3"),
    Some({ section_index: 4, anchor: None, }),
  )

  // Top-level list item and nested list item both report the top-level item.
  assert_eq(
    @outline.locate_text(sections, "First bullet"),
    Some({ section_index: 4, anchor: Some(@outline.AnchorRef::ListItem(5, 1)), }),
  )
  assert_eq(
    @outline.locate_text(sections, "Deep nested phrase"),
    Some({ section_index: 4, anchor: Some(@outline.AnchorRef::ListItem(5, 2)), }),
  )

  // Context beats Evidence; Evidence matches when absent from Consequences and Context.
  assert_eq(
    @outline.locate_text(sections, "ctx-and-ev"),
    Some({ section_index: 3, anchor: Some(@outline.AnchorRef::Heading(1)), }),
  )
  assert_eq(
    @outline.locate_text(sections, "only-in-ev"),
    Some({ section_index: 2, anchor: None, }),
  )
}

///|
test "related_rows unions sources applies priority sorts and excludes self ID" {
  let dep_child = para([txt("Extra rationale")])
  let doc = make_doc(
    doc_title_h1=Some("ADR-000013: Single continuous layout"),
    supersedes=["000008", "000002", "000013"],
    depends_on=["000007", "000002", "000003", "000013"],
    adr_refs=["000011", "000003", "000001", "000013"],
    sections=[
      sec(@ir.SectionKind::Related, "Related ADRs", [
        @ir.Block::BulletList([
          li([adr_ref("000007"), txt("（契約）：前提条件")], children=[
            dep_child,
          ]),
          li([adr_ref("000005"), txt("：表のみ参照")]),
          li([adr_ref("000013"), txt("：自己参照")]),
        ]),
      ]),
    ],
  )
  let expected : Array[@outline.RelatedRow] = [
    {
      id: "000002",
      relation: @outline.Relation::Supersedes,
      qualifier: "",
      description: [],
      children: [],
    },
    {
      id: "000008",
      relation: @outline.Relation::Supersedes,
      qualifier: "",
      description: [],
      children: [],
    },
    {
      id: "000003",
      relation: @outline.Relation::DependsOn,
      qualifier: "",
      description: [],
      children: [],
    },
    {
      id: "000007",
      relation: @outline.Relation::DependsOn,
      qualifier: "契約",
      description: [txt("前提条件")],
      children: [dep_child],
    },
    {
      id: "000001",
      relation: @outline.Relation::Mentioned,
      qualifier: "",
      description: [],
      children: [],
    },
    {
      id: "000005",
      relation: @outline.Relation::Mentioned,
      qualifier: "",
      description: [txt("表のみ参照")],
      children: [],
    },
    {
      id: "000011",
      relation: @outline.Relation::Mentioned,
      qualifier: "",
      description: [],
      children: [],
    },
  ]
  assert_eq(@outline.related_rows(doc), expected)
}

///|
test "related_rows copies qualifier description and children for multi-ID rows" {
  let shared_child = para([txt("Shared detail")])
  let later_child = para([txt("Should not overwrite")])
  let doc = make_doc(
    doc_title_h1=Some("adr 000042 Space ID form"),
    depends_on=["000006"],
    adr_refs=["000042"],
    sections=[
      sec(@ir.SectionKind::Related, "Related ADRs", [
        @ir.Block::BulletList([
          li(
            [
              adr_ref("000003"),
              txt("・"),
              adr_ref("000006"),
              txt("（基礎）：共通設計"),
            ],
            children=[shared_child],
          ),
          li([adr_ref("000003"), txt("（後続）：上書きされない")], children=[
            later_child,
          ]),
        ]),
      ]),
    ],
  )
  let expected : Array[@outline.RelatedRow] = [
    {
      id: "000006",
      relation: @outline.Relation::DependsOn,
      qualifier: "基礎",
      description: [txt("共通設計")],
      children: [shared_child],
    },
    {
      id: "000003",
      relation: @outline.Relation::Mentioned,
      qualifier: "基礎",
      description: [txt("共通設計")],
      children: [shared_child],
    },
  ]
  assert_eq(@outline.related_rows(doc), expected)
}

///|
test "ref_table treats LabeledAdrRef like AdrRef for id, qualifier, and description" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::BulletList([
      li([
        @ir.Inline::LabeledAdrRef(id="000007", label="ADR-000007"),
        txt(" (contract): Core rule."),
      ]),
      li([
        @ir.Inline::LabeledAdrRef(id="000003", label="Core"),
        txt("・"),
        adr_ref("000006"),
        txt("（基礎）：共通設計"),
      ]),
      li([txt("Plain leftover item")]),
    ]),
  ]
  let expected : @outline.RefTable = {
    block_index: 0,
    rows: [
      {
        anchor: @outline.AnchorRef::ListItem(1, 1),
        ids: ["000007"],
        qualifier: "contract",
        description: [txt("Core rule.")],
      },
      {
        anchor: @outline.AnchorRef::ListItem(1, 2),
        ids: ["000003", "000006"],
        qualifier: "基礎",
        description: [txt("共通設計")],
      },
    ],
    leftovers: [3],
  }
  assert_eq(@outline.ref_table(blocks), Some(expected))
}

///|
test "related_rows treats LabeledAdrRef like AdrRef and merges with frontmatter edges" {
  let dep_child = para([txt("Extra rationale")])
  let labeled_doc = make_doc(
    doc_title_h1=Some("ADR-000014: Self"),
    supersedes=["000002"],
    depends_on=["000007", "000014"],
    adr_refs=["000005", "000007", "000014"],
    sections=[
      sec(@ir.SectionKind::Related, "Related ADRs", [
        @ir.Block::BulletList([
          li(
            [
              @ir.Inline::LabeledAdrRef(id="000007", label="Core Contract"),
              txt(" (binding): Must hold."),
            ],
            children=[dep_child],
          ),
          li([
            @ir.Inline::LabeledAdrRef(id="000005", label="adr-000005#sec"),
            txt(": Mentioned with label."),
          ]),
          li([
            @ir.Inline::LabeledAdrRef(id="000014", label="Self Ref"),
            txt(": Self excluded."),
          ]),
        ]),
      ]),
    ],
  )
  let plain_doc = make_doc(
    doc_title_h1=Some("ADR-000014: Self"),
    supersedes=["000002"],
    depends_on=["000007", "000014"],
    adr_refs=["000005", "000007", "000014"],
    sections=[
      sec(@ir.SectionKind::Related, "Related ADRs", [
        @ir.Block::BulletList([
          li([adr_ref("000007"), txt(" (binding): Must hold.")], children=[
            dep_child,
          ]),
          li([adr_ref("000005"), txt(": Mentioned with label.")]),
          li([adr_ref("000014"), txt(": Self excluded.")]),
        ]),
      ]),
    ],
  )
  let expected : Array[@outline.RelatedRow] = [
    {
      id: "000002",
      relation: @outline.Relation::Supersedes,
      qualifier: "",
      description: [],
      children: [],
    },
    {
      id: "000007",
      relation: @outline.Relation::DependsOn,
      qualifier: "binding",
      description: [txt("Must hold.")],
      children: [dep_child],
    },
    {
      id: "000005",
      relation: @outline.Relation::Mentioned,
      qualifier: "",
      description: [txt("Mentioned with label.")],
      children: [],
    },
  ]
  assert_eq(@outline.related_rows(labeled_doc), expected)
  assert_eq(
    @outline.related_rows(labeled_doc),
    @outline.related_rows(plain_doc),
  )
}
