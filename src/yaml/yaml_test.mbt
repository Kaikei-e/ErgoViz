///|
fn assert_err_code(
  res : Result[@yaml.YamlNode, Array[@yaml.YamlError]],
  expected_code : String,
  expected_line~ : Int32 = 0,
  expected_col~ : Int32 = 0,
) -> Unit raise {
  match res {
    Ok(_) => fail("expected error \{expected_code}, got Ok")
    Err(errs) => {
      assert_true(errs.length() > 0)
      let first = errs[0]
      assert_eq(first.code, expected_code)
      if expected_line > 0 {
        assert_eq(first.span.line, expected_line)
      }
      if expected_col > 0 {
        assert_eq(first.span.col, expected_col)
      }
    }
  }
}

///|
test "parse valid ADR frontmatter with Japanese, comments, and exact spans" {
  let input =
    #|# Header comment
    #|title: MoonBit コンパイラ基盤向けに docdag.yaml とハーネスを拡張する
    #|date: 2026-12-05 # release date
    #|status: proposed
    #|tags: [compiler, harness] # inline tags
    #|affected_components:
    #|  - compiler
    #|  - docs
    #|depends-on:
    #|  - "000001"
    #|supersedes: ["000000"]
    #|# Trailing comment
  let res = @yaml.parse_yaml(input)
  guard res is Ok(root) else { fail("expected Ok") }
  assert_eq(root.span, { line: 2, col: 1, })
  guard root.value is Mapping(entries) else { fail("expected Mapping") }
  assert_eq(entries.length(), 7)
  assert_eq(entries[0].key, "title")
  assert_eq(entries[0].key_span, { line: 2, col: 1, })
  assert_eq(
    entries[0].value,
    Scalar(
      "MoonBit コンパイラ基盤向けに docdag.yaml とハーネスを拡張する",
    ),
  )
  assert_eq(entries[0].value_span, { line: 2, col: 8, })
  assert_eq(entries[1].key, "date")
  assert_eq(entries[1].value, Scalar("2026-12-05"))
  assert_eq(entries[1].value_span, { line: 3, col: 7, })
  assert_eq(entries[2].key, "status")
  assert_eq(entries[2].value, Scalar("proposed"))
  assert_eq(entries[3].key, "tags")
  assert_eq(entries[3].value_span, { line: 5, col: 7, })
  guard entries[3].value is Sequence(tags) else { fail("expected Sequence") }
  assert_eq(tags.length(), 2)
  assert_eq(tags[0], { value: Scalar("compiler"), span: { line: 5, col: 8, }, })
  assert_eq(tags[1], { value: Scalar("harness"), span: { line: 5, col: 18, }, })
  assert_eq(entries[4].key, "affected_components")
  assert_eq(entries[4].value_span, { line: 7, col: 3, })
  guard entries[4].value is Sequence(comps) else { fail("expected Sequence") }
  assert_eq(comps.length(), 2)
  assert_eq(comps[0], { value: Scalar("compiler"), span: { line: 7, col: 5, }, })
  assert_eq(comps[1], { value: Scalar("docs"), span: { line: 8, col: 5, }, })
  assert_eq(entries[5].key, "depends-on")
  guard entries[5].value is Sequence(deps) else { fail("expected Sequence") }
  assert_eq(deps[0], { value: Scalar("000001"), span: { line: 10, col: 5, }, })
  assert_eq(entries[6].key, "supersedes")
  guard entries[6].value is Sequence(sups) else { fail("expected Sequence") }
  assert_eq(sups[0], { value: Scalar("000000"), span: { line: 11, col: 14, }, })
}

///|
test "parse valid ev-compare block with Japanese criteria and quoted colons" {
  let input =
    #|options:
    #|  subset: 自前厳格サブセット
    #|  external: "外部: YAML ライブラリ"
    #|criteria:
    #|  - 診断精度: [高, 中]
    #|  - 攻撃面最小化: [高, 低]
    #|  - 保守コスト: [中, ?]
    #|  - "基準: A": [高, 低]
    #|  - '基準: ''B''': [中, ?]
    #|verdict: subset
  let res = @yaml.parse_yaml(input)
  guard res is Ok(root) else { fail("expected Ok") }
  guard root.value is Mapping(top) else { fail("expected Mapping") }
  assert_eq(top.length(), 3)
  assert_eq(top[0].key, "options")
  guard top[0].value is Mapping(opts) else { fail("expected Mapping") }
  assert_eq(opts.length(), 2)
  assert_eq(opts[0].key, "subset")
  assert_eq(opts[0].value, Scalar("自前厳格サブセット"))
  assert_eq(opts[1].key, "external")
  assert_eq(opts[1].value, Scalar("外部: YAML ライブラリ"))
  assert_eq(top[1].key, "criteria")
  guard top[1].value is Sequence(crits) else { fail("expected Sequence") }
  assert_eq(crits.length(), 5)
  guard crits[0].value is Mapping(c0) else {
    fail("expected criterion Mapping")
  }
  assert_eq(c0.length(), 1)
  assert_eq(c0[0].key, "診断精度")
  assert_eq(c0[0].key_span, { line: 5, col: 5, })
  guard c0[0].value is Sequence(c0_vals) else { fail("expected flow Sequence") }
  assert_eq(c0_vals.length(), 2)
  assert_eq(c0_vals[0].value, Scalar("高"))
  assert_eq(c0_vals[1].value, Scalar("中"))
  guard crits[2].value is Mapping(c2) else { fail("expected Mapping") }
  assert_eq(c2[0].key, "保守コスト")
  guard c2[0].value is Sequence(c2_vals) else { fail("expected Sequence") }
  assert_eq(c2_vals[1].value, Scalar("?"))
  guard crits[3].value is Mapping(c3) else { fail("expected Mapping") }
  assert_eq(c3[0].key, "基準: A")
  assert_eq(c3[0].key_span, { line: 8, col: 5, })
  guard crits[4].value is Mapping(c4) else { fail("expected Mapping") }
  assert_eq(c4[0].key, "基準: 'B'")
  assert_eq(top[2].key, "verdict")
  assert_eq(top[2].value, Scalar("subset"))
}

///|
test "parse valid ev-tree flat, annotated, and nested branches" {
  let input =
    #|title: Decision Tree
    #|children:
    #|  - Simple leaf
    #|  - "Leaf: with colon"
    #|  - label: Node A
    #|    note: Optional note
    #|  - label: Branch A
    #|    note: Branch note
    #|    children:
    #|      - Child 1
    #|      - label: Child 2
    #|        children:
    #|          - Grandchild
  let res = @yaml.parse_yaml(input)
  guard res is Ok(root) else { fail("expected Ok") }
  guard root.value is Mapping(top) else { fail("expected Mapping") }
  assert_eq(top.length(), 2)
  assert_eq(top[0].key, "title")
  assert_eq(top[0].value, Scalar("Decision Tree"))
  guard top[1].value is Sequence(children) else { fail("expected Sequence") }
  assert_eq(children.length(), 4)
  assert_eq(children[0], {
    value: Scalar("Simple leaf"),
    span: { line: 3, col: 5, },
  })
  assert_eq(children[1], {
    value: Scalar("Leaf: with colon"),
    span: { line: 4, col: 5, },
  })
  guard children[2].value is Mapping(node_a) else { fail("expected Mapping") }
  assert_eq(node_a.length(), 2)
  assert_eq(node_a[0].key, "label")
  assert_eq(node_a[0].value, Scalar("Node A"))
  assert_eq(node_a[1].key, "note")
  assert_eq(node_a[1].value, Scalar("Optional note"))
  guard children[3].value is Mapping(branch_a) else { fail("expected Mapping") }
  assert_eq(branch_a.length(), 3)
  assert_eq(branch_a[0].value, Scalar("Branch A"))
  assert_eq(branch_a[1].value, Scalar("Branch note"))
  assert_eq(branch_a[2].key, "children")
  guard branch_a[2].value is Sequence(sub) else { fail("expected Sequence") }
  assert_eq(sub.length(), 2)
  assert_eq(sub[0].value, Scalar("Child 1"))
  guard sub[1].value is Mapping(child2) else { fail("expected Mapping") }
  assert_eq(child2.length(), 2)
  assert_eq(child2[0].value, Scalar("Child 2"))
  guard child2[1].value is Sequence(grand) else { fail("expected Sequence") }
  assert_eq(grand.length(), 1)
  assert_eq(grand[0], {
    value: Scalar("Grandchild"),
    span: { line: 13, col: 13, },
  })
}

///|
test "parse top-level sequence, indentless sequence, empty items, and nested dash" {
  let top_seq =
    #|- first
    #|- second
  guard @yaml.parse_yaml(top_seq) is Ok(seq_node) else { fail("expected Ok") }
  guard seq_node.value is Sequence(items) else { fail("expected Sequence") }
  assert_eq(items.length(), 2)
  assert_eq(items[0].value, Scalar("first"))
  assert_eq(items[1].value, Scalar("second"))

  let indentless =
    #|tags:
    #|- a
    #|- b
    #|status: accepted
  guard @yaml.parse_yaml(indentless) is Ok(ind_node) else {
    fail("expected Ok")
  }
  guard ind_node.value is Mapping(kvs) else { fail("expected Mapping") }
  assert_eq(kvs.length(), 2)
  guard kvs[0].value is Sequence(tag_items) else { fail("expected Sequence") }
  assert_eq(tag_items.length(), 2)
  assert_eq(kvs[1].key, "status")
  assert_eq(kvs[1].value, Scalar("accepted"))

  let empty_and_nested =
    #|items:
    #|  -
    #|  -
    #|    label: Indented
    #|    note: Body
    #|  - children:
    #|      - Leaf
    #|    label: After
  guard @yaml.parse_yaml(empty_and_nested) is Ok(en_node) else {
    fail("expected Ok")
  }
  guard en_node.value is Mapping(en_kvs) else { fail("expected Mapping") }
  guard en_kvs[0].value is Sequence(en_items) else { fail("expected Sequence") }
  assert_eq(en_items.length(), 3)
  assert_eq(en_items[0].value, Scalar(""))
  guard en_items[1].value is Mapping(m1) else { fail("expected Mapping") }
  assert_eq(m1.length(), 2)
  assert_eq(m1[0].value, Scalar("Indented"))
  assert_eq(m1[1].value, Scalar("Body"))
  guard en_items[2].value is Mapping(m2) else { fail("expected Mapping") }
  assert_eq(m2.length(), 2)
  assert_eq(m2[0].key, "children")
  assert_eq(m2[1].key, "label")
  assert_eq(m2[1].value, Scalar("After"))
}

///|
test "parse empty and comment-only documents cleanly" {
  guard @yaml.parse_yaml("") is Ok(empty_node) else { fail("expected Ok") }
  assert_eq(empty_node, { value: Mapping([]), span: { line: 1, col: 1, }, })
  guard @yaml.parse_yaml("  \n# only a comment\n  # another\n") is Ok(c_node) else {
    fail("expected Ok")
  }
  assert_eq(c_node, { value: Mapping([]), span: { line: 1, col: 1, }, })
}

///|
test "zero implicit type conversion preserves all scalars verbatim" {
  let input =
    #|b1: true
    #|b2: false
    #|b3: yes
    #|b4: no
    #|b5: on
    #|b6: off
    #|n1: null
    #|n2: ~
    #|id: 000001
    #|num: 42
    #|flt: 3.14
    #|dt: 2026-12-05
    #|neg: -1
    #|arr: [true, false, null, yes, no, on, off, 000001, 2026-12-05]
  guard @yaml.parse_yaml(input) is Ok(root) else { fail("expected Ok") }
  guard root.value is Mapping(kvs) else { fail("expected Mapping") }
  let expected : Array[(String, String)] = [
    ("b1", "true"),
    ("b2", "false"),
    ("b3", "yes"),
    ("b4", "no"),
    ("b5", "on"),
    ("b6", "off"),
    ("n1", "null"),
    ("n2", "~"),
    ("id", "000001"),
    ("num", "42"),
    ("flt", "3.14"),
    ("dt", "2026-12-05"),
    ("neg", "-1"),
  ]
  for i = 0; i < expected.length(); i = i + 1 {
    let (k, v) = expected[i]
    assert_eq(kvs[i].key, k)
    assert_eq(kvs[i].value, Scalar(v))
  }
  guard kvs[13].value is Sequence(arr) else { fail("expected Sequence") }
  assert_eq(arr.length(), 9)
  assert_eq(arr[0].value, Scalar("true"))
  assert_eq(arr[7].value, Scalar("000001"))
  assert_eq(arr[8].value, Scalar("2026-12-05"))
}

///|
test "parse quoted strings, escapes, flow sequences, and safe symbols" {
  let input =
    #|dq: "hello \"world\" \\ \n \t \r \/"
    #|sq: 'it''s a \n literal'
    #|empty_dq: ""
    #|empty_sq: ''
    #|empty_flow: []
    #|spaced_flow: [  ]
    #|quoted_flow: ["a, b", "c: d", 'e, f: ''g''', "[x]", "a # b"]
    #|nested_flow: [[1, 2], [3]]
    #|url: https://example.com/a:b
    #|time: 12:30:00
    #|sharp: C# compiler # inline: colon in comment is fine
    #|symbols: R&D and ev-* and a -> b | c!
    #|quoted_forbidden: ["&anc", "*alias", "!!str", "|", ">", "{a: 1}", "---", "..."]
  guard @yaml.parse_yaml(input) is Ok(root) else { fail("expected Ok") }
  guard root.value is Mapping(kvs) else { fail("expected Mapping") }
  assert_eq(kvs[0].value, Scalar("hello \"world\" \\ \n \t \r /"))
  assert_eq(kvs[1].value, Scalar("it's a \\n literal"))
  assert_eq(kvs[2].value, Scalar(""))
  assert_eq(kvs[3].value, Scalar(""))
  assert_eq(kvs[4].value, Sequence([]))
  assert_eq(kvs[5].value, Sequence([]))
  guard kvs[6].value is Sequence(qf) else { fail("expected Sequence") }
  assert_eq(qf.length(), 5)
  assert_eq(qf[0].value, Scalar("a, b"))
  assert_eq(qf[1].value, Scalar("c: d"))
  assert_eq(qf[2].value, Scalar("e, f: 'g'"))
  assert_eq(qf[3].value, Scalar("[x]"))
  assert_eq(qf[4].value, Scalar("a # b"))
  guard kvs[7].value is Sequence(nf) else { fail("expected Sequence") }
  assert_eq(nf.length(), 2)
  assert_eq(kvs[8].value, Scalar("https://example.com/a:b"))
  assert_eq(kvs[9].value, Scalar("12:30:00"))
  assert_eq(kvs[10].value, Scalar("C# compiler"))
  assert_eq(kvs[11].value, Scalar("R&D and ev-* and a -> b | c!"))
  guard kvs[12].value is Sequence(qforb) else { fail("expected Sequence") }
  assert_eq(qforb.length(), 8)
  assert_eq(qforb[0].value, Scalar("&anc"))
  assert_eq(qforb[5].value, Scalar("{a: 1}"))
}

///|
test "base_line and base_col offsets apply to valid spans and error spans" {
  let input =
    #|a: 1
    #|b: [x, y]
  guard @yaml.parse_yaml(input, base_line=10, base_col=3) is Ok(root) else {
    fail("expected Ok")
  }
  assert_eq(root.span, { line: 10, col: 3, })
  guard root.value is Mapping(kvs) else { fail("expected Mapping") }
  assert_eq(kvs[0].key_span, { line: 10, col: 3, })
  assert_eq(kvs[0].value_span, { line: 10, col: 6, })
  assert_eq(kvs[1].key_span, { line: 11, col: 3, })
  assert_eq(kvs[1].value_span, { line: 11, col: 6, })
  guard kvs[1].value is Sequence(seq) else { fail("expected Sequence") }
  assert_eq(seq[1].span, { line: 11, col: 10, })

  let bad =
    #|a: 1
    #|b: foo: bar
  assert_err_code(
    @yaml.parse_yaml(bad, base_line=20, base_col=5),
    "E_YAML_UNQUOTED_COLON",
    expected_line=21,
    expected_col=11,
  )
}

///|
test "CRLF normalization preserves line numbers and strips CR" {
  let input = "a: hello\r\nb: world\r\nc: [1, 2]\r\n"
  guard @yaml.parse_yaml(input) is Ok(root) else { fail("expected Ok") }
  guard root.value is Mapping(kvs) else { fail("expected Mapping") }
  assert_eq(kvs.length(), 3)
  assert_eq(kvs[0].value, Scalar("hello"))
  assert_eq(kvs[0].key_span, { line: 1, col: 1, })
  assert_eq(kvs[1].value, Scalar("world"))
  assert_eq(kvs[1].key_span, { line: 2, col: 1, })
  assert_eq(kvs[2].key_span, { line: 3, col: 1, })

  let bad_crlf = "a: 1\r\nb: 2\r\nc: bad: val\r\n"
  assert_err_code(
    @yaml.parse_yaml(bad_crlf),
    "E_YAML_UNQUOTED_COLON",
    expected_line=3,
    expected_col=7,
  )
}

///|
test "Japanese UTF-8 and emoji surrogate pairs preserve exact scalar column spans" {
  let input = "🚀: \"🎉: 完了\"\n日本語: [🚀, 🎉]"
  guard @yaml.parse_yaml(input) is Ok(root) else { fail("expected Ok") }
  guard root.value is Mapping(kvs) else { fail("expected Mapping") }
  assert_eq(kvs[0].key, "🚀")
  assert_eq(kvs[0].key_span, { line: 1, col: 1, })
  assert_eq(kvs[0].value, Scalar("🎉: 完了"))
  // col 1: 🚀, col 2: :, col 3: space, col 4: opening "
  assert_eq(kvs[0].value_span, { line: 1, col: 4, })
  assert_eq(kvs[1].key, "日本語")
  assert_eq(kvs[1].key_span, { line: 2, col: 1, })
  // col 1..3: 日本語, col 4: :, col 5: space, col 6: [
  assert_eq(kvs[1].value_span, { line: 2, col: 6, })
  guard kvs[1].value is Sequence(seq) else { fail("expected Sequence") }
  // col 7: 🚀, col 8: ,, col 9: space, col 10: 🎉
  assert_eq(seq[0], { value: Scalar("🚀"), span: { line: 2, col: 7, }, })
  assert_eq(seq[1], { value: Scalar("🎉"), span: { line: 2, col: 10, }, })
}

///|
test "reject all forbidden YAML features with E_YAML_FORBIDDEN_FEATURE" {
  // Anchors
  assert_err_code(
    @yaml.parse_yaml("a: &anc val"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("- &anc val"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=3,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [&anc 1]"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=5,
  )
  assert_err_code(
    @yaml.parse_yaml("&k key: val"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=1,
  )
  // Aliases
  assert_err_code(
    @yaml.parse_yaml("a: *anc"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("- *anc"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=3,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [*anc]"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=5,
  )
  // Merge keys
  assert_err_code(
    @yaml.parse_yaml("<<: *base"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("<<: val"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=1,
  )
  // Tags
  assert_err_code(
    @yaml.parse_yaml("a: !!str hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: !custom val"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("- !!int 1"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=3,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [!!str x]"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=5,
  )
  // Block scalars
  assert_err_code(
    @yaml.parse_yaml("a: |\n  hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: |-\n  hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: |+\n  hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: >\n  hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: >-\n  hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: >+\n  hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("- |\n  hello"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=3,
  )
  // Flow mappings
  assert_err_code(
    @yaml.parse_yaml("a: {x: 1}"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: {}"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("{a: 1}"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("- {label: A}"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=3,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [{x: 1}]"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=5,
  )
  // Multi-document markers
  assert_err_code(
    @yaml.parse_yaml("---\na: 1"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("a: 1\n---\nb: 2"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=2,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("a: 1\n..."),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=2,
    expected_col=1,
  )
  // Directives
  assert_err_code(
    @yaml.parse_yaml("%YAML 1.2\na: 1"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=1,
  )
}

///|
test "reject duplicate keys in same mapping but allow in sibling mappings" {
  assert_err_code(
    @yaml.parse_yaml("a: 1\nb: 2\na: 3"),
    "E_YAML_DUPLICATE_KEY",
    expected_line=3,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("a: 1\n\"a\": 2"),
    "E_YAML_DUPLICATE_KEY",
    expected_line=2,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("items:\n  - label: A\n    label: B"),
    "E_YAML_DUPLICATE_KEY",
    expected_line=3,
    expected_col=5,
  )
  // Same key in separate mappings is valid
  let ok_input =
    #|first:
    #|  x: 1
    #|second:
    #|  x: 2
    #|items:
    #|  - label: A
    #|  - label: B
  guard @yaml.parse_yaml(ok_input) is Ok(_) else { fail("expected Ok") }
}

///|
test "reject unquoted colon-space and trailing colon in plain scalars" {
  assert_err_code(
    @yaml.parse_yaml("title: Foo: bar"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=1,
    expected_col=11,
  )
  assert_err_code(
    @yaml.parse_yaml("title: Foo:\tbar"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=1,
    expected_col=11,
  )
  assert_err_code(
    @yaml.parse_yaml("title: Foo:"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=1,
    expected_col=11,
  )
  assert_err_code(
    @yaml.parse_yaml("title: Foo: # trailing comment"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=1,
    expected_col=11,
  )
  assert_err_code(
    @yaml.parse_yaml("tags: [a: b, c]"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=1,
    expected_col=9,
  )
  assert_err_code(
    @yaml.parse_yaml("tags: [a:, b]"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=1,
    expected_col=9,
  )
  assert_err_code(
    @yaml.parse_yaml("children:\n  - label: Foo: bar"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=2,
    expected_col=15,
  )
}

///|
test "reject tab indentation with E_YAML_TAB_INDENT" {
  assert_err_code(
    @yaml.parse_yaml("\ta: 1"),
    "E_YAML_TAB_INDENT",
    expected_line=1,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("a:\n  \tb: 1"),
    "E_YAML_TAB_INDENT",
    expected_line=2,
    expected_col=3,
  )
  assert_err_code(
    @yaml.parse_yaml("a:\n\t- item"),
    "E_YAML_TAB_INDENT",
    expected_line=2,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("\t# tab comment\na: 1"),
    "E_YAML_TAB_INDENT",
    expected_line=1,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("-\titem"),
    "E_YAML_TAB_INDENT",
    expected_line=1,
    expected_col=2,
  )
}

///|
test "reject inconsistent or invalid indentation with E_YAML_BAD_INDENT" {
  assert_err_code(
    @yaml.parse_yaml("a: 1\n  b: 2"),
    "E_YAML_BAD_INDENT",
    expected_line=2,
    expected_col=3,
  )
  assert_err_code(
    @yaml.parse_yaml("opt:\n  a: 1\n   b: 2"),
    "E_YAML_BAD_INDENT",
    expected_line=3,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("opt:\n  a: 1\n b: 2"),
    "E_YAML_BAD_INDENT",
    expected_line=3,
    expected_col=2,
  )
  assert_err_code(
    @yaml.parse_yaml("tags:\n  - a\n - b"),
    "E_YAML_BAD_INDENT",
    expected_line=3,
    expected_col=2,
  )
  assert_err_code(
    @yaml.parse_yaml("tags:\n  - a\n   - b"),
    "E_YAML_BAD_INDENT",
    expected_line=3,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("- label: A\n note: B"),
    "E_YAML_BAD_INDENT",
    expected_line=2,
    expected_col=2,
  )
  assert_err_code(
    @yaml.parse_yaml("- label: A\n   note: B"),
    "E_YAML_BAD_INDENT",
    expected_line=2,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("- leaf\n  stray: 1"),
    "E_YAML_BAD_INDENT",
    expected_line=2,
    expected_col=3,
  )
}

///|
test "reject unclosed quotes, invalid escapes, and malformed flow sequences" {
  assert_err_code(
    @yaml.parse_yaml("a: \"unclosed"),
    "E_YAML_UNCLOSED_QUOTE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: 'unclosed"),
    "E_YAML_UNCLOSED_QUOTE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: 'unclosed''"),
    "E_YAML_UNCLOSED_QUOTE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: \"bad\\qescape\""),
    "E_YAML_INVALID_ESCAPE",
    expected_line=1,
    expected_col=8,
  )
  assert_err_code(
    @yaml.parse_yaml("a: \"bad\\x41\""),
    "E_YAML_INVALID_ESCAPE",
    expected_line=1,
    expected_col=8,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [1, 2"),
    "E_YAML_UNCLOSED_SEQUENCE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [1, 2 # ]"),
    "E_YAML_UNCLOSED_SEQUENCE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [1, 2] trailing"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=11,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [, 1]"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=5,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [1, , 2]"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=8,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [1, ]"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=8,
  )
  assert_err_code(
    @yaml.parse_yaml("a: \"ok\" garbage"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=9,
  )
  assert_err_code(
    @yaml.parse_yaml("a: 1\nmissing_colon"),
    "E_YAML_SYNTAX",
    expected_line=2,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml(": empty_key"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=1,
  )
}

///|
test "reject excessive nesting depth with E_YAML_DEPTH_LIMIT" {
  // 66 nested flow sequences
  let sb_flow = StringBuilder()
  for i = 0; i < 66; i = i + 1 {
    sb_flow.write_char('[')
  }
  for i = 0; i < 66; i = i + 1 {
    sb_flow.write_char(']')
  }
  assert_err_code(@yaml.parse_yaml(sb_flow.to_string()), "E_YAML_DEPTH_LIMIT")

  // 66 nested mappings
  let sb_map = StringBuilder()
  for i = 0; i < 66; i = i + 1 {
    for j = 0; j < i * 2; j = j + 1 {
      sb_map.write_char(' ')
    }
    sb_map.write_string("k\{i}:\n")
  }
  for j = 0; j < 132; j = j + 1 {
    sb_map.write_char(' ')
  }
  sb_map.write_string("leaf: ok\n")
  assert_err_code(@yaml.parse_yaml(sb_map.to_string()), "E_YAML_DEPTH_LIMIT")

  // 66 nested inline block sequences
  let sb_seq = StringBuilder()
  for i = 0; i < 66; i = i + 1 {
    sb_seq.write_string("- ")
  }
  sb_seq.write_string("leaf")
  assert_err_code(@yaml.parse_yaml(sb_seq.to_string()), "E_YAML_DEPTH_LIMIT")
}

///|
test "nested error produces single clean diagnostic without cascading indent noise" {
  let input =
    #|parent:
    #|  child_bad: Foo: bar
    #|  child_ok: 1
    #|sibling: 2
  match @yaml.parse_yaml(input) {
    Ok(_) => fail("expected Err")
    Err(errs) => {
      assert_eq(errs.length(), 1)
      assert_eq(errs[0].code, "E_YAML_UNQUOTED_COLON")
      assert_eq(errs[0].span, { line: 2, col: 17, })
    }
  }
}

///|
test "additional strict syntax and boundary cases" {
  assert_err_code(
    @yaml.parse_yaml("\"key\":val"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=6,
  )
  assert_err_code(
    @yaml.parse_yaml("a:: b"),
    "E_YAML_UNQUOTED_COLON",
    expected_line=1,
    expected_col=2,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [1, 2]#notcomment"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=10,
  )
  assert_err_code(
    @yaml.parse_yaml("a: \"1\"#notcomment"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=7,
  )
  assert_err_code(
    @yaml.parse_yaml("a: [\"1\" \"2\"]"),
    "E_YAML_SYNTAX",
    expected_line=1,
    expected_col=9,
  )
  assert_err_code(
    @yaml.parse_yaml("a: \"hello\\"),
    "E_YAML_UNCLOSED_QUOTE",
    expected_line=1,
    expected_col=4,
  )
  assert_err_code(
    @yaml.parse_yaml("? key\n: val"),
    "E_YAML_FORBIDDEN_FEATURE",
    expected_line=1,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("  a: 1\nb: 2"),
    "E_YAML_BAD_INDENT",
    expected_line=2,
    expected_col=1,
  )
  assert_err_code(
    @yaml.parse_yaml("tags:\n  - a\n- b"),
    "E_YAML_SYNTAX",
    expected_line=3,
    expected_col=1,
  )
  // Empty mapping value followed by indented comment and sibling key
  let comment_gap =
    #|note:
    #|  # pending details
    #|status: proposed
  guard @yaml.parse_yaml(comment_gap) is Ok(node) else { fail("expected Ok") }
  guard node.value is Mapping(kvs) else { fail("expected Mapping") }
  assert_eq(kvs.length(), 2)
  assert_eq(kvs[0].key, "note")
  assert_eq(kvs[0].value, Scalar(""))
  assert_eq(kvs[1].key, "status")
  assert_eq(kvs[1].value, Scalar("proposed"))
}

///|
test "hostile and adversarial inputs never panic" {
  let corpus : Array[String] = [
    "", "   ", "\n\n\n", "\r\r\r", "\r\n\r\n", "\u0000", ":", ": ", "::", "-", "--",
    "---", "...", "[", "]", "{", "}", "\"", "'", "\\", "&", "*", "!", "|", ">", "%",
    "#", "?", ",", "<<", "<<:", "\"'\"'\"'", "'''''", "\"\\\"\\\"\\", "- - - -",
    "a: [a{b}]", "a: [a}b]", "a: [a[b]]", "- \"bad\\q\": [高, 低]", "𠮷: \"👨‍👩‍👧‍👦: ok\"",
  ]
  for i = 0; i < corpus.length(); i = i + 1 {
    let _ = @yaml.parse_yaml(corpus[i])
  }
}
