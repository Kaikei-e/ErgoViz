///|
fn real_ergoviz_docdag_yaml() -> String {
  (
    #|preset: adr
    #|dir: docs/ADR
    #|id_width: 6
    #|
    #|# ADRs use bare NNNNNN.md filenames without a title slug.
    #|filename: "{id}.md"
    #|
    #|template: docs/ADR/template.md
    #|
    #|status_values: [proposed, accepted, superseded, withdrawn]
    #|
    #|acyclic_union: true
    #|
    #|references:
    #|  dangling: error
    #|  pattern: '^(?i)(?:adr-?)?(\d{6})$'
    #|  scan: [body, frontmatter]
    #|
    #|sections:
    #|  required: ["Status", "Context", "Decision", "Consequences"]
    #|  level: 2
    #|  ordered: true
    #|
    #|fields:
    #|  title:
    #|    required: true
    #|  date:
    #|    required: true
    #|  affected_components:
    #|    type: list
    #|    required: true
    #|    min_items: 1
    #|    one_of:
    #|      - compiler
    #|      - harness
    #|      - docs
    #|      - ci
    #|      - tooling
    #|      - repo-wide
    #|  tags:
    #|    type: list
    #|
    #|structural:
    #|  missing_frontmatter: error
    #|  unstructured_supersedes: error
    #|  unmanaged_file: error
    #|
    #|rules:
    #|  - name: status_drift
    #|    severity: error
    #|    when:
    #|      via_inbound:
    #|        edge: supersedes
    #|        attr:
    #|          status: { subset_of: [accepted, superseded] }
    #|      attr:
    #|        status: { not: superseded }
    #|    message: "has inbound supersedes but status is not superseded"
    #|  - name: superseded_orphan
    #|    severity: error
    #|    when:
    #|      not_inbound: supersedes
    #|      attr:
    #|        status: { eq: superseded }
    #|    message: "status is superseded but no document supersedes it"
    #|  - name: accepted_depends_on_withdrawn
    #|    severity: error
    #|    when:
    #|      attr:
    #|        status: { eq: accepted }
    #|      via:
    #|        edge: depends-on
    #|        attr:
    #|          status: { eq: withdrawn }
    #|    message: "accepted document depends on a withdrawn document"
    #|
  )
}

///|
fn jp_4digit_docdag_yaml() -> String {
  (
    #|preset: adr
    #|dir: docs/adr
    #|id_width: 4
    #|sections:
    #|  required:
    #|    - "ステータス|Status"
    #|    - "コンテキスト|背景|Context"
    #|    - "決定|Decision"
    #|    - "根拠（調査結果・出典）|根拠"
    #|    - "影響とトレードオフ|帰結|Consequences"
    #|  level: 2
    #|  ordered: true
    #|
  )
}

///|
test "parse_docdag_schema parses real ErgoViz docdag.yaml into exact default Profile A schema" {
  match @validate.parse_docdag_schema(real_ergoviz_docdag_yaml()) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(schema) => assert_eq(schema, @ir.CorpusSchema::default_profile_a())
  }
}

///|
test "parse_docdag_schema parses 4-digit Japanese docdag.yaml with pipe aliases and no fields" {
  match @validate.parse_docdag_schema(jp_4digit_docdag_yaml()) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(schema) => {
      assert_eq(schema.id_width, 4)
      assert_eq(schema.status_values, [
        "proposed", "accepted", "superseded", "withdrawn",
      ])
      assert_eq(schema.field_specs, [
        { name: "title", required: true, is_list: false, min_items: 0, },
        { name: "date", required: true, is_list: false, min_items: 0, },
        { name: "tags", required: false, is_list: true, min_items: 0, },
      ])
      assert_eq(schema.edge_keys, ["depends-on", "supersedes"])
      assert_eq(schema.section_level, 2)
      assert_eq(schema.sections_ordered, true)
      assert_eq(schema.required_sections, [
        ["ステータス", "Status"],
        ["コンテキスト", "背景", "Context"],
        ["決定", "Decision"],
        ["根拠（調査結果・出典）", "根拠"],
        ["影響とトレードオフ", "帰結", "Consequences"],
      ])
    }
  }
}

///|
test "parse_docdag_schema handles omitted sections, custom fields/edges/statuses, and BOM+CRLF" {
  let cfg = "\u{feff}preset: adr\r\n" +
    "id_width: 12\r\n" +
    "status_values: [draft, accepted, deprecated]\r\n" +
    "fields:\r\n" +
    "  owner:\r\n" +
    "    required: true\r\n" +
    "    type: string\r\n" +
    "  reviewers:\r\n" +
    "    type: list\r\n" +
    "    required: false\r\n" +
    "    min_items: 2\r\n" +
    "edges:\r\n" +
    "  - name: parent\r\n" +
    "    key: depends-on\r\n" +
    "  - name: relates-to\r\n"
  match @validate.parse_docdag_schema(cfg) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(schema) => {
      assert_eq(schema.id_width, 12)
      assert_eq(schema.status_values, ["draft", "accepted", "deprecated"])
      assert_eq(schema.section_level, 2)
      assert_eq(schema.sections_ordered, true)
      assert_eq(schema.required_sections, [])
      assert_eq(schema.edge_keys, ["depends-on", "relates-to"])
      assert_eq(schema.field_specs, [
        { name: "title", required: true, is_list: false, min_items: 0, },
        { name: "date", required: true, is_list: false, min_items: 0, },
        { name: "owner", required: true, is_list: false, min_items: 0, },
        { name: "reviewers", required: false, is_list: true, min_items: 2, },
      ])
    }
  }
}

///|
test "parse_docdag_schema preserves exact line numbers after skipped rules block" {
  let cfg =
    #|preset: adr
    #|rules:
    #|  - name: status_drift
    #|    when:
    #|      attr:
    #|        status: { eq: superseded }
    #|    # comment with & * << !! inside rules is allowed
    #|    message: "quoted & * << !! is also allowed"
    #|id_width: 99
  match @validate.parse_docdag_schema(cfg) {
    Ok(_) => fail("Expected E_CONFIG_INVALID on line 9")
    Err(diags) =>
      match find_diag(diags, "E_CONFIG_INVALID") {
        Some(d) => assert_eq(d.span.line, 9)
        None =>
          fail(
            "Expected E_CONFIG_INVALID, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }
}

///|
test "parse_docdag_schema rejects invalid preset, id_width, non-mapping, sections, fields, and edges" {
  // Unsupported preset
  match @validate.parse_docdag_schema("preset: spec\n") {
    Ok(_) => fail("Expected E_CONFIG_UNSUPPORTED_PRESET")
    Err(diags) =>
      assert_true(has_diag_code(diags, "E_CONFIG_UNSUPPORTED_PRESET"))
  }

  // Invalid id_width values
  let bad_widths = [
    "id_width: 0\n", "id_width: 13\n", "id_width: 99\n", "id_width: -1\n", "id_width: abc\n",
  ]
  for cfg in bad_widths {
    match @validate.parse_docdag_schema(cfg) {
      Ok(_) => fail("Expected E_CONFIG_INVALID for \{cfg}")
      Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
    }
  }

  // Non-mapping top level
  match @validate.parse_docdag_schema("- one\n- two\n") {
    Ok(_) => fail("Expected E_CONFIG_NOT_MAPPING")
    Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_NOT_MAPPING"))
  }

  // Empty status_values
  match @validate.parse_docdag_schema("status_values: []\n") {
    Ok(_) => fail("Expected E_CONFIG_INVALID for empty status_values")
    Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
  }

  // Invalid sections (level out of range, bad ordered, empty pipe alternative)
  let bad_sections =
    #|sections:
    #|  level: 7
    #|  ordered: maybe
    #|  required:
    #|    - "Status|"
  match @validate.parse_docdag_schema(bad_sections) {
    Ok(_) => fail("Expected E_CONFIG_INVALID for invalid sections")
    Err(diags) => {
      let mut count = 0
      for d in diags {
        if d.code == "E_CONFIG_INVALID" {
          count += 1
        }
      }
      assert_eq(count, 3)
    }
  }

  // Invalid fields and edges
  let bad_fields_edges =
    #|fields:
    #|  title:
    #|    type: list
    #|  bad_field: scalar_not_mapping
    #|  bad_min:
    #|    type: list
    #|    min_items: -1
    #|edges:
    #|  - acyclic: true
  match @validate.parse_docdag_schema(bad_fields_edges) {
    Ok(_) => fail("Expected E_CONFIG_INVALID for invalid fields and edges")
    Err(diags) => {
      let mut count = 0
      for d in diags {
        if d.code == "E_CONFIG_INVALID" {
          count += 1
        }
      }
      assert_true(count >= 4)
    }
  }
}

///|
test "parse_docdag_schema fails closed on forbidden YAML features and tabs both outside and inside rules" {
  // Anchor outside rules
  match @validate.parse_docdag_schema("preset: &a adr\n") {
    Ok(_) => fail("Expected anchor rejection")
    Err(diags) => assert_true(has_diag_code(diags, "E_YAML_FORBIDDEN_FEATURE"))
  }

  // Tab indentation outside rules
  match @validate.parse_docdag_schema("sections:\n\tlevel: 2\n") {
    Ok(_) => fail("Expected tab rejection")
    Err(diags) => assert_true(has_diag_code(diags, "E_YAML_TAB_INDENT"))
  }

  // Tab indentation inside skipped rules block
  let tab_in_rules = "preset: adr\nrules:\n\t- name: r1\n"
  match @validate.parse_docdag_schema(tab_in_rules) {
    Ok(_) => fail("Expected tab rejection inside rules")
    Err(diags) =>
      match find_diag(diags, "E_YAML_TAB_INDENT") {
        Some(d) => assert_eq(d.span.line, 3)
        None => fail("Expected E_YAML_TAB_INDENT")
      }
  }

  // Anchor inside skipped rules block
  let anchor_in_rules =
    #|preset: adr
    #|rules:
    #|  - name: &r1 status_drift
    #|    severity: error
  match @validate.parse_docdag_schema(anchor_in_rules) {
    Ok(_) => fail("Expected anchor rejection inside rules")
    Err(diags) =>
      match find_diag(diags, "E_YAML_FORBIDDEN_FEATURE") {
        Some(d) => assert_eq(d.span.line, 3)
        None => fail("Expected E_YAML_FORBIDDEN_FEATURE")
      }
  }

  // Alias inside skipped rules block
  let alias_in_rules =
    #|preset: adr
    #|rules:
    #|  - name: status_drift
    #|    when:
    #|      attr: { status: *base }
  match @validate.parse_docdag_schema(alias_in_rules) {
    Ok(_) => fail("Expected alias rejection inside rules")
    Err(diags) =>
      match find_diag(diags, "E_YAML_FORBIDDEN_FEATURE") {
        Some(d) => assert_eq(d.span.line, 5)
        None => fail("Expected E_YAML_FORBIDDEN_FEATURE")
      }
  }

  // Merge key inside skipped rules block
  let merge_in_rules =
    #|preset: adr
    #|rules:
    #|  - name: status_drift
    #|    <<: base
  match @validate.parse_docdag_schema(merge_in_rules) {
    Ok(_) => fail("Expected merge key rejection inside rules")
    Err(diags) =>
      match find_diag(diags, "E_YAML_FORBIDDEN_FEATURE") {
        Some(d) => assert_eq(d.span.line, 4)
        None => fail("Expected E_YAML_FORBIDDEN_FEATURE")
      }
  }

  // Tag (!!) inside skipped rules block
  let tag_in_rules =
    #|preset: adr
    #|rules:
    #|  - name: !!str status_drift
  match @validate.parse_docdag_schema(tag_in_rules) {
    Ok(_) => fail("Expected tag rejection inside rules")
    Err(diags) =>
      match find_diag(diags, "E_YAML_FORBIDDEN_FEATURE") {
        Some(d) => assert_eq(d.span.line, 3)
        None => fail("Expected E_YAML_FORBIDDEN_FEATURE")
      }
  }

  // 4 MiB overflow
  let buf = StringBuilder(capacity=4_194_310)
  for _ in 0..<4_194_305 {
    buf.write_char('a')
  }
  match @validate.parse_docdag_schema(buf.to_string()) {
    Ok(_) => fail("Expected E_INPUT_TOO_LARGE")
    Err(diags) => assert_eq(diags[0].code, "E_INPUT_TOO_LARGE")
  }
}

///|
test "parse_and_validate_with_schema validates 4-digit Japanese ADR with aliases and Consequences H3 slots" {
  let schema = match @validate.parse_docdag_schema(jp_4digit_docdag_yaml()) {
    Ok(s) => s
    Err(diags) =>
      fail("unexpected schema error: \{@ir.diagnostics_to_json(diags)}")
  }
  let adr =
    #|---
    #|title: 4桁日本語ADRのテスト
    #|date: 2026-06-15
    #|status: accepted
    #|tags: [architecture]
    #|depends-on:
    #|  - "0049"
    #|---
    #|# ADR-0050: 4桁日本語ADRのテスト
    #|
    #|## ステータス
    #|
    #|Accepted
    #|
    #|## 背景
    #|
    #|先行決定 [[0049]] を踏まえる。
    #|
    #|## 決定
    #|
    #|純粋スキーマ注入を採用する。
    #|
    #|## 根拠
    #|
    #|ベンチマークで確認済み。
    #|
    #|## 影響とトレードオフ
    #|
    #|### 未確認
    #|
    #|- 大規模コーパスでの性能。
    #|
    #|### 決定を覆す条件（Threshold）
    #|
    #|- 処理時間が 500ms を超えた場合。
    #|
    #|### Cons / Tradeoffs
    #|
    #|- 設定ファイルの管理が必要。
  match @validate.parse_and_validate_with_schema(adr, schema) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.frontmatter.title, "4桁日本語ADRのテスト")
      assert_eq(doc.frontmatter.affected_components, [])
      assert_eq(doc.frontmatter.tags, ["architecture"])
      assert_eq(doc.frontmatter.depends_on, ["0049"])
      assert_eq(doc.adr_refs, ["0049"])
      assert_eq(doc.sections.length(), 5)
      assert_eq(doc.sections[0].kind, @ir.SectionKind::Status)
      assert_eq(doc.sections[1].kind, @ir.SectionKind::Other("背景"))
      assert_eq(doc.sections[2].kind, @ir.SectionKind::Decision)
      assert_eq(doc.sections[3].kind, @ir.SectionKind::Other("根拠"))
      assert_eq(doc.sections[4].kind, @ir.SectionKind::Consequences)
      assert_eq(doc.unknown_items, ["大規模コーパスでの性能。"])
      assert_eq(doc.revisit_thresholds.length(), 1)
      assert_eq(doc.cons_tradeoffs.length(), 1)
      assert_true(doc.audit.has_cons_tradeoffs)
    }
  }
}

///|
test "parse_and_validate_with_schema enforces id_width=4 strictly and rejects undeclared fields" {
  let schema = match @validate.parse_docdag_schema(jp_4digit_docdag_yaml()) {
    Ok(s) => s
    Err(diags) =>
      fail("unexpected schema error: \{@ir.diagnostics_to_json(diags)}")
  }
  let bad_adr =
    #|---
    #|title: Wrong width and undeclared field
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|depends-on:
    #|  - "000001"
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|See [[000001]] instead of [[0049]].
    #|## Decision
    #|Dec
    #|## 根拠
    #|Ref
    #|## 帰結
    #|### 未確認
    #|- Item
  match @validate.parse_and_validate_with_schema(bad_adr, schema) {
    Ok(_) =>
      fail("Expected validation errors for 6-digit IDs and undeclared field")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_FM_UNKNOWN_KEY"))
      assert_true(has_diag_code(diags, "E_FM_INVALID_EDGE"))
      match find_diag(diags, "E_INVALID_ADR_REF") {
        Some(d) => {
          assert_true(d.message.contains("4-digit"))
          assert_true(d.message.contains("[[0001]]"))
        }
        None => fail("Expected E_INVALID_ADR_REF")
      }
    }
  }
}

///|
test "parse_and_validate_with_schema supports custom statuses, custom fields/edges, unordered sections, and H3 level" {
  let cfg =
    #|preset: adr
    #|id_width: 4
    #|status_values: [draft, accepted]
    #|sections:
    #|  level: 3
    #|  ordered: false
    #|  required:
    #|    - "Context|コンテキスト"
    #|    - "Decision|決定"
    #|fields:
    #|  owner:
    #|    required: true
    #|  reviewers:
    #|    type: list
    #|    required: true
    #|    min_items: 2
    #|edges:
    #|  - key: relates-to
  let schema = match @validate.parse_docdag_schema(cfg) {
    Ok(s) => s
    Err(diags) =>
      fail("unexpected schema error: \{@ir.diagnostics_to_json(diags)}")
  }
  let good_adr =
    #|---
    #|title: Custom schema test
    #|date: 2026-06-15
    #|status: draft
    #|owner: alice
    #|reviewers: [bob, carol]
    #|relates-to: ["0010"]
    #|---
    #|# Title H1
    #|### 決定
    #|Out of order is allowed when ordered=false.
    #|### コンテキスト
    #|See [[0010]].
  match @validate.parse_and_validate_with_schema(good_adr, schema) {
    Err(diags) =>
      fail("Expected Ok, got diagnostics: \{@ir.diagnostics_to_json(diags)}")
    Ok(doc) => {
      assert_eq(doc.frontmatter.status, @ir.AdrStatus::Custom("draft"))
      assert_eq(doc.sections.length(), 2)
      assert_eq(doc.sections[0].kind, @ir.SectionKind::Decision)
      assert_eq(doc.sections[1].kind, @ir.SectionKind::Context)
      assert_eq(doc.adr_refs, ["0010"])
    }
  }

  // Duplicate required section via different pipe alias must still fail,
  // excluded standard status 'proposed' must fail, missing owner & too few reviewers must fail.
  let bad_adr =
    #|---
    #|title: Custom schema failures
    #|date: 2026-06-15
    #|status: proposed
    #|reviewers: [only-one]
    #|depends-on: ["0010"]
    #|---
    #|### Context
    #|First
    #|### コンテキスト
    #|Duplicate via alias
  match @validate.parse_and_validate_with_schema(bad_adr, schema) {
    Ok(_) => fail("Expected multiple schema errors")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_FM_INVALID_STATUS"))
      assert_true(has_diag_code(diags, "E_FM_MISSING_FIELD"))
      assert_true(has_diag_code(diags, "E_FM_INVALID_FIELD"))
      assert_true(has_diag_code(diags, "E_FM_UNKNOWN_KEY"))
      assert_true(has_diag_code(diags, "E_SECTION_DUPLICATE"))
      assert_true(has_diag_code(diags, "E_SECTION_MISSING"))
    }
  }
}

///|
test "parse_and_validate_with_schema allows arbitrary H2s when sections omitted and enforces content-before-section" {
  let cfg =
    #|preset: adr
    #|rules:
    #|- name: zero_indent_rule
    #|  when: { eq: x }
    #|id_width: 4
  let schema = match @validate.parse_docdag_schema(cfg) {
    Ok(s) => s
    Err(diags) =>
      fail("unexpected schema error: \{@ir.diagnostics_to_json(diags)}")
  }
  assert_eq(schema.id_width, 4)
  assert_eq(schema.required_sections, [])

  let valid_arbitrary =
    #|---
    #|title: Freeform sections
    #|date: 2026-06-15
    #|status: proposed
    #|---
    #|# Title
    #|## Background
    #|Details referencing [[0042]].
  match @validate.parse_and_validate_with_schema(valid_arbitrary, schema) {
    Ok(doc) => {
      assert_eq(doc.sections.length(), 1)
      assert_eq(doc.adr_refs, ["0042"])
    }
    Err(diags) => fail("Expected Ok, got \{@ir.diagnostics_to_json(diags)}")
  }

  let content_before =
    #|---
    #|title: Content before H2
    #|date: 2026-06-15
    #|status: proposed
    #|---
    #|Stray paragraph before any H2.
    #|## Background
    #|Body
  match @validate.parse_and_validate_with_schema(content_before, schema) {
    Ok(_) => fail("Expected E_CONTENT_BEFORE_SECTION")
    Err(diags) => assert_true(has_diag_code(diags, "E_CONTENT_BEFORE_SECTION"))
  }
}

///|
test "parse_docdag_schema rejects unclosed quotes inside rules, invalid inline rules, and indented root mappings" {
  // Multi-line double-quoted string inside rules attempting quote-state inversion
  let unclosed_dq =
    #|preset: adr
    #|rules:
    #|  - name: r1
    #|    message: "unclosed line
    #|    when: &a { status: *b }
  match @validate.parse_docdag_schema(unclosed_dq) {
    Ok(_) => fail("Expected E_YAML_UNCLOSED_QUOTE for unclosed double quote")
    Err(diags) =>
      match find_diag(diags, "E_YAML_UNCLOSED_QUOTE") {
        Some(d) => {
          assert_eq(d.span.line, 4)
          assert_eq(d.span.col, 14)
        }
        None =>
          fail(
            "Expected E_YAML_UNCLOSED_QUOTE, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  // Multi-line single-quoted string inside rules hiding merge key and tag
  let unclosed_sq =
    #|preset: adr
    #|rules:
    #|  - name: 'unclosed single
    #|    <<: !!str base
  match @validate.parse_docdag_schema(unclosed_sq) {
    Ok(_) => fail("Expected E_YAML_UNCLOSED_QUOTE for unclosed single quote")
    Err(diags) =>
      match find_diag(diags, "E_YAML_UNCLOSED_QUOTE") {
        Some(d) => {
          assert_eq(d.span.line, 3)
          assert_eq(d.span.col, 11)
        }
        None =>
          fail(
            "Expected E_YAML_UNCLOSED_QUOTE, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  // Trailing backslash at EOL inside double quote is also unclosed
  let trailing_bs = "preset: adr\nrules:\n  - message: \"unclosed\\\n"
  match @validate.parse_docdag_schema(trailing_bs) {
    Ok(_) => fail("Expected E_YAML_UNCLOSED_QUOTE for trailing backslash")
    Err(diags) => assert_true(has_diag_code(diags, "E_YAML_UNCLOSED_QUOTE"))
  }

  // Plain scalar apostrophe inside rules does not falsely trigger unclosed quote
  let plain_apostrophe =
    #|preset: adr
    #|rules:
    #|  - name: r1
    #|    message: don't trigger false positive
  match @validate.parse_docdag_schema(plain_apostrophe) {
    Err(diags) =>
      fail(
        "Expected plain scalar apostrophe to pass, got \{@ir.diagnostics_to_json(diags)}",
      )
    Ok(schema) => assert_eq(schema.id_width, 6)
  }

  // Block scalar inline value on rules: must fail closed with E_YAML_FORBIDDEN_FEATURE
  let rules_pipe =
    #|rules: |
    #|  preset: adr
  match @validate.parse_docdag_schema(rules_pipe) {
    Ok(_) => fail("Expected E_YAML_FORBIDDEN_FEATURE for 'rules: |'")
    Err(diags) =>
      match find_diag(diags, "E_YAML_FORBIDDEN_FEATURE") {
        Some(d) => assert_eq(d.span, { line: 1, col: 8, })
        None =>
          fail(
            "Expected E_YAML_FORBIDDEN_FEATURE, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  let rules_folded =
    #|rules: >-
    #|  preset: adr
  match @validate.parse_docdag_schema(rules_folded) {
    Ok(_) => fail("Expected E_YAML_FORBIDDEN_FEATURE for 'rules: >-'")
    Err(diags) => assert_true(has_diag_code(diags, "E_YAML_FORBIDDEN_FEATURE"))
  }

  // Inline unclosed quote and non-sequence inline values on rules: must fail closed
  match @validate.parse_docdag_schema("preset: adr\nrules: \"unclosed\n") {
    Ok(_) => fail("Expected rejection for 'rules: \"unclosed'")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_YAML_UNCLOSED_QUOTE"))
      assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
    }
  }

  let bad_inline_rules = [
    "preset: adr\nrules: foo\n", "preset: adr\nrules: {a: 1}\n", "preset: adr\nrules: [unclosed\n",
    "preset: adr\nrules: [][]\n", "preset: adr\nrules: [{ a: 1 ]\n", "preset: adr\nrules: [] trailing\n",
  ]
  for cfg in bad_inline_rules {
    match @validate.parse_docdag_schema(cfg) {
      Ok(_) => fail("Expected E_CONFIG_INVALID for \{cfg}")
      Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
    }
  }

  // Valid single-line inline sequence values on rules: still pass
  let valid_inline_rules = [
    "preset: adr\nrules: []\n", "preset: adr\nrules: [ ] # empty rules\n", "preset: adr\nrules: [{ name: r1, when: { eq: \"x]y\" } }] # inline rule\n",
  ]
  for cfg in valid_inline_rules {
    match @validate.parse_docdag_schema(cfg) {
      Err(diags) =>
        fail("Expected Ok for \{cfg}, got \{@ir.diagnostics_to_json(diags)}")
      Ok(schema) => assert_eq(schema.id_width, 6)
    }
  }

  // Indented root mapping with col-0 rules: must not swallow indented sibling keys
  let indented_root =
    #|  preset: adr
    #|rules:
    #|  - name: r1
    #|  id_width: 999
  match @validate.parse_docdag_schema(indented_root) {
    Ok(_) => fail("Expected E_YAML_BAD_INDENT for indented root mapping")
    Err(diags) =>
      match find_diag(diags, "E_YAML_BAD_INDENT") {
        Some(d) => assert_eq(d.span, { line: 1, col: 3, })
        None =>
          fail(
            "Expected E_YAML_BAD_INDENT, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  // Indented root mapping even without rules: must fail closed
  match @validate.parse_docdag_schema("  preset: adr\n") {
    Ok(_) => fail("Expected E_YAML_BAD_INDENT for indented root")
    Err(diags) =>
      match find_diag(diags, "E_YAML_BAD_INDENT") {
        Some(d) => assert_eq(d.span, { line: 1, col: 3, })
        None =>
          fail(
            "Expected E_YAML_BAD_INDENT, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }
}

///|
test "parse_docdag_schema handles thousands of repeated anchor errors in linear time" {
  let buf = StringBuilder(capacity=40_000)
  buf.write_string("preset: adr\nrules:\n")
  for i = 0; i < 4000; i = i + 1 {
    buf.write_string("  - name: &a")
    buf.write_string(i.to_string())
    buf.write_string(" v\n")
  }
  match @validate.parse_docdag_schema(buf.to_string()) {
    Ok(_) => fail("Expected E_YAML_FORBIDDEN_FEATURE")
    Err(diags) => {
      assert_eq(diags.length(), 4000)
      assert_eq(diags[0].code, "E_YAML_FORBIDDEN_FEATURE")
      assert_eq(diags[0].span, { line: 3, col: 11, })
      assert_eq(diags[3999].span, { line: 4002, col: 11, })
    }
  }
}

///|
test "parse_docdag_schema rejects edge, field, and reserved core frontmatter key collisions" {
  // Explicit field colliding with default edge key 'depends-on'
  let field_default_edge =
    #|preset: adr
    #|fields:
    #|  depends-on:
    #|    required: true
    #|    type: list
  match @validate.parse_docdag_schema(field_default_edge) {
    Ok(_) =>
      fail("Expected E_CONFIG_INVALID for depends-on field/edge collision")
    Err(diags) =>
      match find_diag(diags, "E_CONFIG_INVALID") {
        Some(d) => assert_eq(d.span.line, 3)
        None =>
          fail(
            "Expected E_CONFIG_INVALID, got \{@ir.diagnostics_to_json(diags)}",
          )
      }
  }

  // Explicit field colliding with default edge key 'supersedes'
  let field_supersedes =
    #|preset: adr
    #|fields:
    #|  supersedes:
    #|    type: list
  match @validate.parse_docdag_schema(field_supersedes) {
    Ok(_) =>
      fail("Expected E_CONFIG_INVALID for supersedes field/edge collision")
    Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
  }

  // Reserved core frontmatter keys rejected as edges
  for core_key in ["title", "date", "status"] {
    let cfg = "preset: adr\nedges:\n  - key: \{core_key}\n"
    match @validate.parse_docdag_schema(cfg) {
      Ok(_) =>
        fail("Expected E_CONFIG_INVALID for reserved core edge '\{core_key}'")
      Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
    }
  }

  // Explicit edge colliding with default 'tags' field when fields is omitted
  let edge_default_tags =
    #|preset: adr
    #|edges:
    #|  - key: tags
  match @validate.parse_docdag_schema(edge_default_tags) {
    Ok(_) =>
      fail("Expected E_CONFIG_INVALID for edge colliding with default tags")
    Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
  }

  // Explicit custom field colliding with explicit custom edge
  let custom_collision =
    #|preset: adr
    #|fields:
    #|  relates:
    #|    required: true
    #|    type: list
    #|edges:
    #|  - key: relates
  match @validate.parse_docdag_schema(custom_collision) {
    Ok(_) => fail("Expected E_CONFIG_INVALID for custom field/edge collision")
    Err(diags) => assert_true(has_diag_code(diags, "E_CONFIG_INVALID"))
  }

  // Explicitly overriding edges to [] allows 'depends-on' as a field without collision
  let disjoint_override =
    #|preset: adr
    #|fields:
    #|  depends-on:
    #|    type: list
    #|edges: []
  match @validate.parse_docdag_schema(disjoint_override) {
    Err(diags) =>
      fail(
        "Expected Ok when edges is explicitly empty, got \{@ir.diagnostics_to_json(diags)}",
      )
    Ok(schema) => assert_eq(schema.edge_keys, [])
  }
}
