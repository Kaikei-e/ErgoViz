///|
fn txt(s : String) -> @ir.Inline {
  @ir.Inline::Text(s)
}

///|
fn strong(inlines : Array[@ir.Inline]) -> @ir.Inline {
  @ir.Inline::Strong(inlines)
}

///|
fn code_inl(s : String) -> @ir.Inline {
  @ir.Inline::Code(s)
}

///|
fn adr_ref(id : String) -> @ir.Inline {
  @ir.Inline::AdrRef(id)
}

///|
fn link_inl(label : String, url : String) -> @ir.Inline {
  @ir.Inline::Link(text=[txt(label)], url~)
}

///|
fn h3(title : String) -> @ir.Block {
  @ir.Block::Heading(level=3, text=[txt(title)], raw_text=title)
}

///|
fn h4(title : String) -> @ir.Block {
  @ir.Block::Heading(level=4, text=[txt(title)], raw_text=title)
}

///|
fn h2(title : String) -> @ir.Block {
  @ir.Block::Heading(level=2, text=[txt(title)], raw_text=title)
}

///|
fn li(
  inlines : Array[@ir.Inline],
  children~ : Array[@ir.Block] = [],
) -> @ir.ListItem {
  { inlines, children, }
}

///|
test "split_lead form (a): trailing delimiter inside Strong" {
  let item_jp = li([strong([txt("方針。")]), txt(" 本文を保持する")])
  assert_eq(
    @outline.split_lead(item_jp),
    Some({
      key: "方針",
      lead: [txt("方針")],
      rest: [txt("本文を保持する")],
    }),
  )

  let item_colon = li([
    strong([txt("Key "), code_inl("x"), txt("：")]),
    txt(" "),
    code_inl("val"),
  ])
  assert_eq(
    @outline.split_lead(item_colon),
    Some({
      key: "Key x",
      lead: [txt("Key "), code_inl("x")],
      rest: [code_inl("val")],
    }),
  )

  let item_ascii = li([strong([txt("Rule:")]), txt("  keep exact text")])
  assert_eq(
    @outline.split_lead(item_ascii),
    Some({ key: "Rule", lead: [txt("Rule")], rest: [txt("keep exact text")], }),
  )

  let item_dot = li([strong([txt("Scope.")]), txt(" Single ADR.")])
  assert_eq(
    @outline.split_lead(item_dot),
    Some({ key: "Scope", lead: [txt("Scope")], rest: [txt("Single ADR.")], }),
  )
}

///|
test "split_lead form (a) rejects double delimiter and delimiter-only Strong" {
  assert_eq(
    @outline.split_lead(li([strong([txt("Wait...")]), txt(" text")])),
    None,
  )
  assert_eq(
    @outline.split_lead(li([strong([txt("Key::")]), txt(" text")])),
    None,
  )
  assert_eq(@outline.split_lead(li([strong([txt("：")]), txt(" text")])), None)
}

///|
test "split_lead form (b): delimiter at start of following Text" {
  let item = li([strong([txt("リード")]), txt("： 説明文")])
  assert_eq(
    @outline.split_lead(item),
    Some({
      key: "リード",
      lead: [txt("リード")],
      rest: [txt("説明文")],
    }),
  )

  let item_ascii = li([
    strong([txt("Option A")]),
    txt(":   "),
    code_inl("pkg/a.go:10"),
  ])
  assert_eq(
    @outline.split_lead(item_ascii),
    Some({
      key: "Option A",
      lead: [txt("Option A")],
      rest: [code_inl("pkg/a.go:10")],
    }),
  )

  let item_period = li([strong([txt("Note")]), txt(". Body text")])
  assert_eq(
    @outline.split_lead(item_period),
    Some({ key: "Note", lead: [txt("Note")], rest: [txt("Body text")], }),
  )

  // Space before colon is not form (b).
  assert_eq(
    @outline.split_lead(li([strong([txt("Key")]), txt(" : spaced")])),
    None,
  )
}

///|
test "split_lead form (c): standalone Strong with child blocks" {
  let item = li([strong([txt("案 A（棄却）")]), txt("   ")], children=[
    @ir.Block::Paragraph([txt("理由本文")]),
  ])
  assert_eq(
    @outline.split_lead(item),
    Some({
      key: "案 A（棄却）",
      lead: [txt("案 A（棄却）")],
      rest: [],
    }),
  )

  // Without child blocks, standalone Strong must return None.
  assert_eq(@outline.split_lead(li([strong([txt("案 A（棄却）")])])), None)
}

///|
test "split_lead form (e): Strong then parenthetical followed by colon" {
  let item_jp = li([
    strong([txt("案 A")]),
    txt("（棄却）：コストが高い"),
  ])
  assert_eq(
    @outline.split_lead(item_jp),
    Some({
      key: "案 A",
      lead: [txt("案 A")],
      rest: [txt("（棄却）：コストが高い")],
    }),
  )

  let item_en = li([strong([txt("Option B")]), txt(" (adopted): lowest risk")])
  assert_eq(
    @outline.split_lead(item_en),
    Some({
      key: "Option B",
      lead: [txt("Option B")],
      rest: [txt("(adopted): lowest risk")],
    }),
  )

  // Parenthetical not followed immediately by colon must be rejected.
  assert_eq(
    @outline.split_lead(
      li([strong([txt("案 A")]), txt("（棄却）なので不採用")]),
    ),
    None,
  )
}

///|
test "split_lead rejects non-Strong start and undelimited Strong prose" {
  assert_eq(
    @outline.split_lead(li([txt("plain "), strong([txt("Key:")])])),
    None,
  )
  assert_eq(
    @outline.split_lead(
      li([strong([txt("Strong phrase")]), txt(" continues prose")]),
    ),
    None,
  )
  assert_eq(@outline.split_lead(li([])), None)
}

///|
test "verdict_of recognizes all Rejected and Adopted markers on lead" {
  let rejected_tokens = [
    "棄却", "不採用", "却下", "rejected", "Rejected",
  ]
  for tok in rejected_tokens {
    let (v, title, rest) = @outline.verdict_of(
      [txt("案 A（" + tok + "）")],
      [txt("理由")],
    )
    assert_eq(v, @outline.Verdict::Rejected)
    assert_eq(title, [txt("案 A")])
    assert_eq(rest, [txt("理由")])
  }

  let adopted_tokens = ["採用", "adopted", "Adopted", "chosen", "Chosen"]
  for tok in adopted_tokens {
    let (v, title, rest) = @outline.verdict_of(
      [txt("Option B (" + tok + ")")],
      [txt("reason")],
    )
    assert_eq(v, @outline.Verdict::Adopted)
    assert_eq(title, [txt("Option B")])
    assert_eq(rest, [txt("reason")])
  }
}

///|
test "verdict_of handles compound dot-separated markers and negative examples" {
  let (v1, t1, r1) = @outline.verdict_of(
    [txt("案 A（旧草案・棄却）")],
    [txt("詳細")],
  )
  assert_eq(v1, @outline.Verdict::Rejected)
  assert_eq(t1, [txt("案 A")])
  assert_eq(r1, [txt("詳細")])

  // Prose containing nested parens and the word 採用 must stay Unmarked.
  let orig_lead = [txt("案 B（3 案を比較し (b) を採用）")]
  let orig_rest = [txt("詳細")]
  let (v2, t2, r2) = @outline.verdict_of(orig_lead, orig_rest)
  assert_eq(v2, @outline.Verdict::Unmarked)
  assert_eq(t2, orig_lead)
  assert_eq(r2, orig_rest)
}

///|
test "verdict_of handles form (e) marker at start of rest" {
  let (v1, t1, r1) = @outline.verdict_of([txt("案 A")], [
    txt("（棄却）：コスト増"),
  ])
  assert_eq(v1, @outline.Verdict::Rejected)
  assert_eq(t1, [txt("案 A")])
  assert_eq(r1, [txt("コスト増")])

  let (v2, t2, r2) = @outline.verdict_of([txt("Option B")], [
    txt("(v2・Adopted): "),
    code_inl("src/a.mbt"),
  ])
  assert_eq(v2, @outline.Verdict::Adopted)
  assert_eq(t2, [txt("Option B")])
  assert_eq(r2, [code_inl("src/a.mbt")])

  // Non-verdict parenthetical at start of rest leaves everything unchanged.
  let (v3, t3, r3) = @outline.verdict_of([txt("案 C")], [
    txt("（補足）：詳細"),
  ])
  assert_eq(v3, @outline.Verdict::Unmarked)
  assert_eq(t3, [txt("案 C")])
  assert_eq(r3, [txt("（補足）：詳細")])
}

///|
test "is_code_citation accepts valid citations and rejects invalid forms" {
  assert_eq(
    @outline.is_code_citation("core/node/config.go:69-87,173-281"),
    true,
  )
  assert_eq(@outline.is_code_citation("pkg/a.go:35"), true)
  assert_eq(@outline.is_code_citation("a.go:1"), true)
  assert_eq(@outline.is_code_citation("dir/Makefile:12-20"), true)
  assert_eq(@outline.is_code_citation("src/x.mbt:1,2,3-5"), true)

  assert_eq(@outline.is_code_citation(":35"), false)
  assert_eq(@outline.is_code_citation("a.go"), false)
  assert_eq(@outline.is_code_citation("a b.go:3"), false)
  assert_eq(@outline.is_code_citation("foo:bar"), false)
  assert_eq(@outline.is_code_citation("foo:35"), false)
  assert_eq(@outline.is_code_citation("a.go:"), false)
  assert_eq(@outline.is_code_citation("a.go:10-"), false)
  assert_eq(@outline.is_code_citation("a.go:10,"), false)
  assert_eq(@outline.is_code_citation("a.go:10--20"), false)
  assert_eq(@outline.is_code_citation(""), false)
}

///|
test "citation_counts recursively counts code citations and links across blocks" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Paragraph([
      code_inl("pkg/a.go:10"),
      txt(" and "),
      code_inl("not_a_citation"),
      txt(" and "),
      link_inl("Spec", "https://example.com/spec"),
    ]),
    @ir.Block::BulletList([
      li(
        [
          @ir.Inline::Link(
            text=[code_inl("src/b.mbt:4-9")],
            url="https://example.com/b",
          ),
        ],
        children=[
          @ir.Block::OrderedList([li([strong([code_inl("dir/c.rs:1,5")])])]),
        ],
      ),
    ]),
    @ir.Block::Table(headers=[[code_inl("tbl/h.go:1")]], rows=[
      [[link_inl("Row", "https://example.com/r")]],
    ]),
    @ir.Block::CodeBlock(lang="go", code="pkg/ignored.go:1"),
  ]
  assert_eq(@outline.citation_counts(blocks), (4, 3))
}

///|
test "decision_items uses H3 headings when >= 2 H3s exist" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Paragraph([txt("Intro "), adr_ref("000099")]),
    h3("1. First Decision"),
    @ir.Block::BulletList([
      li([txt("See "), adr_ref("000001"), txt(" and "), code_inl("a")], children=[
        @ir.Block::BulletList([
          li([adr_ref("000002"), txt(" dup "), adr_ref("000001")]),
        ]),
      ]),
      li([code_inl("b")]),
    ]),
    h4("Sub-detail"),
    @ir.Block::CodeBlock(lang="text", code="hello"),
    h3("2. Second Decision"),
    @ir.Block::Paragraph([adr_ref("000003")]),
    h2("Stop boundary"),
    @ir.Block::Paragraph([adr_ref("000004"), code_inl("outside")]),
  ]
  assert_eq(@outline.decision_items(blocks), [
    {
      anchor: @outline.AnchorRef::Heading(1),
      title: "1. First Decision",
      item_count: 3,
      refs: ["000001", "000002"],
      code_count: 3,
    },
    {
      anchor: @outline.AnchorRef::Heading(2),
      title: "2. Second Decision",
      item_count: 0,
      refs: ["000003"],
      code_count: 0,
    },
  ])
}

///|
test "decision_items falls back to first majority bold-lead list with >= 2 items" {
  let blocks : Array[@ir.Block] = [
    h3("Only One H3"),
    @ir.Block::BulletList([
      li([txt("Plain bullet 1")]),
      li([txt("Plain bullet 2")]),
    ]),
    @ir.Block::OrderedList([
      li(
        [
          strong([txt("項目 A：")]),
          adr_ref("000006"),
          txt(" "),
          code_inl("csp"),
        ],
        children=[
          @ir.Block::BulletList([
            li([txt("Sub 1 "), adr_ref("000009")]),
            li([txt("Sub 2 "), adr_ref("000006")]),
          ]),
        ],
      ),
      li([strong([txt("項目 B")]), txt("：説明のみ")]),
      li([txt("非太字項目 "), code_inl("x")]),
    ]),
  ]
  assert_eq(@outline.decision_items(blocks), [
    {
      anchor: @outline.AnchorRef::ListItem(3, 1),
      title: "項目 A",
      item_count: 2,
      refs: ["000006", "000009"],
      code_count: 1,
    },
    {
      anchor: @outline.AnchorRef::ListItem(3, 2),
      title: "項目 B",
      item_count: 0,
      refs: [],
      code_count: 0,
    },
    {
      anchor: @outline.AnchorRef::ListItem(3, 3),
      title: "非太字項目 x",
      item_count: 0,
      refs: [],
      code_count: 1,
    },
  ])
}

///|
test "decision_items returns empty when no H3 >= 2 and no qualifying list" {
  let single_item_list : Array[@ir.Block] = [
    @ir.Block::BulletList([li([strong([txt("Only:")]), txt(" one item")])]),
  ]
  assert_eq(@outline.decision_items(single_item_list), [])

  // Exactly half (1 of 2) is NOT more than half.
  let half_list : Array[@ir.Block] = [
    @ir.Block::BulletList([
      li([strong([txt("A:")]), txt(" lead")]),
      li([txt("Plain item")]),
    ]),
  ]
  assert_eq(@outline.decision_items(half_list), [])
}

///|
test "option_lists extracts multiple lists, verdicts, and non-lead fallback items" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Paragraph([txt("Considered alternatives:")]),
    @ir.Block::OrderedList([
      li([strong([txt("案 A（棄却）：")]), txt("移行コスト大")]),
      li([strong([txt("案 B")]), txt("（採用）：既存構造を活用")]),
      li([txt("補足メモ")]),
    ]),
    @ir.Block::BulletList([li([txt("not a lead 1")]), li([txt("not a lead 2")])]),
    @ir.Block::BulletList([
      li([strong([txt("Alt X (rejected)")]), txt(": too slow")]),
      li([strong([txt("Alt Y (chosen)")]), txt(": deterministic")]),
    ]),
  ]
  assert_eq(@outline.option_lists(blocks), [
    {
      block_index: 1,
      ordered: true,
      items: [
        {
          index: 1,
          title: [txt("案 A")],
          verdict: @outline.Verdict::Rejected,
          rest: [txt("移行コスト大")],
          children: [],
          sub_options: [],
        },
        {
          index: 2,
          title: [txt("案 B")],
          verdict: @outline.Verdict::Adopted,
          rest: [txt("既存構造を活用")],
          children: [],
          sub_options: [],
        },
        {
          index: 3,
          title: [],
          verdict: @outline.Verdict::Unmarked,
          rest: [txt("補足メモ")],
          children: [],
          sub_options: [],
        },
      ],
    },
    {
      block_index: 3,
      ordered: false,
      items: [
        {
          index: 1,
          title: [txt("Alt X")],
          verdict: @outline.Verdict::Rejected,
          rest: [txt("too slow")],
          children: [],
          sub_options: [],
        },
        {
          index: 2,
          title: [txt("Alt Y")],
          verdict: @outline.Verdict::Adopted,
          rest: [txt("deterministic")],
          children: [],
          sub_options: [],
        },
      ],
    },
  ])
}

///|
test "option_lists promotes first qualifying child list to sub_options one level only" {
  let deep_nested = @ir.Block::BulletList([
    li([strong([txt("Deep 1:")]), txt(" stays in children")]),
    li([strong([txt("Deep 2:")]), txt(" stays in children")]),
  ])
  let blocks : Array[@ir.Block] = [
    @ir.Block::BulletList([
      li([strong([txt("案 1（採用）")])], children=[
        @ir.Block::Paragraph([txt("概要段落")]),
        @ir.Block::BulletList([
          li([strong([txt("(a) 案（棄却）：")]), txt("不可")], children=[
            deep_nested,
          ]),
          li([strong([txt("(b) 案（採用）：")]), txt("採用")]),
        ]),
        @ir.Block::Paragraph([txt("後続段落")]),
      ]),
      li([strong([txt("案 2（棄却）：")]), txt("却下理由")]),
    ]),
  ]
  assert_eq(@outline.option_lists(blocks), [
    {
      block_index: 0,
      ordered: false,
      items: [
        {
          index: 1,
          title: [txt("案 1")],
          verdict: @outline.Verdict::Adopted,
          rest: [],
          children: [
            @ir.Block::Paragraph([txt("概要段落")]),
            @ir.Block::Paragraph([txt("後続段落")]),
          ],
          sub_options: [
            {
              index: 1,
              title: [txt("(a) 案")],
              verdict: @outline.Verdict::Rejected,
              rest: [txt("不可")],
              children: [deep_nested],
              sub_options: [],
            },
            {
              index: 2,
              title: [txt("(b) 案")],
              verdict: @outline.Verdict::Adopted,
              rest: [txt("採用")],
              children: [],
              sub_options: [],
            },
          ],
        },
        {
          index: 2,
          title: [txt("案 2")],
          verdict: @outline.Verdict::Rejected,
          rest: [txt("却下理由")],
          children: [],
          sub_options: [],
        },
      ],
    },
  ])
}

///|
test "option_lists does not promote child list with fewer than 2 lead matches" {
  let single_child_list = @ir.Block::BulletList([
    li([strong([txt("Only sub:")]), txt(" not >= 2")]),
  ])
  let blocks : Array[@ir.Block] = [
    @ir.Block::BulletList([
      li([strong([txt("案 A：")]), txt("説明")], children=[
        single_child_list,
      ]),
      li([strong([txt("案 B：")]), txt("説明")]),
    ]),
  ]
  let res = @outline.option_lists(blocks)
  assert_eq(res.length(), 1)
  assert_eq(res[0].items[0].sub_options, [])
  assert_eq(res[0].items[0].children, [single_child_list])
}

///|
test "evidence_groups uses H3 headings even with a single H3" {
  let blocks : Array[@ir.Block] = [
    h3("Codebase Audit"),
    @ir.Block::BulletList([
      li([
        code_inl("core/node/config.go:69-87"),
        txt(" "),
        code_inl("plain_code"),
        txt(" "),
        link_inl("Docs", "https://example.com"),
        txt(" "),
        adr_ref("000003"),
        txt(" "),
        adr_ref("000003"),
      ]),
      li([adr_ref("000006")]),
    ]),
  ]
  assert_eq(@outline.evidence_groups(blocks), [
    {
      anchor: @outline.AnchorRef::Heading(1),
      title: "Codebase Audit",
      item_count: 2,
      code_refs: 1,
      links: 1,
      adr_refs: 2,
    },
  ])
}

///|
test "evidence_groups falls back to first majority bold-lead list" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Paragraph([txt("Evidence summary")]),
    @ir.Block::BulletList([
      li(
        [
          strong([txt("実装確認：")]),
          code_inl("src/a.mbt:12-20"),
          txt(" "),
          link_inl("PR", "https://example.com/pr"),
        ],
        children=[
          @ir.Block::BulletList([
            li([code_inl("src/b.mbt:3"), txt(" "), adr_ref("000009")]),
          ]),
        ],
      ),
      li([
        strong([txt("基準：")]),
        adr_ref("000006"),
        txt(" "),
        adr_ref("000006"),
      ]),
    ]),
  ]
  assert_eq(@outline.evidence_groups(blocks), [
    {
      anchor: @outline.AnchorRef::ListItem(2, 1),
      title: "実装確認",
      item_count: 1,
      code_refs: 2,
      links: 1,
      adr_refs: 1,
    },
    {
      anchor: @outline.AnchorRef::ListItem(2, 2),
      title: "基準",
      item_count: 0,
      code_refs: 0,
      links: 0,
      adr_refs: 1,
    },
  ])
}

///|
test "evidence_groups returns empty when no H3 and no majority bold-lead list" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Paragraph([code_inl("src/a.mbt:1")]),
    @ir.Block::BulletList([li([txt("Plain bullet")])]),
  ]
  assert_eq(@outline.evidence_groups(blocks), [])
}

///|
test "ref_table parses single, multi-id, inline-spanning qualifier, and leftovers" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Paragraph([txt("Related ADRs:")]),
    @ir.Block::BulletList([
      li([
        adr_ref("000009"),
        txt("（"),
        code_inl("depends-on"),
        txt("）： 5 レンズ構成の前提"),
      ]),
      li([
        adr_ref("000003"),
        txt("・"),
        adr_ref("000006"),
        txt("：基本契約"),
      ]),
      li([
        adr_ref("000001"),
        txt(", "),
        adr_ref("000002"),
        txt(" (supersedes): "),
        code_inl("old"),
      ]),
      li([txt("関連する外部メモ（非ADR項目）")]),
      li([adr_ref("000011"), txt(" はコロン無しなので leftover")]),
    ]),
  ]
  assert_eq(
    @outline.ref_table(blocks),
    Some({
      block_index: 1,
      rows: [
        {
          anchor: @outline.AnchorRef::ListItem(2, 1),
          ids: ["000009"],
          qualifier: "depends-on",
          description: [txt("5 レンズ構成の前提")],
        },
        {
          anchor: @outline.AnchorRef::ListItem(2, 2),
          ids: ["000003", "000006"],
          qualifier: "",
          description: [txt("基本契約")],
        },
        {
          anchor: @outline.AnchorRef::ListItem(2, 3),
          ids: ["000001", "000002"],
          qualifier: "supersedes",
          description: [code_inl("old")],
        },
      ],
      leftovers: [4, 5],
    }),
  )
}

///|
test "ref_table handles Japanese comma separator and nested parens in qualifier" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::OrderedList([
      li([
        adr_ref("000004"),
        txt("、"),
        adr_ref("000005"),
        txt("（部分改訂 (a)）："),
        link_inl("Spec", "https://example.com"),
      ]),
    ]),
  ]
  assert_eq(
    @outline.ref_table(blocks),
    Some({
      block_index: 0,
      rows: [
        {
          anchor: @outline.AnchorRef::ListItem(1, 1),
          ids: ["000004", "000005"],
          qualifier: "部分改訂 (a)",
          description: [link_inl("Spec", "https://example.com")],
        },
      ],
      leftovers: [],
    }),
  )
}

///|
test "ref_table skips non-matching earlier list and returns None if none match" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::BulletList([li([txt("Plain list item")])]),
    @ir.Block::BulletList([li([adr_ref("000001"), txt(": matched")])]),
  ]
  assert_eq(
    @outline.ref_table(blocks),
    Some({
      block_index: 1,
      rows: [
        {
          anchor: @outline.AnchorRef::ListItem(2, 1),
          ids: ["000001"],
          qualifier: "",
          description: [txt("matched")],
        },
      ],
      leftovers: [],
    }),
  )

  let no_match : Array[@ir.Block] = [
    @ir.Block::BulletList([
      li([
        adr_ref("000001"),
        txt(" と "),
        adr_ref("000002"),
        txt("：invalid sep"),
      ]),
      li([adr_ref("000001"), txt("（unclosed：desc")]),
      li([adr_ref("000001"), txt(" extra：desc")]),
    ]),
  ]
  assert_eq(@outline.ref_table(no_match), None)
}

///|
test "Heading title falls back to raw_text when text inlines are empty" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Heading(level=3, text=[], raw_text="Raw H3 A"),
    @ir.Block::Heading(level=3, text=[], raw_text="Raw H3 B"),
  ]
  assert_eq(@outline.decision_items(blocks), [
    {
      anchor: @outline.AnchorRef::Heading(1),
      title: "Raw H3 A",
      item_count: 0,
      refs: [],
      code_count: 0,
    },
    {
      anchor: @outline.AnchorRef::Heading(2),
      title: "Raw H3 B",
      item_count: 0,
      refs: [],
      code_count: 0,
    },
  ])
}

///|
test "verdict_of handles rich inlines and never slices inside atomic Code spans" {
  let (v1, t1, r1) = @outline.verdict_of(
    [code_inl("ev-flow"), txt(" (rejected)")],
    [txt("too complex")],
  )
  assert_eq(v1, @outline.Verdict::Rejected)
  assert_eq(t1, [code_inl("ev-flow")])
  assert_eq(r1, [txt("too complex")])

  // Delimiter inside atomic Code must not be stripped by form (a).
  assert_eq(
    @outline.split_lead(li([strong([code_inl("foo:")]), txt(" prose")])),
    None,
  )

  // Atomic Code inside nested Emphasis followed by Text still preserves safety.
  let (v2, t2, r2) = @outline.verdict_of(
    [@ir.Inline::Emphasis([code_inl("x(rejected)")])],
    [],
  )
  assert_eq(v2, @outline.Verdict::Unmarked)
  assert_eq(t2, [@ir.Inline::Emphasis([code_inl("x(rejected)")])])
  assert_eq(r2, [])
}

///|
test "AnchorRef and Verdict implement Eq and Show" {
  assert_eq(Show::to_string(@outline.AnchorRef::Heading(1)), "Heading(1)")
  assert_eq(
    Show::to_string(@outline.AnchorRef::ListItem(2, 3)),
    "ListItem(2, 3)",
  )
  assert_eq(Show::to_string(@outline.Verdict::Rejected), "Rejected")
  assert_eq(Show::to_string(@outline.Verdict::Adopted), "Adopted")
  assert_eq(Show::to_string(@outline.Verdict::Unmarked), "Unmarked")
}

///|
test "split_lead form (e) handles parenthetical spanning multiple inlines" {
  let item_jp = li([
    strong([
      txt(
        "containerd v2.3.7 モジュールキャッシュの一次コード事実",
      ),
    ]),
    txt("（"),
    code_inl("go.mod:9"),
    txt(" の "),
    code_inl("github.com/x/y v2.3.7"),
    txt("）："),
  ])
  assert_eq(
    @outline.split_lead(item_jp),
    Some({
      key: "containerd v2.3.7 モジュールキャッシュの一次コード事実",
      lead: [
        txt(
          "containerd v2.3.7 モジュールキャッシュの一次コード事実",
        ),
      ],
      rest: [
        txt("（"),
        code_inl("go.mod:9"),
        txt(" の "),
        code_inl("github.com/x/y v2.3.7"),
        txt("）："),
      ],
    }),
  )

  let item_ascii = li([
    strong([txt("Runtime check")]),
    txt(" ("),
    code_inl("pkg/a.go:10"),
    txt(" and "),
    code_inl("fn()"),
    txt("): verified"),
  ])
  assert_eq(
    @outline.split_lead(item_ascii),
    Some({
      key: "Runtime check",
      lead: [txt("Runtime check")],
      rest: [
        txt("("),
        code_inl("pkg/a.go:10"),
        txt(" and "),
        code_inl("fn()"),
        txt("): verified"),
      ],
    }),
  )

  // Parentheses inside atomic Code must not prematurely close outer paren.
  let item_code_paren = li([
    strong([txt("Parser")]),
    txt(" ("),
    code_inl("foo)"),
    txt("): ok"),
  ])
  assert_eq(
    @outline.split_lead(item_code_paren),
    Some({
      key: "Parser",
      lead: [txt("Parser")],
      rest: [txt("("), code_inl("foo)"), txt("): ok")],
    }),
  )

  // Reject missing colon, unclosed paren, double colon, and empty paren.
  assert_eq(
    @outline.split_lead(
      li([
        strong([txt("Title")]),
        txt("（"),
        code_inl("a.go:1"),
        txt("）説明"),
      ]),
    ),
    None,
  )
  assert_eq(
    @outline.split_lead(
      li([
        strong([txt("Title")]),
        txt("（"),
        code_inl("a.go:1"),
        txt("：説明"),
      ]),
    ),
    None,
  )
  assert_eq(
    @outline.split_lead(
      li([
        strong([txt("Title")]),
        txt("（"),
        code_inl("a.go:1"),
        txt("）：：double"),
      ]),
    ),
    None,
  )
  assert_eq(
    @outline.split_lead(li([strong([txt("Title")]), txt("（）：empty")])),
    None,
  )
}

///|
test "evidence_groups uses lead key only for list items and keeps H3 verbatim" {
  let list_blocks : Array[@ir.Block] = [
    @ir.Block::BulletList([
      li(
        [
          strong([
            txt(
              "containerd v2.3.7 モジュールキャッシュの一次コード事実",
            ),
          ]),
          txt("（"),
          code_inl("go.mod:9"),
          txt(" の "),
          code_inl("github.com/x/y v2.3.7"),
          txt("）："),
        ],
        children=[
          @ir.Block::BulletList([
            li([code_inl("https://example.com/containerd")]),
            li([txt("See https://example.com/spec for details")]),
          ]),
        ],
      ),
      li([
        strong([txt("Upstream docs")]),
        txt(" ("),
        code_inl("docs/spec.md:1-5"),
        txt("): http://example.org/docs"),
      ]),
    ]),
  ]
  assert_eq(@outline.evidence_groups(list_blocks), [
    {
      anchor: @outline.AnchorRef::ListItem(1, 1),
      title: "containerd v2.3.7 モジュールキャッシュの一次コード事実",
      item_count: 2,
      code_refs: 1,
      links: 2,
      adr_refs: 0,
    },
    {
      anchor: @outline.AnchorRef::ListItem(1, 2),
      title: "Upstream docs",
      item_count: 0,
      code_refs: 1,
      links: 1,
      adr_refs: 0,
    },
  ])

  // H3 group keeps its heading text verbatim, including parentheticals and colons.
  let h3_blocks : Array[@ir.Block] = [
    h3("一次コード事実（go.mod:9）："),
    @ir.Block::Paragraph([txt("See https://example.com/ref")]),
  ]
  assert_eq(@outline.evidence_groups(h3_blocks), [
    {
      anchor: @outline.AnchorRef::Heading(1),
      title: "一次コード事実（go.mod:9）：",
      item_count: 0,
      code_refs: 0,
      links: 1,
      adr_refs: 0,
    },
  ])
}

///|
test "citation_counts counts Link, inline Code URLs, and bare Text URLs without double-counting" {
  let blocks : Array[@ir.Block] = [
    @ir.Block::Paragraph([
      // Inline::Link whose text is itself a bare URL: must count as 1, not 2.
      link_inl("https://example.com/a", "https://example.com/a"),
      txt(" "),
      // Inline::Link whose text is a Code URL: must count as 1, not 2.
      @ir.Inline::Link(
        text=[code_inl("https://example.com/b")],
        url="https://example.com/b",
      ),
      txt(" "),
      // Inline::Link with nested Strong text URL + code citation: 1 link, 1 code_ref.
      @ir.Inline::Link(
        text=[
          strong([txt("see http://example.com/c")]),
          txt(" "),
          code_inl("src/x.mbt:1"),
        ],
        url="https://example.com/c",
      ),
    ]),
    @ir.Block::Paragraph([
      // Valid inline Code URLs (http and https, no whitespace).
      code_inl("https://example.com/code1"),
      txt(" "),
      code_inl("http://example.org/code2?q=1#top"),
      txt(" "),
      // Invalid inline Code URLs: whitespace, non-http(s), bare scheme.
      code_inl("https://example.com/with space"),
      txt(" "),
      code_inl(" https://example.com/leading"),
      txt(" "),
      code_inl("https://example.com/trailing\u{3000}"),
      txt(" "),
      code_inl("ftp://example.com/file"),
      txt(" "),
      code_inl("http://"),
      txt(" "),
      code_inl("https://"),
    ]),
    @ir.Block::Paragraph([
      // Bare URL runs in Inline::Text separated by ASCII and full-width whitespace.
      txt(
        "Check https://example.com/t1\thttp://example.org/t2\u{3000}https://example.com/r?u=https://nested.example",
      ),
      txt(" "),
      // Non-matching Text runs: prefix junk, non-http scheme, bare scheme.
      txt("foohttps://example.com/bad ftp://example.com/bad http:// https://"),
      txt(" "),
      strong([txt("https://example.com/in-strong")]),
      txt(" "),
      @ir.Inline::Emphasis([txt("http://example.com/in-em")]),
    ]),
    // Fenced code blocks must not contribute links.
    @ir.Block::CodeBlock(lang="text", code="https://example.com/in-codeblock"),
  ]
  // Links: 3 Inline::Link + 2 Code URLs + 3 Text URLs + 1 Strong Text URL + 1 Emphasis Text URL = 10.
  // Code refs: 1 (`src/x.mbt:1`).
  assert_eq(@outline.citation_counts(blocks), (1, 10))
}
