///|
fn has_diag_code(diags : Array[@ir.Diagnostic], code : String) -> Bool {
  for d in diags {
    if d.code == code {
      return true
    }
  }
  false
}

///|
fn find_diag(diags : Array[@ir.Diagnostic], code : String) -> @ir.Diagnostic? {
  for d in diags {
    if d.code == code {
      return Some(d)
    }
  }
  None
}

///|
fn minimal_valid_adr() -> String {
  let doc =
    #|---
    #|title: Adopt deterministic Layer 1 validator
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components:
    #|  - custom-service
    #|---
    #|# ADR-000100: Adopt deterministic Layer 1 validator
    #|
    #|## Status
    #|
    #|Proposed
    #|
    #|## Context
    #|
    #|We need strict structural checks before rendering.
    #|
    #|## Decision
    #|
    #|Validate Profile A ADRs with zero external dependencies.
    #|
    #|## Consequences
    #|
    #|### Pros
    #|
    #|- Deterministic diagnostics
    #|
    #|### Cons / Tradeoffs
    #|
    #|- Slightly higher upfront schema strictness
  doc
}

///|
test "parse_and_validate accepts minimal English Profile A ADR with opaque components" {
  let res = @validate.parse_and_validate(minimal_valid_adr())
  match res {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.frontmatter, {
        title: "Adopt deterministic Layer 1 validator",
        date: "2026-04-01",
        status: @ir.AdrStatus::Proposed,
        affected_components: ["custom-service"],
        tags: [],
        depends_on: [],
        supersedes: [],
        extra_fields: [],
      })
      assert_eq(
        doc.doc_title_h1,
        Some("ADR-000100: Adopt deterministic Layer 1 validator"),
      )
      assert_eq(doc.sections.length(), 4)
      assert_eq(doc.sections[0].kind, @ir.SectionKind::Status)
      assert_eq(doc.sections[1].kind, @ir.SectionKind::Context)
      assert_eq(doc.sections[2].kind, @ir.SectionKind::Decision)
      assert_eq(doc.sections[3].kind, @ir.SectionKind::Consequences)
      assert_eq(doc.compares, [])
      assert_eq(doc.trees, [])
      assert_eq(doc.flows, [])
      assert_eq(doc.metrics, [])
      assert_eq(doc.unknowns, [])
      assert_eq(doc.unknown_items, [])
      assert_eq(doc.revisit_thresholds, [])
      assert_eq(doc.pros.length(), 1)
      assert_eq(doc.cons_tradeoffs.length(), 1)
      assert_eq(doc.risks, [])
      assert_eq(doc.adr_refs, [])
      assert_eq(doc.audit, {
        weak_cells: [],
        uncritical_verdicts: [],
        unknown_cell_count: 0,
        has_cons_tradeoffs: true,
      })
    }
  }
}

///|
test "parse_and_validate accepts full Japanese ADR with BOM, CRLF, optional H2s, ev-compare, ev-tree, and H3 slots" {
  let raw = "\u{feff}---\r\n" +
    "title: 厳格な比較表と決定木を採用する\r\n" +
    "date: 2024-02-29\r\n" +
    "status: accepted\r\n" +
    "tags: []\r\n" +
    "affected_components:\r\n" +
    "  - custom-backend\r\n" +
    "  - edge-worker\r\n" +
    "depends-on:\r\n" +
    "  - \"000001\"\r\n" +
    "  - 000003\r\n" +
    "supersedes:\r\n" +
    "  - \"000002\"\r\n" +
    "---\r\n" +
    "# ADR-000010: 厳格な比較表と決定木を採用する\r\n" +
    "\r\n" +
    "## Status\r\n" +
    "\r\n" +
    "Accepted\r\n" +
    "\r\n" +
    "## Date\r\n" +
    "\r\n" +
    "2024-02-29\r\n" +
    "\r\n" +
    "## Affected Components\r\n" +
    "\r\n" +
    "- custom-backend\r\n" +
    "\r\n" +
    "## Context\r\n" +
    "\r\n" +
    "[[000003]] と [[000001]] を前提とする。\r\n" +
    "\r\n" +
    "## Decision\r\n" +
    "\r\n" +
    "```ev-compare\r\n" +
    "options:\r\n" +
    "  subset: \"自前サブセット: 厳格\"\r\n" +
    "  ext: 外部ライブラリ\r\n" +
    "criteria:\r\n" +
    "  - \"診断精度: 行列\": [高, 中]\r\n" +
    "  - 保守コスト: [中, ?]\r\n" +
    "verdict: subset\r\n" +
    "```\r\n" +
    "\r\n" +
    "```ev-tree\r\n" +
    "title: \"構成: 2 層\"\r\n" +
    "children:\r\n" +
    "  - label: Layer 1\r\n" +
    "    note: 検証層\r\n" +
    "    children:\r\n" +
    "      - Frontmatter\r\n" +
    "      - label: Body\r\n" +
    "        note: Markdown\r\n" +
    "  - Layer 2\r\n" +
    "```\r\n" +
    "\r\n" +
    "## Consequences\r\n" +
    "\r\n" +
    "### Pros\r\n" +
    "\r\n" +
    "- ゼロ依存\r\n" +
    "\r\n" +
    "### Cons / Tradeoffs\r\n" +
    "\r\n" +
    "- 独自パーサの保守が必要\r\n" +
    "\r\n" +
    "### 未確認\r\n" +
    "\r\n" +
    "- 大規模文書での `parse_yaml` 速度\r\n" +
    "- ブラウザでの [[000005]] 挙動\r\n" +
    "\r\n" +
    "### 決定を覆す条件（Threshold）\r\n" +
    "\r\n" +
    "- CommonMark 完全準拠が必須になった場合\r\n" +
    "\r\n" +
    "## Related ADRs\r\n" +
    "\r\n" +
    "- [[000001]] 基盤\r\n"
  match @validate.parse_and_validate(raw) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(
        doc.frontmatter.title,
        "厳格な比較表と決定木を採用する",
      )
      assert_eq(doc.frontmatter.date, "2024-02-29")
      assert_eq(doc.frontmatter.status, @ir.AdrStatus::Accepted)
      assert_eq(doc.frontmatter.tags, [])
      assert_eq(doc.frontmatter.affected_components, [
        "custom-backend", "edge-worker",
      ])
      assert_eq(doc.frontmatter.depends_on, ["000001", "000003"])
      assert_eq(doc.frontmatter.supersedes, ["000002"])
      assert_eq(
        doc.doc_title_h1,
        Some("ADR-000010: 厳格な比較表と決定木を採用する"),
      )
      assert_eq(doc.sections.length(), 7)
      assert_eq(doc.sections[0].kind, @ir.SectionKind::Status)
      assert_eq(doc.sections[1].kind, @ir.SectionKind::Other("Date"))
      assert_eq(
        doc.sections[2].kind,
        @ir.SectionKind::Other("Affected Components"),
      )
      assert_eq(doc.sections[3].kind, @ir.SectionKind::Context)
      assert_eq(doc.sections[4].kind, @ir.SectionKind::Decision)
      assert_eq(doc.sections[5].kind, @ir.SectionKind::Consequences)
      assert_eq(doc.sections[6].kind, @ir.SectionKind::Related)

      // Compare block present in BOTH Decision section and doc.compares
      assert_eq(doc.compares.length(), 1)
      let cb = doc.compares[0]
      assert_eq(cb.options, [
        { key: "subset", label: "自前サブセット: 厳格", },
        { key: "ext", label: "外部ライブラリ", },
      ])
      assert_eq(cb.criteria, [
        {
          name: "診断精度: 行列",
          ratings: [
            @ir.CompareRating::High("高"),
            @ir.CompareRating::Mid("中"),
          ],
        },
        {
          name: "保守コスト",
          ratings: [@ir.CompareRating::Mid("中"), @ir.CompareRating::Unknown],
        },
      ])
      assert_eq(cb.verdict, "subset")
      assert_eq(cb.verdict_index, 0)
      assert_eq(doc.sections[4].blocks[0], @ir.Block::Compare(cb))

      // Tree block present in BOTH Decision section and doc.trees
      assert_eq(doc.trees.length(), 1)
      let tb = doc.trees[0]
      assert_eq(tb.title, "構成: 2 層")
      assert_eq(tb.is_flat_list(), false)
      assert_eq(tb.children.length(), 2)
      assert_eq(tb.children[0].label, "Layer 1")
      assert_eq(tb.children[0].note, Some("検証層"))
      assert_eq(tb.children[0].children.length(), 2)
      assert_eq(tb.children[0].children[0], {
        label: "Frontmatter",
        note: None,
        children: [],
      })
      assert_eq(tb.children[0].children[1], {
        label: "Body",
        note: Some("Markdown"),
        children: [],
      })
      assert_eq(tb.children[1], { label: "Layer 2", note: None, children: [], })
      assert_eq(doc.sections[4].blocks[1], @ir.Block::Tree(tb))

      // H3 slots under Consequences
      assert_eq(doc.unknowns.length(), 1)
      assert_eq(doc.unknown_items, [
        "大規模文書での parse_yaml 速度", "ブラウザでの [[000005]] 挙動",
      ])
      assert_eq(doc.revisit_thresholds.length(), 1)
      assert_eq(doc.pros.length(), 1)
      assert_eq(doc.cons_tradeoffs.length(), 1)
      assert_eq(doc.risks, [])
      assert_eq(doc.adr_refs, ["000001", "000003", "000005"])
      assert_eq(doc.audit.unknown_cell_count, 1)
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.weak_cells, [])
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }
}

///|
test "parse_and_validate accepts all four AdrStatus values and bare CR newlines" {
  let statuses = [
    ("proposed", @ir.AdrStatus::Proposed),
    ("accepted", @ir.AdrStatus::Accepted),
    ("superseded", @ir.AdrStatus::Superseded),
    ("withdrawn", @ir.AdrStatus::Withdrawn),
  ]
  for pair in statuses {
    let (raw_s, expected) = pair
    let doc_str = "---\rtitle: T\rdate: 2000-02-29\rstatus: " +
      raw_s +
      "\raffected_components: [x]\r---\r## Status\r## Context\r## Decision\r## Consequences"
    match @validate.parse_and_validate(doc_str) {
      Ok(doc) => assert_eq(doc.frontmatter.status, expected)
      Err(diags) =>
        fail(
          "Expected Ok for status \{raw_s}, got \{@ir.diagnostics_to_json(diags)}",
        )
    }
  }
}

///|
test "parse_and_validate rejects missing, unclosed, empty, and non-mapping frontmatter" {
  // Missing frontmatter
  match
    @validate.parse_and_validate(
      "## Status\n## Context\n## Decision\n## Consequences\n",
    ) {
    Ok(_) => fail("Expected E_FM_MISSING")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_FM_MISSING")
      assert_eq(diags[0].plane, @ir.Plane::Plane1)
      assert_eq(diags[0].span, { line: 1, col: 1, })
    }
  }

  // Leading blank line before ---
  match @validate.parse_and_validate("\n---\ntitle: X\n---\n") {
    Ok(_) => fail("Expected E_FM_MISSING for leading blank line")
    Err(diags) => assert_true(has_diag_code(diags, "E_FM_MISSING"))
  }

  // Four dashes on line 1 is not a valid frontmatter opener
  match @validate.parse_and_validate("----\ntitle: X\n---\n") {
    Ok(_) => fail("Expected E_FM_MISSING for ----")
    Err(diags) => assert_true(has_diag_code(diags, "E_FM_MISSING"))
  }

  // Unclosed frontmatter
  match
    @validate.parse_and_validate(
      "---\ntitle: X\ndate: 2026-04-01\nstatus: proposed\n",
    ) {
    Ok(_) => fail("Expected E_FM_UNCLOSED")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_FM_UNCLOSED")
      assert_eq(diags[0].span, { line: 1, col: 1, })
    }
  }

  // Empty frontmatter
  match
    @validate.parse_and_validate(
      "---\n---\n## Status\n## Context\n## Decision\n## Consequences\n",
    ) {
    Ok(_) => fail("Expected E_FM_EMPTY")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_FM_EMPTY")
      assert_eq(diags[0].span.line, 2)
    }
  }

  // Comment-only frontmatter
  match
    @validate.parse_and_validate(
      "---\n# comment only\n---\n## Status\n## Context\n## Decision\n## Consequences\n",
    ) {
    Ok(_) => fail("Expected E_FM_EMPTY for comment-only frontmatter")
    Err(diags) => assert_true(has_diag_code(diags, "E_FM_EMPTY"))
  }

  // Non-mapping top-level frontmatter
  match
    @validate.parse_and_validate(
      "---\n- item1\n- item2\n---\n## Status\n## Context\n## Decision\n## Consequences\n",
    ) {
    Ok(_) => fail("Expected E_FM_NOT_MAPPING")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_FM_NOT_MAPPING")
      assert_eq(diags[0].span, { line: 2, col: 1, })
    }
  }
}

///|
test "parse_and_validate validates frontmatter keys, required fields, dates, status, components, tags, edges" {
  // Missing all required fields + unknown key
  let missing_all =
    #|---
    #|author: alice
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
  match @validate.parse_and_validate(missing_all) {
    Ok(_) => fail("Expected frontmatter errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_FM_UNKNOWN_KEY"))
      assert_true(has_diag_code(diags, "E_FM_MISSING_TITLE"))
      assert_true(has_diag_code(diags, "E_FM_MISSING_DATE"))
      assert_true(has_diag_code(diags, "E_FM_MISSING_STATUS"))
      assert_true(has_diag_code(diags, "E_FM_MISSING_COMPONENTS"))
      match find_diag(diags, "E_FM_UNKNOWN_KEY") {
        Some(d) => assert_eq(d.span, { line: 2, col: 1, })
        None => fail("Missing E_FM_UNKNOWN_KEY")
      }
    }
  }

  // Invalid Gregorian calendar dates (2026-02-29, 1900-02-29, 2026-04-31, 2026-13-01, 2026-1-01)
  let bad_dates = [
    "2026-02-29", "1900-02-29", "2026-04-31", "2026-00-10", "2026-13-01", "2026-01-00",
    "2026-1-01", "2026/04/01", "0000-01-01", "2026-04-0a",
  ]
  for bad_date in bad_dates {
    let doc_str = "---\ntitle: T\ndate: " +
      bad_date +
      "\nstatus: proposed\naffected_components: [c]\n---\n## Status\n## Context\n## Decision\n## Consequences\n"
    match @validate.parse_and_validate(doc_str) {
      Ok(_) => fail("Expected E_FM_INVALID_DATE for \{bad_date}")
      Err(diags) => {
        assert_eq(diags.length(), 1)
        assert_eq(diags[0].code, "E_FM_INVALID_DATE")
        assert_eq(diags[0].span, { line: 3, col: 7, })
      }
    }
  }

  // Invalid title, status, components, tags, depends-on, supersedes
  let invalid_values =
    #|---
    #|title: "   "
    #|date: 2026-04-01
    #|status: draft
    #|affected_components: []
    #|tags: not-a-list
    #|depends-on:
    #|  - "00001"
    #|  - "abc123"
    #|supersedes: []
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
  match @validate.parse_and_validate(invalid_values) {
    Ok(_) => fail("Expected multiple frontmatter validation errors")
    Err(diags) => {
      match find_diag(diags, "E_FM_INVALID_TITLE") {
        Some(d) => assert_eq(d.span, { line: 2, col: 8, })
        None => fail("Expected E_FM_INVALID_TITLE")
      }
      match find_diag(diags, "E_FM_INVALID_STATUS") {
        Some(d) => assert_eq(d.span, { line: 4, col: 9, })
        None => fail("Expected E_FM_INVALID_STATUS")
      }
      match find_diag(diags, "E_FM_INVALID_COMPONENTS") {
        Some(d) => assert_eq(d.span, { line: 5, col: 22, })
        None => fail("Expected E_FM_INVALID_COMPONENTS")
      }
      match find_diag(diags, "E_FM_INVALID_TAGS") {
        Some(d) => assert_eq(d.span, { line: 6, col: 7, })
        None => fail("Expected E_FM_INVALID_TAGS")
      }
      let mut edge_err_count = 0
      for d in diags {
        if d.code == "E_FM_INVALID_EDGE" {
          edge_err_count += 1
        }
      }
      assert_eq(edge_err_count, 3)
    }
  }
}

///|
test "parse_and_validate forwards YAML syntax errors in frontmatter with exact 1-based line/col" {
  let doc_str =
    #|---
    #|title: Valid title
    #|date: 2026-04-01
    #|status: &anchor proposed
    #|affected_components: [c]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
  match @validate.parse_and_validate(doc_str) {
    Ok(_) => fail("Expected YAML error")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_YAML_FORBIDDEN_FEATURE")
      assert_eq(diags[0].plane, @ir.Plane::Plane1)
      assert_eq(diags[0].span, { line: 4, col: 9, })
    }
  }
}

///|
test "parse_and_validate checks section order, missing sections, duplicates, unclosed fence, and invalid ADR refs" {
  // Out-of-order required H2s + duplicate required H2 + invalid ADR ref
  let bad_sections =
    #|---
    #|title: Section errors
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|See [[123]] here.
    #|## Decision
    #|## Context
    #|## Context
    #|## Consequences
  match @validate.parse_and_validate(bad_sections) {
    Ok(_) => fail("Expected section and ADR ref errors")
    Err(diags) => {
      match find_diag(diags, "E_INVALID_ADR_REF") {
        Some(d) => assert_eq(d.span, { line: 8, col: 5, })
        None => fail("Expected E_INVALID_ADR_REF")
      }
      match find_diag(diags, "E_SECTION_ORDER") {
        Some(d) => assert_eq(d.span, { line: 10, col: 1, })
        None => fail("Expected E_SECTION_ORDER")
      }
      match find_diag(diags, "E_SECTION_DUPLICATE") {
        Some(d) => assert_eq(d.span, { line: 11, col: 1, })
        None => fail("Expected E_SECTION_DUPLICATE")
      }
    }
  }

  // Missing required H2 + unclosed fence
  let missing_and_fence =
    #|---
    #|title: Missing section and unclosed fence
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|```moonbit
    #|let x = 1
  match @validate.parse_and_validate(missing_and_fence) {
    Ok(_) => fail("Expected missing sections and unclosed fence")
    Err(diags) => {
      match find_diag(diags, "E_MD_UNCLOSED_FENCE") {
        Some(d) => assert_eq(d.span, { line: 9, col: 1, })
        None => fail("Expected E_MD_UNCLOSED_FENCE")
      }
      let mut missing_count = 0
      for d in diags {
        if d.code == "E_SECTION_MISSING" {
          missing_count += 1
        }
      }
      assert_eq(missing_count, 2)
    }
  }
}

///|
test "parse_and_validate validates ev-compare Plane 1 errors with exact line/col" {
  // Column mismatch, invalid rating, duplicate criterion, unknown verdict, unknown key
  let bad_compare =
    #|---
    #|title: Bad compare
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Option A
    #|  b: Option B
    #|criteria:
    #|  - Speed: [high, bad_token]
    #|  - Speed: [low]
    #|verdict: nonexistent
    #|extra: nope
    #|```
    #|## Consequences
  match @validate.parse_and_validate(bad_compare) {
    Ok(_) => fail("Expected ev-compare Plane 1 errors")
    Err(diags) => {
      match find_diag(diags, "E_COMPARE_INVALID_RATING") {
        Some(d) => assert_eq(d.span, { line: 15, col: 19, })
        None => fail("Expected E_COMPARE_INVALID_RATING")
      }
      match find_diag(diags, "E_COMPARE_DUPLICATE_CRITERION") {
        Some(d) => assert_eq(d.span, { line: 16, col: 5, })
        None => fail("Expected E_COMPARE_DUPLICATE_CRITERION")
      }
      match find_diag(diags, "E_COMPARE_COL_MISMATCH") {
        Some(d) => assert_eq(d.span, { line: 16, col: 12, })
        None => fail("Expected E_COMPARE_COL_MISMATCH")
      }
      match find_diag(diags, "E_COMPARE_UNKNOWN_VERDICT") {
        Some(d) => assert_eq(d.span, { line: 17, col: 10, })
        None => fail("Expected E_COMPARE_UNKNOWN_VERDICT")
      }
      match find_diag(diags, "E_COMPARE_UNKNOWN_KEY") {
        Some(d) => assert_eq(d.span, { line: 18, col: 1, })
        None => fail("Expected E_COMPARE_UNKNOWN_KEY")
      }
    }
  }

  // Too few options + empty criteria + missing verdict
  let minimal_bad =
    #|---
    #|title: Too few options
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  only_one: Alone
    #|criteria: []
    #|```
    #|## Consequences
  match @validate.parse_and_validate(minimal_bad) {
    Ok(_) => fail("Expected ev-compare errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_COMPARE_TOO_FEW_OPTIONS"))
      assert_true(has_diag_code(diags, "E_COMPARE_EMPTY_CRITERIA"))
      assert_true(has_diag_code(diags, "E_COMPARE_MISSING_KEY"))
    }
  }

  // Non-mapping ev-compare body
  let seq_compare =
    #|---
    #|title: Non-mapping compare
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|- a
    #|- b
    #|```
    #|## Consequences
  match @validate.parse_and_validate(seq_compare) {
    Ok(_) => fail("Expected E_COMPARE_NOT_MAPPING")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_COMPARE_NOT_MAPPING")
      assert_eq(diags[0].span, { line: 11, col: 1, })
    }
  }
}

///|
test "parse_and_validate accepts depth-1 flat ev-tree and validates ev-tree Plane 1 errors" {
  // Valid flat depth-1 tree
  let flat_tree =
    #|---
    #|title: Flat tree
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-tree
    #|title: Pipeline Stages
    #|children:
    #|  - Parse
    #|  - label: Validate
    #|    note: Two-plane checks
    #|  - Render
    #|```
    #|## Consequences
  match @validate.parse_and_validate(flat_tree) {
    Err(diags) =>
      fail("Expected Ok for flat tree, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.trees.length(), 1)
      assert_eq(doc.trees[0].is_flat_list(), true)
      assert_eq(doc.trees[0].children.length(), 3)
      assert_eq(doc.trees[0].children[1].note, Some("Two-plane checks"))
    }
  }

  // Invalid ev-tree: empty title, unknown top key, missing label, empty children, unknown node key, invalid note, invalid node
  let bad_tree =
    #|---
    #|title: Bad tree
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-tree
    #|title: ""
    #|extra_top: x
    #|children:
    #|  - note: missing label here
    #|  - label: Branch
    #|    note: ""
    #|    bogus: 1
    #|    children: []
    #|  - [not, a, node]
    #|```
    #|## Consequences
  match @validate.parse_and_validate(bad_tree) {
    Ok(_) => fail("Expected ev-tree errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_TREE_EMPTY_TITLE"))
      assert_true(has_diag_code(diags, "E_TREE_UNKNOWN_KEY"))
      assert_true(has_diag_code(diags, "E_TREE_MISSING_LABEL"))
      assert_true(has_diag_code(diags, "E_TREE_INVALID_NOTE"))
      assert_true(has_diag_code(diags, "E_TREE_EMPTY_CHILDREN"))
      assert_true(has_diag_code(diags, "E_TREE_INVALID_NODE"))
    }
  }

  // Top-level empty children and non-mapping tree
  let empty_children_tree =
    #|---
    #|title: Empty children tree
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-tree
    #|title: Empty
    #|children: []
    #|```
    #|## Consequences
  match @validate.parse_and_validate(empty_children_tree) {
    Ok(_) => fail("Expected E_TREE_EMPTY_CHILDREN")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_TREE_EMPTY_CHILDREN")
      assert_eq(diags[0].span, { line: 12, col: 11, })
    }
  }
}

///|
test "parse_and_validate computes Plane 2 weak_cells and unknown_cell_count deterministically" {
  let doc_str =
    #|---
    #|title: Plane 2 weak cell audit
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  opt_a: Option A
    #|  opt_b: Option B
    #|criteria:
    #|  - Safety: [high, low]
    #|  - Speed: [mid, high]
    #|  - Maturity: [low, high]
    #|  - Cost: [?, ?]
    #|  - Ergonomics: [mid, ?]
    #|verdict: opt_a
    #|```
    #|## Consequences
    #|### Unknowns
    #|Need load testing numbers.
    #|### Revisit Threshold
    #|Latency exceeds 50ms.
  match @validate.parse_and_validate(doc_str) {
    Err(diags) =>
      fail(
        "Expected Ok (Plane 2 is fail-open), got \{@ir.diagnostics_to_json(diags)}",
      )
    Ok(doc) => {
      assert_eq(doc.unknown_items, ["Need load testing numbers."])
      assert_eq(doc.revisit_thresholds.length(), 1)
      assert_eq(doc.audit.unknown_cell_count, 3)
      assert_eq(doc.audit.has_cons_tradeoffs, false)
      assert_eq(doc.audit.uncritical_verdicts, [])
      assert_eq(doc.audit.weak_cells, [
        {
          compare_index: 0,
          criterion_index: 1,
          criterion_name: "Speed",
          verdict_rating: @ir.CompareRating::Mid("mid"),
          reason: "lower_than_alternative",
        },
        {
          compare_index: 0,
          criterion_index: 2,
          criterion_name: "Maturity",
          verdict_rating: @ir.CompareRating::Low("low"),
          reason: "low_rating",
        },
        {
          compare_index: 0,
          criterion_index: 3,
          criterion_name: "Cost",
          verdict_rating: @ir.CompareRating::Unknown,
          reason: "unknown_rating",
        },
      ])
    }
  }
}

///|
test "parse_and_validate fires UncriticalVerdictSignal iff all-High verdict and Cons / Tradeoffs is empty or placeholder" {
  let base_prefix =
    #|---
    #|title: All-high verdict test
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  winner: Chosen Plan
    #|  runner: Fallback Plan
    #|criteria:
    #|  - Speed: [high, mid]
    #|  - Clarity: [高, 低]
    #|verdict: winner
    #|```
    #|## Consequences
    #|
  // 1. No Cons / Tradeoffs heading at all -> fires!
  match @validate.parse_and_validate(base_prefix + "### Pros\n\n- Fast\n") {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.audit.has_cons_tradeoffs, false)
      assert_eq(doc.audit.uncritical_verdicts, [
        {
          compare_index: 0,
          verdict_key: "winner",
          verdict_label: "Chosen Plan",
        },
      ])
    }
  }

  // 2. Placeholder values inside Cons / Tradeoffs -> still empty -> fires!
  let placeholders = [
    "-", "なし", "none", "None", "N/A", "- なし", "- None",
  ]
  for ph in placeholders {
    let body = base_prefix + "### Cons / Tradeoffs\n\n" + ph + "\n"
    match @validate.parse_and_validate(body) {
      Err(diags) =>
        fail(
          "Expected Ok for placeholder \{ph}, got \{@ir.diagnostics_to_json(diags)}",
        )
      Ok(doc) => {
        assert_eq(doc.audit.has_cons_tradeoffs, false)
        assert_eq(doc.audit.uncritical_verdicts.length(), 1)
      }
    }
  }

  // 3. Populated Cons / Tradeoffs -> does NOT fire!
  let populated = base_prefix +
    "### Cons / Tradeoffs\n\n- Higher build complexity\n"
  match @validate.parse_and_validate(populated) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }
}

///|
test "parse_and_validate scopes H3 slots strictly to Consequences and resets on other H3 headings" {
  let doc_str =
    #|---
    #|title: H3 slot scoping
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|### Unknowns
    #|- Not in Consequences, must not be collected
    #|### Cons / Tradeoffs
    #|- Also not in Consequences
    #|## Consequences
    #|### Unknowns
    #|1. First open question
    #|2. Second open question
    #|### Pros
    #|- Should not appear in unknowns
    #|### 決定を覆す条件
    #|- Trigger condition
    #|### Other Note
    #|- Should not appear in revisit thresholds
  match @validate.parse_and_validate(doc_str) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.unknowns.length(), 1)
      assert_eq(doc.unknown_items, [
        "First open question", "Second open question",
      ])
      assert_eq(doc.revisit_thresholds.length(), 1)
      assert_eq(doc.cons_tradeoffs, [])
      assert_eq(doc.audit.has_cons_tradeoffs, false)
    }
  }
}

///|
test "parse_and_validate is deterministic across repeated runs on valid and invalid inputs" {
  let valid = minimal_valid_adr()
  assert_eq(
    @validate.parse_and_validate(valid),
    @validate.parse_and_validate(valid),
  )
  let invalid =
    #|---
    #|title: ""
    #|date: 2026-02-29
    #|status: invalid
    #|affected_components: []
    #|unknown_key: 1
    #|---
    #|## Decision
    #|See [[99]]
    #|## Status
  let r1 = @validate.parse_and_validate(invalid)
  let r2 = @validate.parse_and_validate(invalid)
  assert_eq(r1, r2)
  match r1 {
    Ok(_) => fail("Expected Err")
    Err(diags) => {
      // Must be strictly sorted by (line, col, code, message)
      assert_eq(diags, @ir.sort_diagnostics(diags))
      assert_true(diags.length() >= 7)
    }
  }
}

///|
test "parse_and_validate allows trailing spaces and tabs on frontmatter delimiters and duplicate Other H2s" {
  let doc_str = "---   \t\n" +
    "title: Trailing whitespace delimiters\n" +
    "date: 2026-04-01\n" +
    "status: proposed\n" +
    "affected_components:\n" +
    "  - billing-engine\n" +
    "tags:\n" +
    "  - architecture\n" +
    "  - v1\n" +
    "---\t  \n" +
    "# First H1\n" +
    "## Status\n" +
    "# Late H1 stays in Status\n" +
    "## Notes\n" +
    "First notes section.\n" +
    "## Context\n" +
    "## Decision\n" +
    "## Consequences\n" +
    "## Notes\n" +
    "Second notes section.\n"
  match @validate.parse_and_validate(doc_str) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.doc_title_h1, Some("First H1"))
      assert_eq(doc.frontmatter.tags, ["architecture", "v1"])
      assert_eq(doc.sections.length(), 6)
      assert_eq(doc.sections[1].kind, @ir.SectionKind::Other("Notes"))
      assert_eq(doc.sections[5].kind, @ir.SectionKind::Other("Notes"))
      assert_eq(doc.sections[0].blocks.length(), 1)
    }
  }
}

///|
test "parse_and_validate reports exact line/col for bare CR line endings and YAML errors inside ev-compare and ev-tree" {
  let cr_doc = "---\rtitle: CR lines\rdate: 2026-02-29\rstatus: proposed\raffected_components: [c]\r---\r## Status\r## Context\r## Decision\r## Consequences"
  match @validate.parse_and_validate(cr_doc) {
    Ok(_) => fail("Expected E_FM_INVALID_DATE")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_FM_INVALID_DATE")
      assert_eq(diags[0].span, { line: 3, col: 7, })
    }
  }

  // Unquoted `: ` inside ev-compare option label
  let unquoted_cmp =
    #|---
    #|title: Unquoted colon in compare
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Option A: broken
    #|  b: Option B
    #|criteria:
    #|  - Speed: [high, low]
    #|verdict: a
    #|```
    #|## Consequences
  match @validate.parse_and_validate(unquoted_cmp) {
    Ok(_) => fail("Expected E_YAML_UNQUOTED_COLON")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_YAML_UNQUOTED_COLON")
      assert_eq(diags[0].span, { line: 12, col: 14, })
    }
  }

  // Duplicate key inside ev-tree
  let dup_tree =
    #|---
    #|title: Duplicate key in tree
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-tree
    #|title: Tree A
    #|title: Tree B
    #|children:
    #|  - Node 1
    #|```
    #|## Consequences
  match @validate.parse_and_validate(dup_tree) {
    Ok(_) => fail("Expected E_YAML_DUPLICATE_KEY")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_YAML_DUPLICATE_KEY")
      assert_eq(diags[0].span, { line: 12, col: 1, })
    }
  }
}

///|
test "parse_and_validate checks additional ev-compare and ev-tree edge cases" {
  // Multi-key criterion entry + empty option label
  let bad_cmp_details =
    #|---
    #|title: Compare detail errors
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: ""
    #|  b: Valid
    #|criteria:
    #|  - Speed: [high, low]
    #|    Safety: [mid, high]
    #|verdict: b
    #|```
    #|## Consequences
  match @validate.parse_and_validate(bad_cmp_details) {
    Ok(_) => fail("Expected compare detail errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_COMPARE_INVALID_OPTION"))
      assert_true(has_diag_code(diags, "E_COMPARE_INVALID_CRITERION"))
    }
  }

  // Non-mapping ev-tree, missing keys, empty leaf scalar, and deeply nested error span
  let non_map_tree =
    #|---
    #|title: Non-mapping tree
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-tree
    #|- a
    #|- b
    #|```
    #|## Consequences
  match @validate.parse_and_validate(non_map_tree) {
    Ok(_) => fail("Expected E_TREE_NOT_MAPPING")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_TREE_NOT_MAPPING")
      assert_eq(diags[0].span, { line: 11, col: 1, })
    }
  }

  let nested_bad_tree =
    #|---
    #|title: Nested tree errors
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-tree
    #|title: Root
    #|children:
    #|  - label: L1
    #|    children:
    #|      - label: L2
    #|        children:
    #|          - ""
    #|```
    #|## Consequences
  match @validate.parse_and_validate(nested_bad_tree) {
    Ok(_) => fail("Expected E_TREE_EMPTY_LABEL")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_TREE_EMPTY_LABEL")
      assert_eq(diags[0].span, { line: 17, col: 13, })
    }
  }

  // Empty ev-tree missing both title and children
  let empty_tree =
    #|---
    #|title: Missing tree keys
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-tree
    #|```
    #|## Consequences
  match @validate.parse_and_validate(empty_tree) {
    Ok(_) => fail("Expected E_TREE_MISSING_KEY")
    Err(diags) => {
      assert_eq(diags.length(), 2)
      assert_eq(diags[0].code, "E_TREE_MISSING_KEY")
      assert_eq(diags[1].code, "E_TREE_MISSING_KEY")
    }
  }
}

///|
test "parse_and_validate audits multiple compare blocks independently and recognizes non-text Cons / Tradeoffs" {
  // Two compare blocks: matrix 0 all-High (triggers UncriticalVerdictSignal), matrix 1 has weak cell (does not)
  let two_compares =
    #|---
    #|title: Multiple compare audit
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Alpha
    #|  b: Beta
    #|criteria:
    #|  - Latency: [high, low]
    #|verdict: a
    #|```
    #|```ev-compare
    #|options:
    #|  x: Xray
    #|  y: Yankee
    #|criteria:
    #|  - Memory: [mid, high]
    #|  - Cost: [high, ?]
    #|verdict: x
    #|```
    #|## Consequences
    #|### Cons / Tradeoffs
  match @validate.parse_and_validate(two_compares) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.compares.length(), 2)
      assert_eq(doc.audit.has_cons_tradeoffs, false)
      assert_eq(doc.audit.unknown_cell_count, 1)
      assert_eq(doc.audit.uncritical_verdicts, [
        { compare_index: 0, verdict_key: "a", verdict_label: "Alpha", },
      ])
      assert_eq(doc.audit.weak_cells, [
        {
          compare_index: 1,
          criterion_index: 0,
          criterion_name: "Memory",
          verdict_rating: @ir.CompareRating::Mid("mid"),
          reason: "lower_than_alternative",
        },
      ])
    }
  }

  // Code block under Cons / Tradeoffs counts as meaningful content
  let code_cons = two_compares + "\n```text\nextra 12 KB wasm size\n```\n"
  match @validate.parse_and_validate(code_cons) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }
}

///|
test "parse_and_validate unclosed ev-compare fence reports E_MD_UNCLOSED_FENCE without cascading YAML noise" {
  let unclosed_cmp =
    #|---
    #|title: Unclosed ev-compare
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: A
    #|  b: B
    #|## Consequences
  match @validate.parse_and_validate(unclosed_cmp) {
    Ok(_) => fail("Expected E_MD_UNCLOSED_FENCE")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_MD_UNCLOSED_FENCE"))
      assert_true(has_diag_code(diags, "E_SECTION_MISSING"))
      assert_true(!has_diag_code(diags, "E_COMPARE_MISSING_KEY"))
      assert_true(!has_diag_code(diags, "E_YAML_SYNTAX"))
    }
  }
}

///|
test "parse_and_validate diagnostic JSON snapshot is stable and deterministic" {
  let doc_str =
    #|---
    #|title: Snapshot check
    #|date: 2026-02-29
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|See [[42]]
    #|## Decision
    #|## Context
    #|## Consequences
  match @validate.parse_and_validate(doc_str) {
    Ok(_) => fail("Expected Err")
    Err(diags) => {
      assert_eq(diags.length(), 3)
      inspect(
        @ir.diagnostics_to_json(diags),
        content="[{\"code\":\"E_FM_INVALID_DATE\",\"plane\":\"plane1\",\"line\":3,\"col\":7,\"message\":\"Frontmatter 'date' must be a valid Gregorian calendar date in YYYY-MM-DD format (got '2026-02-29')\"},{\"code\":\"E_INVALID_ADR_REF\",\"plane\":\"plane1\",\"line\":8,\"col\":5,\"message\":\"Invalid ADR reference '[[42]]': expected 6-digit zero-padded ID such as [[000001]]\"},{\"code\":\"E_SECTION_ORDER\",\"plane\":\"plane1\",\"line\":10,\"col\":1,\"message\":\"Required H2 section '## Context' is out of order (expected Status -> Context -> Decision -> Consequences)\"}]",
      )
    }
  }
}

///|
test "parse_and_validate enforces Plane 1 on ev-compare and ev-tree inside indented list items" {
  let bad_in_list =
    #|---
    #|title: Malformed compare inside 4-space indented list
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|1. Compare options:
    #|
    #|    ```ev-compare
    #|    options:
    #|      a: Option A
    #|      b: Option B
    #|    criteria:
    #|      - Speed: [high, bad_token]
    #|    verdict: a
    #|    ```
    #|
    #|2. Next step
    #|## Consequences
  match @validate.parse_and_validate(bad_in_list) {
    Ok(_) => fail("Expected Plane 1 Err for malformed ev-compare inside list")
    Err(diags) =>
      match find_diag(diags, "E_COMPARE_INVALID_RATING") {
        Some(d) => assert_eq(d.span, { line: 17, col: 23, })
        None =>
          fail(
            "Expected E_COMPARE_INVALID_RATING, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  let valid_in_list =
    #|---
    #|title: Valid compare and tree inside indented list
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|1. Compare options:
    #|
    #|    ```ev-compare
    #|    options:
    #|      a: Option A
    #|      b: Option B
    #|    criteria:
    #|      - Speed: [high, low]
    #|    verdict: a
    #|    ```
    #|
    #|    ```ev-tree
    #|    title: Subtree
    #|    children:
    #|      - Leaf A
    #|      - Leaf B
    #|    ```
    #|
    #|2. Keep ordered list numbering intact
    #|## Consequences
  match @validate.parse_and_validate(valid_in_list) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.compares.length(), 1)
      assert_eq(doc.trees.length(), 1)
      assert_eq(doc.sections[2].blocks.length(), 1)
    }
  }
}

///|
test "parse_and_validate reports exact 1-based column for 2-space indented ev-compare" {
  let indented_cmp =
    #|---
    #|title: Indented compare column span
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|  ```ev-compare
    #|  options:
    #|    a: Option A
    #|    b: Option B
    #|  criteria:
    #|    - Speed: [high, bad_token]
    #|  verdict: a
    #|  ```
    #|## Consequences
  match @validate.parse_and_validate(indented_cmp) {
    Ok(_) => fail("Expected E_COMPARE_INVALID_RATING")
    Err(diags) =>
      match find_diag(diags, "E_COMPARE_INVALID_RATING") {
        Some(d) => assert_eq(d.span, { line: 15, col: 21, })
        None => fail("Expected E_COMPARE_INVALID_RATING")
      }
  }
}

///|
test "parse_and_validate filters placeholder Unknowns and counts table/code/nested unknowns" {
  let placeholders = ["- なし", "- None", "- -", "- N/A", "なし", "none"]
  for ph in placeholders {
    let doc_str = "---\ntitle: Placeholder unknowns\ndate: 2026-04-01\nstatus: proposed\naffected_components: [compiler]\n---\n" +
      "## Status\n## Context\n## Decision\n## Consequences\n### 未確認\n" +
      ph +
      "\n"
    match @validate.parse_and_validate(doc_str) {
      Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
      Ok(doc) => {
        assert_eq(doc.unknowns, [])
        assert_eq(doc.unknown_items, [])
      }
    }
  }

  let table_and_code =
    #|---
    #|title: Structured unknowns
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
    #|### Unknowns
    #|| Question | Owner |
    #|| --- | --- |
    #|| Peak memory | Compiler |
    #|| なし | - |
    #|| Print layout | UI |
    #|
    #|```text
    #|Verify Safari print preview
    #|```
    #|
    #|- Outer question
    #|  - Nested detail
    #|  - なし
  match @validate.parse_and_validate(table_and_code) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.unknowns.length(), 3)
      // 2 non-placeholder table rows + 1 code block + 2 non-placeholder list items = 5
      assert_eq(doc.unknown_items.length(), 5)
    }
  }
}

///|
test "parse_and_validate rejects non-H1 content and duplicate H1 before first H2 section" {
  let para_before =
    #|---
    #|title: Preamble paragraph
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|# Title H1
    #|
    #|Stray preamble paragraph.
    #|
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
  match @validate.parse_and_validate(para_before) {
    Ok(_) => fail("Expected E_CONTENT_BEFORE_SECTION")
    Err(diags) =>
      match find_diag(diags, "E_CONTENT_BEFORE_SECTION") {
        Some(d) => assert_eq(d.span, { line: 9, col: 1, })
        None =>
          fail(
            "Expected E_CONTENT_BEFORE_SECTION, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  let dup_h1 =
    #|---
    #|title: Duplicate H1 before H2
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|# First H1
    #|# Second H1
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
  match @validate.parse_and_validate(dup_h1) {
    Ok(_) => fail("Expected E_CONTENT_BEFORE_SECTION for second H1")
    Err(diags) =>
      match find_diag(diags, "E_CONTENT_BEFORE_SECTION") {
        Some(d) => assert_eq(d.span, { line: 8, col: 1, })
        None => fail("Expected E_CONTENT_BEFORE_SECTION")
      }
  }

  let h3_before =
    #|---
    #|title: H3 before H2
    #|date: 2026-04-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|### Stray H3
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
  match @validate.parse_and_validate(h3_before) {
    Ok(_) => fail("Expected E_CONTENT_BEFORE_SECTION for H3 before H2")
    Err(diags) =>
      match find_diag(diags, "E_CONTENT_BEFORE_SECTION") {
        Some(d) => assert_eq(d.span, { line: 7, col: 1, })
        None => fail("Expected E_CONTENT_BEFORE_SECTION")
      }
  }
}

///|
test "parse_and_validate rejects oversized input over 4 MiB with E_INPUT_TOO_LARGE" {
  let buf = StringBuilder(capacity=4_194_310)
  for _ in 0..<4_194_305 {
    buf.write_char('a')
  }
  match @validate.parse_and_validate(buf.to_string()) {
    Ok(_) => fail("Expected E_INPUT_TOO_LARGE")
    Err(diags) => {
      assert_eq(diags.length(), 1)
      assert_eq(diags[0].code, "E_INPUT_TOO_LARGE")
      assert_eq(diags[0].plane, @ir.Plane::Plane1)
      assert_eq(diags[0].span, { line: 1, col: 1, })
    }
  }
}

///|
test "parse_and_validate_with_schema rejects invalid hand-constructed CorpusSchema invariants" {
  let valid_doc = minimal_valid_adr()
  let base = @ir.CorpusSchema::default_profile_a()

  // Huge id_width must fail immediately with E_CONFIG_INVALID without OOM
  let bad_schemas : Array[@ir.CorpusSchema] = [
    { ..base, id_width: 2_147_483_647, },
    { ..base, id_width: 0, },
    { ..base, id_width: -5, },
    { ..base, id_width: 13, },
    { ..base, section_level: 0, },
    { ..base, section_level: 7, },
    { ..base, status_values: [], },
    { ..base, edge_keys: ["title"], },
    { ..base, edge_keys: ["date"], },
    { ..base, edge_keys: ["status"], },
    { ..base, edge_keys: ["affected_components"], },
  ]
  for schema in bad_schemas {
    match @validate.parse_and_validate_with_schema(valid_doc, schema) {
      Ok(_) =>
        fail("Expected E_CONFIG_INVALID for invalid hand-constructed schema")
      Err(diags) => {
        assert_eq(diags.length(), 1)
        assert_eq(diags[0].code, "E_CONFIG_INVALID")
        assert_eq(diags[0].plane, @ir.Plane::Plane1)
      }
    }
  }
}

///|
test "parse_and_validate_with_schema bounds diagnostic summaries for large schemas without amplification" {
  let reqs : Array[Array[String]] = []
  let statuses : Array[String] = []
  for i = 0; i < 200; i = i + 1 {
    reqs.push(["Sec" + i.to_string()])
    statuses.push("status_" + i.to_string())
  }
  let schema : @ir.CorpusSchema = {
    id_width: 6,
    status_values: statuses,
    field_specs: [
      { name: "title", required: true, is_list: false, min_items: 0, },
      { name: "date", required: true, is_list: false, min_items: 0, },
    ],
    edge_keys: ["depends-on", "supersedes"],
    section_level: 2,
    sections_ordered: true,
    required_sections: reqs,
    from_config: false,
  }

  // Reverse the 200 sections so every section after the first is out of order,
  // and pass an invalid status to trigger format_allowed_statuses.
  let doc_buf = StringBuilder(capacity=8_000)
  doc_buf.write_string(
    "---\ntitle: Large schema stress\ndate: 2026-06-15\nstatus: invalid_state\n---\n",
  )
  for i = 199; i >= 0; i = i - 1 {
    doc_buf.write_string("## Sec")
    doc_buf.write_string(i.to_string())
    doc_buf.write_string("\nBody\n")
  }
  match @validate.parse_and_validate_with_schema(doc_buf.to_string(), schema) {
    Ok(_) =>
      fail("Expected validation errors for invalid status and section order")
    Err(diags) => {
      match find_diag(diags, "E_FM_INVALID_STATUS") {
        Some(d) => {
          assert_true(d.message.contains(", ..."))
          assert_true(d.message.length() <= 360)
        }
        None => fail("Expected E_FM_INVALID_STATUS")
      }
      let mut order_errs = 0
      for d in diags {
        if d.code == "E_SECTION_ORDER" {
          order_errs += 1
          assert_true(d.message.contains(" -> ..."))
          assert_true(d.message.length() <= 360)
        }
      }
      assert_eq(order_errs, 199)
    }
  }

  // Oversized single status value with supplementary Unicode chars truncates cleanly
  let long_buf = StringBuilder(capacity=400)
  for _ in 0..<200 {
    long_buf.write_char('🚀')
  }
  let long_status_schema : @ir.CorpusSchema = {
    ..@ir.CorpusSchema::default_profile_a(),
    status_values: [long_buf.to_string()],
  }
  let doc_bad_status =
    #|---
    #|title: Long status test
    #|date: 2026-06-15
    #|status: wrong
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|## Context
    #|## Decision
    #|## Consequences
  match
    @validate.parse_and_validate_with_schema(doc_bad_status, long_status_schema) {
    Ok(_) => fail("Expected E_FM_INVALID_STATUS")
    Err(diags) =>
      match find_diag(diags, "E_FM_INVALID_STATUS") {
        Some(d) => {
          assert_true(d.message.contains("..."))
          assert_true(d.message.length() <= 360)
        }
        None => fail("Expected E_FM_INVALID_STATUS")
      }
  }
}

///|
test "parse_and_validate extracts bold-lead slots for delimiter-inside, delimiter-outside, and bare-with-children forms" {
  let doc_str =
    #|---
    #|title: Bold-lead slot forms
    #|date: 2026-07-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Context overview.
    #|## Decision
    #|Keep deterministic single-pass slot extraction.
    #|## Consequences
    #|- **得るもの：** 決定論的出力
    #|- **Pros**: Zero runtime dependencies
    #|- **得るもの**：単一ファイル配布
    #|- **Pros**
    #|  - Bare child gain A
    #|  - Bare child gain B
    #|- **Cons**: `wasm` binary grows slightly
    #|- **Risks**. Manual migration step
    #|- **Accepted Risks**
    #|  - Bare child risk
    #|- **見直し条件**。処理時間が 200ms を超えた場合
    #|- **今後の検証ゲート**
    #|  - ベンチマーク比較
    #|- **未確認。** 印刷時の改ページ
    #|- **未確認事項**：
    #|  - 大規模表の描画確認
  match @validate.parse_and_validate(doc_str) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.pros, [
        @ir.Block::Paragraph([@ir.Inline::Text("決定論的出力")]),
        @ir.Block::Paragraph([@ir.Inline::Text("Zero runtime dependencies")]),
        @ir.Block::Paragraph([@ir.Inline::Text("単一ファイル配布")]),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Bare child gain A")]),
          @ir.ListItem::simple([@ir.Inline::Text("Bare child gain B")]),
        ]),
      ])
      assert_eq(doc.cons_tradeoffs, [
        @ir.Block::Paragraph([
          @ir.Inline::Code("wasm"),
          @ir.Inline::Text(" binary grows slightly"),
        ]),
      ])
      assert_eq(doc.risks, [
        @ir.Block::Paragraph([@ir.Inline::Text("Manual migration step")]),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Bare child risk")]),
        ]),
      ])
      assert_eq(doc.revisit_thresholds, [
        @ir.Block::Paragraph([
          @ir.Inline::Text("処理時間が 200ms を超えた場合"),
        ]),
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("ベンチマーク比較")]),
        ]),
      ])
      assert_eq(doc.unknown_items, [
        "印刷時の改ページ", "大規模表の描画確認",
      ])
      assert_eq(doc.unknowns.length(), 2)
      assert_eq(doc.audit.has_cons_tradeoffs, true)
    }
  }
}

///|
test "parse_and_validate applies boundary-prefix matching and rejects non-boundary or substring slot keys" {
  let doc_str =
    #|---
    #|title: Boundary-prefix slot matching
    #|date: 2026-07-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Synthetic ADR for boundary-prefix matching.
    #|## Decision
    #|Match allowlist prefixes only on explicit boundary characters.
    #|## Consequences
    #|- **失うもの・書き換えコスト**：既存テンプレートの修正が必要
    #|- **トレードオフ／制約**：静的出力のみ対応
    #|- **Cons overview**: Extra build validation step
    #|- **Cons / Tradeoffs**: Longest exact term wins
    #|- **引き受けるリスクと後続への先送り**：外部拡張は未対応
    #|- **引き受けるリスクと今後の検証ゲート**：遅延計測は次回に実施
    #|- **得るもの、副次効果**：テストの再現性向上
    #|- **Pros/Gains**: Compact HTML output
    #|- **決定を覆す条件（運用）**：メモリ上限の超過時
    #|- **Unknowns (Perf)**: Cold start latency
    #|- **得るものリスト**：非境界文字リのため不一致
    #|- **プロジェクトのリスク**：先頭一致ではないため不一致
    #|- **得るもの**
    #|- **得るもの** 余分な本文あり
    #|  - 子項目があっても単独形ではない
    #|- **Pros** : space before colon is not delimiter-outside
    #|- **Cons**:: doubled outside colon is rejected
    #|- **Unknowns。。**：doubled inside period is rejected
  match @validate.parse_and_validate(doc_str) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.pros, [
        @ir.Block::Paragraph([@ir.Inline::Text("テストの再現性向上")]),
        @ir.Block::Paragraph([@ir.Inline::Text("Compact HTML output")]),
      ])
      assert_eq(doc.cons_tradeoffs, [
        @ir.Block::Paragraph([
          @ir.Inline::Text("既存テンプレートの修正が必要"),
        ]),
        @ir.Block::Paragraph([@ir.Inline::Text("静的出力のみ対応")]),
        @ir.Block::Paragraph([@ir.Inline::Text("Extra build validation step")]),
        @ir.Block::Paragraph([@ir.Inline::Text("Longest exact term wins")]),
      ])
      assert_eq(doc.risks, [
        @ir.Block::Paragraph([@ir.Inline::Text("外部拡張は未対応")]),
        @ir.Block::Paragraph([
          @ir.Inline::Text("遅延計測は次回に実施"),
        ]),
      ])
      assert_eq(doc.revisit_thresholds, [
        @ir.Block::Paragraph([@ir.Inline::Text("メモリ上限の超過時")]),
      ])
      assert_eq(doc.unknown_items, ["Cold start latency"])
      assert_eq(doc.audit.has_cons_tradeoffs, true)
    }
  }
}

///|
test "parse_and_validate recognizes new Unknowns terms with preserved section scoping and placeholder filtering" {
  let doc_str =
    #|---
    #|title: New Unknowns terms and scoping
    #|date: 2026-07-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|- **未決事項**：キャッシュ上限の決定
    #|- **確かめていない範囲**：巨大文書でのメモリ消費
    #|- **得るもの**：Context 配下は Pros に昇格しない
    #|- **未決事項**：なし
    #|## Decision
    #|- **未決事項**：Decision 配下は Unknowns に昇格しない
    #|## Consequences
    #|- **未決事項・運用**：ログ保管期間
    #|- **確かめていない範囲（端末）**
    #|  - モバイル印刷レイアウト
    #|- **未決事項**：キャッシュ上限の決定
    #|- **得るもの**：なし
    #|- **失うもの**：-
    #|- **Risks**: none
    #|- **Unknowns**: N/A
  match @validate.parse_and_validate(doc_str) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.unknown_items, [
        "キャッシュ上限の決定", "巨大文書でのメモリ消費", "ログ保管期間",
        "モバイル印刷レイアウト",
      ])
      assert_eq(doc.unknowns.length(), 4)
      assert_eq(doc.pros, [])
      assert_eq(doc.cons_tradeoffs, [])
      assert_eq(doc.risks, [])
      assert_eq(doc.revisit_thresholds, [])
      assert_eq(doc.audit.has_cons_tradeoffs, false)
    }
  }
}

///|
test "parse_and_validate sets Plane 2 has_cons_tradeoffs for delimiter-outside, bare, and prefix-matched Cons leads" {
  let prefix =
    #|---
    #|title: Plane 2 Cons detection via bold leads
    #|date: 2026-07-01
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Compare options.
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
    #|
  // 1. Delimiter-outside exact match
  match
    @validate.parse_and_validate(
      prefix + "- **失うもの**：ビルド時間が増加する\n",
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }

  // 2. Delimiter-outside + boundary-prefix match
  match
    @validate.parse_and_validate(
      prefix +
      "- **失うもの・書き換えコスト**：既存資産の移行が必要\n",
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }

  // 3. Bare bold with child block
  match @validate.parse_and_validate(prefix + "- **Cons**\n  - Extra step\n") {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.audit.has_cons_tradeoffs, true)
      assert_eq(doc.audit.uncritical_verdicts, [])
    }
  }

  // 4. Non-boundary suffix must NOT satisfy has_cons_tradeoffs
  match
    @validate.parse_and_validate(
      prefix + "- **失うものリスト**：非境界のため不一致\n",
    ) {
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.audit.has_cons_tradeoffs, false)
      assert_eq(doc.audit.uncritical_verdicts.length(), 1)
    }
  }
}
