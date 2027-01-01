///|
test "parse_markdown handles empty and whitespace-only input" {
  let empty = @markdown.parse_markdown("")
  assert_eq(empty.blocks, [])
  assert_eq(empty.adr_refs, [])
  assert_eq(empty.invalid_adr_refs, [])
  assert_eq(empty.unclosed_fence, None)

  let blanks = @markdown.parse_markdown("   \n\t\r\n\n  ")
  assert_eq(blanks.blocks, [])
  assert_eq(blanks.adr_refs, [])
  assert_eq(blanks.invalid_adr_refs, [])
  assert_eq(blanks.unclosed_fence, None)
}

///|
test "parse_markdown parses ATX headings H1 through H6 and strips trailing hashes" {
  let md =
    #|# Title H1
    #|## Status ##
    #|### Context ###   
    #|#### C# Compiler
    #|##### Heading with `code` and **bold** and [[000001]]
    #|###### Deepest H6
    #|####### Not a heading
    #|#NoSpaceNotHeading
    #|##
    #|## ###
  let parsed = @markdown.parse_markdown(md, base_line=10)
  assert_eq(parsed.unclosed_fence, None)
  assert_eq(parsed.adr_refs, ["000001"])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Heading(
      level=1,
      text=[@ir.Inline::Text("Title H1")],
      raw_text="Title H1",
      span={ line: 10, col: 1, },
    ),
    @markdown.RawBlock::Heading(
      level=2,
      text=[@ir.Inline::Text("Status")],
      raw_text="Status",
      span={ line: 11, col: 1, },
    ),
    @markdown.RawBlock::Heading(
      level=3,
      text=[@ir.Inline::Text("Context")],
      raw_text="Context",
      span={ line: 12, col: 1, },
    ),
    @markdown.RawBlock::Heading(
      level=4,
      text=[@ir.Inline::Text("C# Compiler")],
      raw_text="C# Compiler",
      span={ line: 13, col: 1, },
    ),
    @markdown.RawBlock::Heading(
      level=5,
      text=[
        @ir.Inline::Text("Heading with "),
        @ir.Inline::Code("code"),
        @ir.Inline::Text(" and "),
        @ir.Inline::Strong([@ir.Inline::Text("bold")]),
        @ir.Inline::Text(" and "),
        @ir.Inline::AdrRef("000001"),
      ],
      raw_text="Heading with `code` and **bold** and [[000001]]",
      span={ line: 14, col: 1, },
    ),
    @markdown.RawBlock::Heading(
      level=6,
      text=[@ir.Inline::Text("Deepest H6")],
      raw_text="Deepest H6",
      span={ line: 15, col: 1, },
    ),
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("####### Not a heading #NoSpaceNotHeading")],
      span={ line: 16, col: 1, },
    ),
    @markdown.RawBlock::Heading(level=2, text=[], raw_text="", span={
      line: 18,
      col: 1,
    }),
    @markdown.RawBlock::Heading(level=2, text=[], raw_text="", span={
      line: 19,
      col: 1,
    }),
  ])
}

///|
test "parse_markdown tracks exact invalid ADR ref span inside headings" {
  let md = "## See [[123]] here"
  let parsed = @markdown.parse_markdown(md, base_line=5)
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[123]]", span: { line: 5, col: 8, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Heading(
      level=2,
      text=[@ir.Inline::Text("See [[123]] here")],
      raw_text="See [[123]] here",
      span={ line: 5, col: 1, },
    ),
  ])
}

///|
test "parse_markdown parses multi-line paragraphs with CRLF and exact line numbers" {
  let md = "First line\r\nsecond line with [[123]]\r\n\r\nSecond paragraph [[000002]]\r\n"
  let parsed = @markdown.parse_markdown(md, base_line=3)
  assert_eq(parsed.adr_refs, ["000002"])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[123]]", span: { line: 4, col: 18, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("First line second line with [[123]]")],
      span={ line: 3, col: 1, },
    ),
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::Text("Second paragraph "),
        @ir.Inline::AdrRef("000002"),
      ],
      span={ line: 6, col: 1, },
    ),
  ])
}

///|
test "parse_markdown parses bullet, nested bullet, and ordered lists cleanly" {
  let md =
    #|- Top bullet with **bold**
    #|  - Sub bullet with `code` and [[000001]]
    #|  - Second sub bullet [[bad]]
    #|* Star bullet
    #|  continuation line
    #|+ Plus bullet
    #|
    #|1. First ordered
    #|   - Nested detail A
    #|   - Nested detail B
    #|
    #|2. Second ordered [[000002]]
  let parsed = @markdown.parse_markdown(md, base_line=1)
  assert_eq(parsed.adr_refs, ["000001", "000002"])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[bad]]", span: { line: 3, col: 23, }, },
  ])
  assert_eq(parsed.blocks.length(), 2)
  assert_eq(
    parsed.blocks[0],
    @markdown.RawBlock::BulletList(
      items=[
        {
          inlines: [
            @ir.Inline::Text("Top bullet with "),
            @ir.Inline::Strong([@ir.Inline::Text("bold")]),
          ],
          children: [
            @markdown.RawBlock::BulletList(
              items=[
                {
                  inlines: [
                    @ir.Inline::Text("Sub bullet with "),
                    @ir.Inline::Code("code"),
                    @ir.Inline::Text(" and "),
                    @ir.Inline::AdrRef("000001"),
                  ],
                  children: [],
                  span: { line: 2, col: 3, },
                },
                {
                  inlines: [@ir.Inline::Text("Second sub bullet [[bad]]")],
                  children: [],
                  span: { line: 3, col: 3, },
                },
              ],
              span={ line: 2, col: 3, },
            ),
          ],
          span: { line: 1, col: 1, },
        },
        {
          inlines: [@ir.Inline::Text("Star bullet continuation line")],
          children: [],
          span: { line: 4, col: 1, },
        },
        {
          inlines: [@ir.Inline::Text("Plus bullet")],
          children: [],
          span: { line: 6, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  )
  assert_eq(
    parsed.blocks[1],
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [@ir.Inline::Text("First ordered")],
          children: [
            @markdown.RawBlock::BulletList(
              items=[
                {
                  inlines: [@ir.Inline::Text("Nested detail A")],
                  children: [],
                  span: { line: 9, col: 4, },
                },
                {
                  inlines: [@ir.Inline::Text("Nested detail B")],
                  children: [],
                  span: { line: 10, col: 4, },
                },
              ],
              span={ line: 9, col: 4, },
            ),
          ],
          span: { line: 8, col: 1, },
        },
        {
          inlines: [
            @ir.Inline::Text("Second ordered "),
            @ir.Inline::AdrRef("000002"),
          ],
          children: [],
          span: { line: 12, col: 1, },
        },
      ],
      span={ line: 8, col: 1, },
    ),
  )
}

///|
test "parse_markdown parses fenced code blocks: ev-compare, ev-tree, ordinary, tilde, nested" {
  let md =
    #|```ev-compare
    #|options:
    #|  a: Option A
    #|verdict: a
    #|```
    #|
    #|~~~  ev-tree  
    #|title: Pipeline
    #|children:
    #|  - label: Parse
    #|~~~
    #|
    #|````markdown
    #|```
    #|[[000099]] and [[bad_in_code]]
    #|```
    #|````
    #|
    #|```
    #|plain code
    #|```
  let parsed = @markdown.parse_markdown(md, base_line=10)
  assert_eq(parsed.unclosed_fence, None)
  // Fenced code blocks must NOT emit adr_refs or invalid_adr_refs.
  assert_eq(parsed.adr_refs, [])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::EvCompareRaw(
      body="options:\n  a: Option A\nverdict: a",
      content_span={ line: 11, col: 1, },
      fence_span={ line: 10, col: 1, },
    ),
    @markdown.RawBlock::EvTreeRaw(
      body="title: Pipeline\nchildren:\n  - label: Parse",
      content_span={ line: 17, col: 1, },
      fence_span={ line: 16, col: 1, },
    ),
    @markdown.RawBlock::CodeBlock(
      lang="markdown",
      code="```\n[[000099]] and [[bad_in_code]]\n```",
      span={ line: 22, col: 1, },
    ),
    @markdown.RawBlock::CodeBlock(lang="", code="plain code", span={
      line: 28,
      col: 1,
    }),
  ])
}

///|
test "parse_markdown records unclosed fence span at EOF" {
  let md =
    #|Intro
    #|
    #|```ev-compare
    #|options:
    #|  a: Option A
  let parsed = @markdown.parse_markdown(md, base_line=1)
  assert_eq(parsed.unclosed_fence, Some({ line: 3, col: 1, }))
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(inlines=[@ir.Inline::Text("Intro")], span={
      line: 1,
      col: 1,
    }),
    @markdown.RawBlock::EvCompareRaw(
      body="options:\n  a: Option A",
      content_span={ line: 4, col: 1, },
      fence_span={ line: 3, col: 1, },
    ),
  ])
}

///|
test "parse_markdown does not treat inline backticks with backtick in info as code fence" {
  let md = "```code```"
  let parsed = @markdown.parse_markdown(md)
  assert_eq(parsed.unclosed_fence, None)
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(inlines=[@ir.Inline::Code("code")], span={
      line: 1,
      col: 1,
    }),
  ])
}

///|
test "parse_markdown parses GFM pipe tables including pipes in code spans and escaped pipes" {
  let md =
    #|Intro before table
    #|| Option | Syntax | Ref |
    #|| :--- | :---: | ---: |
    #|| **A** | `a | b` | [[000001]] |
    #|| B | foo \| bar | [[123]] |
    #|| Short row |
    #|| Extra | `x | y` | [[000002]] | Ignored |
  let parsed = @markdown.parse_markdown(md, base_line=1)
  assert_eq(parsed.adr_refs, ["000001", "000002"])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[123]]", span: { line: 5, col: 20, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("Intro before table")],
      span={ line: 1, col: 1, },
    ),
    @markdown.RawBlock::Table(
      headers=[
        [@ir.Inline::Text("Option")],
        [@ir.Inline::Text("Syntax")],
        [@ir.Inline::Text("Ref")],
      ],
      rows=[
        [
          [@ir.Inline::Strong([@ir.Inline::Text("A")])],
          [@ir.Inline::Code("a | b")],
          [@ir.Inline::AdrRef("000001")],
        ],
        [
          [@ir.Inline::Text("B")],
          [@ir.Inline::Text("foo | bar")],
          [@ir.Inline::Text("[[123]]")],
        ],
        [[@ir.Inline::Text("Short row")], [], []],
        [
          [@ir.Inline::Text("Extra")],
          [@ir.Inline::Code("x | y")],
          [@ir.Inline::AdrRef("000002")],
        ],
      ],
      span={ line: 2, col: 1, },
    ),
  ])
}

///|
test "parse_markdown parses header-only pipe table and rejects mismatched delimiter column count" {
  let header_only =
    #|Col1 | Col2
    #|--- | :---:
  let parsed1 = @markdown.parse_markdown(header_only)
  assert_eq(parsed1.blocks, [
    @markdown.RawBlock::Table(
      headers=[[@ir.Inline::Text("Col1")], [@ir.Inline::Text("Col2")]],
      rows=[],
      span={ line: 1, col: 1, },
    ),
  ])

  let mismatch =
    #|| A | B |
    #|| --- |
  let parsed2 = @markdown.parse_markdown(mismatch)
  assert_eq(parsed2.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("| A | B | | --- |")],
      span={ line: 1, col: 1, },
    ),
  ])
}

///|
test "parse_inlines keeps raw HTML verbatim as Text without interpreting or stripping" {
  let html = "<script>alert(1)</script> <div class=\"x\">hi</div> <img src=x onerror=alert(1)> <!-- comment --> </style>"
  let (inlines, refs, bad) = @markdown.parse_inlines(html)
  assert_eq(inlines, [@ir.Inline::Text(html)])
  assert_eq(refs, [])
  assert_eq(bad, [])

  let block_html =
    #|<script>alert(1)</script>
    #|
    #|<!-- raw html comment -->
  let parsed = @markdown.parse_markdown(block_html)
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("<script>alert(1)</script>")],
      span={ line: 1, col: 1, },
    ),
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("<!-- raw html comment -->")],
      span={ line: 3, col: 1, },
    ),
  ])
}

///|
test "parse_inlines handles code spans, double backticks, and protects syntax inside code" {
  let (inlines, refs, bad) = @markdown.parse_inlines(
    "Use `**not bold** *not em* [not](link) [[000001]] [[123]]` and `` `nested` ``.",
  )
  assert_eq(inlines, [
    @ir.Inline::Text("Use "),
    @ir.Inline::Code("**not bold** *not em* [not](link) [[000001]] [[123]]"),
    @ir.Inline::Text(" and "),
    @ir.Inline::Code("`nested`"),
    @ir.Inline::Text("."),
  ])
  assert_eq(refs, [])
  assert_eq(bad, [])
}

///|
test "parse_inlines handles links with balanced parens, verbatim URLs, and formatted labels" {
  let (inlines, refs, bad) = @markdown.parse_inlines(
    "See [**Moon** `spec`](https://en.wikipedia.org/wiki/Moon_(disambiguation)) and [bad](javascript:alert(1)) and [ref [[000001]]](#sec-1).",
  )
  assert_eq(inlines, [
    @ir.Inline::Text("See "),
    @ir.Inline::Link(
      text=[
        @ir.Inline::Strong([@ir.Inline::Text("Moon")]),
        @ir.Inline::Text(" "),
        @ir.Inline::Code("spec"),
      ],
      url="https://en.wikipedia.org/wiki/Moon_(disambiguation)",
    ),
    @ir.Inline::Text(" and "),
    @ir.Inline::Link(text=[@ir.Inline::Text("bad")], url="javascript:alert(1)"),
    @ir.Inline::Text(" and "),
    @ir.Inline::Link(
      text=[@ir.Inline::Text("ref "), @ir.Inline::AdrRef("000001")],
      url="#sec-1",
    ),
    @ir.Inline::Text("."),
  ])
  assert_eq(refs, ["000001"])
  assert_eq(bad, [])
}

///|
test "parse_inlines handles strong, emphasis, nested formatting, and preserves snake_case" {
  let (inlines, _, _) = @markdown.parse_inlines(
    "Use affected_components and export_name with **bold *and italic*** plus *em* and 2 * 3 * 4.",
  )
  assert_eq(inlines, [
    @ir.Inline::Text("Use affected_components and export_name with "),
    @ir.Inline::Strong([
      @ir.Inline::Text("bold "),
      @ir.Inline::Emphasis([@ir.Inline::Text("and italic")]),
    ]),
    @ir.Inline::Text(" plus "),
    @ir.Inline::Emphasis([@ir.Inline::Text("em")]),
    @ir.Inline::Text(" and 2 * 3 * 4."),
  ])

  let (snake, _, _) = @markdown.parse_inlines(
    "foo_bar_baz a_b_c export_name _word_ __strong__",
  )
  assert_eq(snake, [
    @ir.Inline::Text("foo_bar_baz a_b_c export_name "),
    @ir.Inline::Emphasis([@ir.Inline::Text("word")]),
    @ir.Inline::Text(" "),
    @ir.Inline::Strong([@ir.Inline::Text("strong")]),
  ])

  let (unmatched_leading, _, _) = @markdown.parse_inlines("_leading_word")
  assert_eq(unmatched_leading, [@ir.Inline::Text("_leading_word")])

  let (unmatched_trailing, _, _) = @markdown.parse_inlines("trailing_word_")
  assert_eq(unmatched_trailing, [@ir.Inline::Text("trailing_word_")])
}

///|
test "parse_inlines handles triple-star combinations, escapes, and links with special chars" {
  let (both, _, _) = @markdown.parse_inlines("***both***")
  assert_eq(both, [
    @ir.Inline::Strong([@ir.Inline::Emphasis([@ir.Inline::Text("both")])]),
  ])

  let (bold_then_em, _, _) = @markdown.parse_inlines("***bold** and em*")
  assert_eq(bold_then_em, [
    @ir.Inline::Emphasis([
      @ir.Inline::Strong([@ir.Inline::Text("bold")]),
      @ir.Inline::Text(" and em"),
    ]),
  ])

  let (em_then_bold, _, _) = @markdown.parse_inlines("***em* and bold**")
  assert_eq(em_then_bold, [
    @ir.Inline::Strong([
      @ir.Inline::Emphasis([@ir.Inline::Text("em")]),
      @ir.Inline::Text(" and bold"),
    ]),
  ])

  let (em_with_bold, _, _) = @markdown.parse_inlines("*em **bold** tail*")
  assert_eq(em_with_bold, [
    @ir.Inline::Emphasis([
      @ir.Inline::Text("em "),
      @ir.Inline::Strong([@ir.Inline::Text("bold")]),
      @ir.Inline::Text(" tail"),
    ]),
  ])

  let (escaped, refs, bad) = @markdown.parse_inlines(
    "\\*lit\\* \\[not](link) \\[[000001]] \\[[123]]",
  )
  assert_eq(escaped, [@ir.Inline::Text("*lit* [not](link) [[000001]] [[123]]")])
  assert_eq(refs, [])
  assert_eq(bad, [])

  let (bold_link, _, _) = @markdown.parse_inlines(
    "**[a*b](https://example.com/x**y_z)** and [`c]d`](https://example.com/ok)",
  )
  assert_eq(bold_link, [
    @ir.Inline::Strong([
      @ir.Inline::Link(
        text=[@ir.Inline::Text("a*b")],
        url="https://example.com/x**y_z",
      ),
    ]),
    @ir.Inline::Text(" and "),
    @ir.Inline::Link(
      text=[@ir.Inline::Code("c]d")],
      url="https://example.com/ok",
    ),
  ])
}

///|
test "parse_markdown parses indented fences, empty fences, single-column tables, and realistic ADR body" {
  let md =
    #|## Status
    #|
    #|Proposed
    #|
    #|## Context
    #|
    #|See [[000001]] and [[000003]] for background.
    #|
    #|  ```ev-tree
    #|  ```
    #|
    #|## Decision
    #|
    #|1. **Adopt strict parser**:
    #|   - Handles `affected_components` and `[[NNNNNN]]`
    #|   - Keeps `<script>alert(1)</script>` escaped as text
    #|
    #|2. **Support tables**:
    #|
    #|| Single |
    #|| --- |
    #|| Val |
    #|
    #|## Consequences
    #|
    #|### Unknowns
    #|
    #|- Benchmark pending for [[000005]]
  let parsed = @markdown.parse_markdown(md, base_line=12)
  assert_eq(parsed.unclosed_fence, None)
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.adr_refs, ["000001", "000003", "000005"])
  assert_eq(parsed.blocks.length(), 11)
  assert_eq(
    parsed.blocks[4],
    @markdown.RawBlock::EvTreeRaw(body="", content_span={ line: 21, col: 1, }, fence_span={
      line: 20,
      col: 3,
    }),
  )
  assert_eq(
    parsed.blocks[6],
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [
            @ir.Inline::Strong([@ir.Inline::Text("Adopt strict parser")]),
            @ir.Inline::Text(":"),
          ],
          children: [
            @markdown.RawBlock::BulletList(
              items=[
                {
                  inlines: [
                    @ir.Inline::Text("Handles "),
                    @ir.Inline::Code("affected_components"),
                    @ir.Inline::Text(" and "),
                    @ir.Inline::Code("[[NNNNNN]]"),
                  ],
                  children: [],
                  span: { line: 26, col: 4, },
                },
                {
                  inlines: [
                    @ir.Inline::Text("Keeps "),
                    @ir.Inline::Code("<script>alert(1)</script>"),
                    @ir.Inline::Text(" escaped as text"),
                  ],
                  children: [],
                  span: { line: 27, col: 4, },
                },
              ],
              span={ line: 26, col: 4, },
            ),
          ],
          span: { line: 25, col: 1, },
        },
        {
          inlines: [
            @ir.Inline::Strong([@ir.Inline::Text("Support tables")]),
            @ir.Inline::Text(":"),
          ],
          children: [],
          span: { line: 29, col: 1, },
        },
      ],
      span={ line: 25, col: 1, },
    ),
  )
  assert_eq(
    parsed.blocks[7],
    @markdown.RawBlock::Table(
      headers=[[@ir.Inline::Text("Single")]],
      rows=[[[@ir.Inline::Text("Val")]]],
      span={ line: 31, col: 1, },
    ),
  )
}

///|
test "parse_markdown handles triple brackets and unclosed double brackets safely" {
  let (inlines, refs, bad) = @markdown.parse_inlines(
    "[[[000001]]] and [[unclosed and [[a[b]]",
  )
  assert_eq(refs, ["000001"])
  assert_eq(bad, [])
  assert_eq(inlines, [
    @ir.Inline::Text("["),
    @ir.Inline::AdrRef("000001"),
    @ir.Inline::Text("] and [[unclosed and [[a[b]]"),
  ])
}

///|
test "parse_markdown is strictly deterministic across repeated invocations" {
  let sample =
    #|## Decision
    #|
    #|See [[000006]], [[000001]], [[123]], **日本語🚀**, and [link](https://example.com/a(b)).
    #|
    #|| Col A | Col B |
    #|| :--- | ---: |
    #|| `x | y` | foo \| bar |
    #|
    #|```ev-compare
    #|options:
    #|  a: A
    #|  b: B
    #|verdict: a
    #|```
  let r1 = @markdown.parse_markdown(sample, base_line=7)
  let r2 = @markdown.parse_markdown(sample, base_line=7)
  assert_eq(r1, r2)
}

///|
test "parse_markdown tracks exact invalid ADR ref spans inside emphasis, links, tables, and CRLF" {
  let md =
    #|**see [[12]]** and [lbl [[34]]](https://example.com)
    #|
    #|| H [[56]] | Col |
    #|| --- | --- |
    #|| `ok | pipe` | 🚀[[78]] |
  let parsed = @markdown.parse_markdown(md, base_line=1)
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[12]]", span: { line: 1, col: 7, }, },
    { raw: "[[34]]", span: { line: 1, col: 25, }, },
    { raw: "[[56]]", span: { line: 3, col: 5, }, },
    { raw: "[[78]]", span: { line: 5, col: 18, }, },
  ])

  let (_, _, crlf_bad) = @markdown.parse_inlines(
    "hello\r\n[[bad]]",
    line=10,
    base_col=5,
  )
  assert_eq(crlf_bad, [{ raw: "[[bad]]", span: { line: 11, col: 1, }, }])
}

///|
test "parse_markdown handles closing fence rules and table edge cases" {
  let md =
    #|```txt
    #|``` not a closing fence
    #|~~~ also not closing
    #|`````
    #|
    #|| A | B |
    #|| --- | --- |
    #|| a \\| b |
    #|| | |
    #|## Heading immediately after table
  let parsed = @markdown.parse_markdown(md)
  assert_eq(parsed.unclosed_fence, None)
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::CodeBlock(
      lang="txt",
      code="``` not a closing fence\n~~~ also not closing",
      span={ line: 1, col: 1, },
    ),
    @markdown.RawBlock::Table(
      headers=[[@ir.Inline::Text("A")], [@ir.Inline::Text("B")]],
      rows=[[[@ir.Inline::Text("a \\")], [@ir.Inline::Text("b")]], [[], []]],
      span={ line: 6, col: 1, },
    ),
    @markdown.RawBlock::Heading(
      level=2,
      text=[@ir.Inline::Text("Heading immediately after table")],
      raw_text="Heading immediately after table",
      span={ line: 10, col: 1, },
    ),
  ])
}

///|
test "parse_inlines survives linear-time hostile unmatched marker floods" {
  let buf = StringBuilder()
  for _ in 0..<500 {
    buf.write_string("*a _b ")
  }
  buf.write_char('`')
  let (inlines, refs, bad) = @markdown.parse_inlines(buf.to_string())
  assert_eq(inlines.length(), 1)
  assert_eq(refs, [])
  assert_eq(bad, [])
}

///|
test "parse_inlines distinguishes valid 6-digit ADR refs from all malformed variants with exact spans" {
  let input = "[[000001]] [[123]] [[00001]] [[0000001]] [[abc]] [[]] [[000001x]] [[０００００１]]"
  let (inlines, refs, bad) = @markdown.parse_inlines(input, line=7, base_col=3)
  assert_eq(refs, ["000001"])
  assert_eq(bad, [
    { raw: "[[123]]", span: { line: 7, col: 14, }, },
    { raw: "[[00001]]", span: { line: 7, col: 22, }, },
    { raw: "[[0000001]]", span: { line: 7, col: 32, }, },
    { raw: "[[abc]]", span: { line: 7, col: 44, }, },
    { raw: "[[]]", span: { line: 7, col: 52, }, },
    { raw: "[[000001x]]", span: { line: 7, col: 57, }, },
    { raw: "[[０００００１]]", span: { line: 7, col: 69, }, },
  ])
  // Adjacent literal texts (including kept malformed tokens) are coalesced cleanly.
  assert_eq(inlines, [
    @ir.Inline::AdrRef("000001"),
    @ir.Inline::Text(
      " [[123]] [[00001]] [[0000001]] [[abc]] [[]] [[000001x]] [[０００００１]]",
    ),
  ])
}

///|
test "parse_markdown deduplicates and sorts adr_refs deterministically" {
  let md =
    #|See [[000005]], [[000001]], [[000003]].
    #|
    #|- Again [[000001]] and [[000002]]
    #|- And [[000005]]
  let parsed = @markdown.parse_markdown(md)
  assert_eq(parsed.adr_refs, ["000001", "000002", "000003", "000005"])
}

///|
test "parse_inlines handles Japanese UTF-8 and emoji surrogate pairs with accurate scalar columns" {
  let input = "日本語🚀**「高（`high`）」**と[[000004]]と[[99]]"
  let (inlines, refs, bad) = @markdown.parse_inlines(input, line=2, base_col=1)
  // Scalar positions (1-based):
  // 1:日 2:本 3:語 4:🚀 5:* 6:* 7:「 8:高 9:（ 10:` 11:h 12:i 13:g 14:h 15:` 16:） 17:」 18:* 19:* 20:と
  // 21:[ 22:[ 23:0 24:0 25:0 26:0 27:0 28:4 29:] 30:] 31:と 32:[
  assert_eq(refs, ["000004"])
  assert_eq(bad, [{ raw: "[[99]]", span: { line: 2, col: 32, }, }])
  assert_eq(inlines, [
    @ir.Inline::Text("日本語🚀"),
    @ir.Inline::Strong([
      @ir.Inline::Text("「高（"),
      @ir.Inline::Code("high"),
      @ir.Inline::Text("）」"),
    ]),
    @ir.Inline::Text("と"),
    @ir.Inline::AdrRef("000004"),
    @ir.Inline::Text("と[[99]]"),
  ])
}

///|
test "parse_markdown survives hostile unmatched and deeply nested inputs without panicking" {
  let buf = StringBuilder()
  for _ in 0..<200 {
    buf.write_string("[[")
  }
  for _ in 0..<200 {
    buf.write_string("**")
  }
  for _ in 0..<200 {
    buf.write_char('`')
    buf.write_char('a')
  }
  buf.write_string(" [unclosed](https://example.com/((((")
  let hostile = buf.to_string()
  let parsed = @markdown.parse_markdown(hostile)
  assert_eq(parsed.blocks.length(), 1)
  assert_eq(parsed.unclosed_fence, None)
}

///|
test "parse_markdown parses indented fenced blocks inside lists without breaking numbering" {
  let md =
    #|1. First item
    #|
    #|    ```ev-compare
    #|    options:
    #|      a: A
    #|      b: B
    #|    verdict: a
    #|    ```
    #|
    #|    ```moonbit
    #|    let x = 1
    #|    ```
    #|
    #|2. Second item
    #|  - Nested bullet
    #|    ```ev-tree
    #|    title: T
    #|    children:
    #|      - Leaf
    #|    ```
  let parsed = @markdown.parse_markdown(md, base_line=1)
  assert_eq(parsed.unclosed_fence, None)
  assert_eq(parsed.blocks.length(), 1)
  assert_eq(
    parsed.blocks[0],
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [@ir.Inline::Text("First item")],
          children: [
            @markdown.RawBlock::EvCompareRaw(
              body="    options:\n      a: A\n      b: B\n    verdict: a",
              content_span={ line: 4, col: 1, },
              fence_span={ line: 3, col: 5, },
            ),
            @markdown.RawBlock::CodeBlock(lang="moonbit", code="let x = 1", span={
              line: 10,
              col: 5,
            }),
          ],
          span: { line: 1, col: 1, },
        },
        {
          inlines: [@ir.Inline::Text("Second item")],
          children: [
            @markdown.RawBlock::BulletList(
              items=[
                {
                  inlines: [@ir.Inline::Text("Nested bullet")],
                  children: [
                    @markdown.RawBlock::EvTreeRaw(
                      body="    title: T\n    children:\n      - Leaf",
                      content_span={ line: 17, col: 1, },
                      fence_span={ line: 16, col: 5, },
                    ),
                  ],
                  span: { line: 15, col: 3, },
                },
              ],
              span={ line: 15, col: 3, },
            ),
          ],
          span: { line: 14, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  )
}

///|
test "parse_inlines handles 50KB adversarial unmatched links, parens, and triple-star floods in linear time" {
  // 1a. 50KB of unmatched `[a]((` before trailing `])` (all links unclosed)
  let unclosed_link_buf = StringBuilder(capacity=52000)
  for _ in 0..<10000 {
    unclosed_link_buf.write_string("[a]((")
  }
  unclosed_link_buf.write_string("])")
  let (unclosed_inlines, unclosed_refs, unclosed_bad) = @markdown.parse_inlines(
    unclosed_link_buf.to_string(),
  )
  assert_eq(unclosed_inlines.length(), 1)
  assert_eq(unclosed_refs, [])
  assert_eq(unclosed_bad, [])

  // 1b. 50KB of `[a](` before trailing `])` (last `[a](])` matches as a link)
  let link_buf = StringBuilder(capacity=52000)
  for _ in 0..<12500 {
    link_buf.write_string("[a](")
  }
  link_buf.write_string("])")
  let (link_inlines, link_refs, link_bad) = @markdown.parse_inlines(
    link_buf.to_string(),
  )
  assert_eq(link_inlines.length(), 2)
  assert_eq(link_refs, [])
  assert_eq(link_bad, [])

  // 2. 50KB of unmatched `[` before trailing `])`
  let bracket_buf = StringBuilder(capacity=52000)
  for _ in 0..<50000 {
    bracket_buf.write_char('[')
  }
  bracket_buf.write_string("])")
  let (br_inlines, _, _) = @markdown.parse_inlines(bracket_buf.to_string())
  assert_eq(br_inlines.length(), 1)

  // 3. 50KB of repeated `***x ` before trailing `* `
  let star_buf = StringBuilder(capacity=52000)
  for _ in 0..<10000 {
    star_buf.write_string("***x ")
  }
  star_buf.write_string("* ")
  let (star_inlines, _, _) = @markdown.parse_inlines(star_buf.to_string())
  assert_eq(star_inlines.length(), 1)

  // 4. 50KB of `*` followed by unclosed `](` inside emphasis scan
  let paren_buf = StringBuilder(capacity=52000)
  paren_buf.write_char('*')
  for _ in 0..<25000 {
    paren_buf.write_string("](")
  }
  paren_buf.write_string("a*")
  let (paren_inlines, _, _) = @markdown.parse_inlines(paren_buf.to_string())
  assert_eq(paren_inlines.length(), 1)

  // 5. Escaped backtick before another backtick still opens valid code span
  let (esc_tick, _, _) = @markdown.parse_inlines("\\``foo`")
  assert_eq(esc_tick, [@ir.Inline::Text("`"), @ir.Inline::Code("foo")])

  // 6. Triple-star floods with trailing `y**` and `y*` stay linear
  let star2_buf = StringBuilder(capacity=52000)
  for _ in 0..<10000 {
    star2_buf.write_string("***x ")
  }
  star2_buf.write_string("y**")
  let (star2_inlines, _, _) = @markdown.parse_inlines(star2_buf.to_string())
  assert_true(!star2_inlines.is_empty())

  let star1_buf = StringBuilder(capacity=52000)
  for _ in 0..<10000 {
    star1_buf.write_string("***x ")
  }
  star1_buf.write_string("y*")
  let (star1_inlines, _, _) = @markdown.parse_inlines(star1_buf.to_string())
  assert_true(!star1_inlines.is_empty())

  // 7. Pipe table row with thousands of unmatched backticks stays linear
  let tbl_buf = StringBuilder(capacity=22000)
  tbl_buf.write_string("| H |\n| --- |\n| ")
  for _ in 0..<10000 {
    tbl_buf.write_string("`a")
  }
  tbl_buf.write_string(" |")
  let tbl_parsed = @markdown.parse_markdown(tbl_buf.to_string())
  assert_eq(tbl_parsed.blocks.length(), 1)
}

///|
test "parse_inlines enforces configurable id_width including nested formatting and clamping" {
  let (inlines4, refs4, invalid4) = @markdown.parse_inlines(
    "See [[0049]], **[[0001]]**, [ref [[0012]]](https://example.com), and bad [[000001]] / [[049]] / [[004a]]",
    line=7,
    base_col=3,
    id_width=4,
  )
  assert_eq(refs4, ["0049", "0001", "0012"])
  assert_eq(invalid4, [
    { raw: "[[000001]]", span: { line: 7, col: 76, }, },
    { raw: "[[049]]", span: { line: 7, col: 89, }, },
    { raw: "[[004a]]", span: { line: 7, col: 99, }, },
  ])
  assert_true(inlines4.contains(@ir.Inline::AdrRef("0049")))

  // Width 1 edge case
  let (_, refs1, invalid1) = @markdown.parse_inlines(
    "[[7]] and [[07]] and [[]]",
    id_width=1,
  )
  assert_eq(refs1, ["7"])
  assert_eq(invalid1, [
    { raw: "[[07]]", span: { line: 1, col: 11, }, },
    { raw: "[[]]", span: { line: 1, col: 22, }, },
  ])

  // Non-positive widths clamp to default 6
  let (_, refs0, invalid0) = @markdown.parse_inlines(
    "[[000001]] and [[0049]]",
    id_width=0,
  )
  assert_eq(refs0, ["000001"])
  assert_eq(invalid0, [{ raw: "[[0049]]", span: { line: 1, col: 16, }, }])

  let (_, refs_neg, invalid_neg) = @markdown.parse_inlines(
    "[[000001]] and [[0049]]",
    id_width=-2,
  )
  assert_eq(refs_neg, ["000001"])
  assert_eq(invalid_neg, [{ raw: "[[0049]]", span: { line: 1, col: 16, }, }])

  // Upper bound: width 12 is valid; widths > 12 clamp to default 6
  let (_, refs12, invalid12) = @markdown.parse_inlines(
    "[[000000000001]] and [[000001]]",
    id_width=12,
  )
  assert_eq(refs12, ["000000000001"])
  assert_eq(invalid12, [{ raw: "[[000001]]", span: { line: 1, col: 22, }, }])

  let (_, refs99, invalid99) = @markdown.parse_inlines(
    "[[000001]] and [[0049]]",
    id_width=99,
  )
  assert_eq(refs99, ["000001"])
  assert_eq(invalid99, [{ raw: "[[0049]]", span: { line: 1, col: 16, }, }])

  let (_, refs_max, invalid_max) = @markdown.parse_inlines(
    "[[000001]] and [[0000000000001]]",
    id_width=2_147_483_647,
  )
  assert_eq(refs_max, ["000001"])
  assert_eq(invalid_max, [
    { raw: "[[0000000000001]]", span: { line: 1, col: 16, }, },
  ])
}

///|
test "parse_markdown propagates id_width across headings, lists, tables, and paragraphs" {
  let md =
    #|## Heading [[0049]]
    #|
    #|Paragraph with [[0001]] and bad [[000001]].
    #|
    #|- Bullet [[0002]] and bad [[123]]
    #|
    #|1. Ordered [[0003]]
    #|
    #|| Ref | Note |
    #|| --- | --- |
    #|| [[0004]] | bad [[123456]] |
  let parsed = @markdown.parse_markdown(md, base_line=10, id_width=4)
  assert_eq(parsed.adr_refs, ["0001", "0002", "0003", "0004", "0049"])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[000001]]", span: { line: 12, col: 33, }, },
    { raw: "[[123]]", span: { line: 14, col: 27, }, },
    { raw: "[[123456]]", span: { line: 20, col: 18, }, },
  ])

  // Clamping out-of-range id_width (< 1 or > 12) to 6 in parse_markdown
  let clamped = @markdown.parse_markdown("[[000001]] [[0049]]", id_width=0)
  assert_eq(clamped.adr_refs, ["000001"])
  assert_eq(clamped.invalid_adr_refs, [
    { raw: "[[0049]]", span: { line: 1, col: 12, }, },
  ])

  let clamped_high = @markdown.parse_markdown(
    "[[000001]] [[0049]]",
    id_width=99,
  )
  assert_eq(clamped_high.adr_refs, ["000001"])
  assert_eq(clamped_high.invalid_adr_refs, [
    { raw: "[[0049]]", span: { line: 1, col: 12, }, },
  ])
}

///|
test "parse_markdown parses ev-flow and ev-metrics fences at top level and inside nested lists" {
  let md =
    #|```ev-flow
    #|title: Migration
    #|steps:
    #|  - id: s1
    #|    label: Prepare [[000001]] [[bad]]
    #|```
    #|
    #|~~~  ev-metrics  
    #|title: Latency
    #|unit: ms
    #|bars:
    #|  - label: p95
    #|    value: 12.5
    #|~~~
    #|
    #|1. Stage one
    #|
    #|    ```ev-flow
    #|    title: Nested Flow
    #|    steps:
    #|      - id: a
    #|        label: Start
    #|    ```
    #|
    #|  - Sub bullet
    #|    ~~~ev-metrics
    #|    title: Nested Metrics
    #|    breakdown:
    #|      - label: Core
    #|        value: 100
    #|    ~~~
  let parsed = @markdown.parse_markdown(md, base_line=10)
  assert_eq(parsed.unclosed_fence, None)
  assert_eq(parsed.adr_refs, [])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::EvFlowRaw(
      body="title: Migration\nsteps:\n  - id: s1\n    label: Prepare [[000001]] [[bad]]",
      content_span={ line: 11, col: 1, },
      fence_span={ line: 10, col: 1, },
    ),
    @markdown.RawBlock::EvMetricsRaw(
      body="title: Latency\nunit: ms\nbars:\n  - label: p95\n    value: 12.5",
      content_span={ line: 18, col: 1, },
      fence_span={ line: 17, col: 1, },
    ),
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [@ir.Inline::Text("Stage one")],
          children: [
            @markdown.RawBlock::EvFlowRaw(
              body="    title: Nested Flow\n    steps:\n      - id: a\n        label: Start",
              content_span={ line: 28, col: 1, },
              fence_span={ line: 27, col: 5, },
            ),
            @markdown.RawBlock::BulletList(
              items=[
                {
                  inlines: [@ir.Inline::Text("Sub bullet")],
                  children: [
                    @markdown.RawBlock::EvMetricsRaw(
                      body="    title: Nested Metrics\n    breakdown:\n      - label: Core\n        value: 100",
                      content_span={ line: 36, col: 1, },
                      fence_span={ line: 35, col: 5, },
                    ),
                  ],
                  span: { line: 34, col: 3, },
                },
              ],
              span={ line: 34, col: 3, },
            ),
          ],
          span: { line: 25, col: 1, },
        },
      ],
      span={ line: 25, col: 1, },
    ),
  ])
}

///|
test "parse_markdown reports unclosed fence spans for top-level ev-flow and nested ev-metrics" {
  let top_unclosed =
    #|Intro
    #|
    #|```ev-flow
    #|title: Unclosed
  let parsed_top = @markdown.parse_markdown(top_unclosed, base_line=1)
  assert_eq(parsed_top.unclosed_fence, Some({ line: 3, col: 1, }))
  assert_eq(parsed_top.blocks, [
    @markdown.RawBlock::Paragraph(inlines=[@ir.Inline::Text("Intro")], span={
      line: 1,
      col: 1,
    }),
    @markdown.RawBlock::EvFlowRaw(
      body="title: Unclosed",
      content_span={ line: 4, col: 1, },
      fence_span={ line: 3, col: 1, },
    ),
  ])

  let nested_unclosed =
    #|- Item
    #|  ```ev-metrics
    #|  title: Unclosed
  let parsed_nested = @markdown.parse_markdown(nested_unclosed, base_line=5)
  assert_eq(parsed_nested.unclosed_fence, Some({ line: 6, col: 3, }))
  assert_eq(parsed_nested.blocks, [
    @markdown.RawBlock::BulletList(
      items=[
        {
          inlines: [@ir.Inline::Text("Item")],
          children: [
            @markdown.RawBlock::EvMetricsRaw(
              body="  title: Unclosed",
              content_span={ line: 7, col: 1, },
              fence_span={ line: 6, col: 3, },
            ),
          ],
          span: { line: 5, col: 1, },
        },
      ],
      span={ line: 5, col: 1, },
    ),
  ])
}

///|
test "parse_markdown parses nested GFM pipe tables in bullet lists with Japanese cells and id_width=4" {
  let md =
    #|- **根拠**: [[0049]] の計測結果。
    #|  | 対象 | コマンド | 参照 |
    #|  | :--- | :--- | ---: |
    #|  | パーサ | `a | b` | [[0012]] |
    #|  | レンダラ | x \| y | [[999]] |
    #|
    #|  補足 [[0050]]。
    #|- 二件目
    #|
    #|  | 項目 | 値 |
    #|  | --- | --- |
    #|  | 遅延 | **12 ms** |
  let parsed = @markdown.parse_markdown(md, base_line=1, id_width=4)
  assert_eq(parsed.unclosed_fence, None)
  assert_eq(parsed.adr_refs, ["0012", "0049", "0050"])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[999]]", span: { line: 5, col: 21, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::BulletList(
      items=[
        {
          inlines: [
            @ir.Inline::Strong([@ir.Inline::Text("根拠")]),
            @ir.Inline::Text(": "),
            @ir.Inline::AdrRef("0049"),
            @ir.Inline::Text(" の計測結果。"),
          ],
          children: [
            @markdown.RawBlock::Table(
              headers=[
                [@ir.Inline::Text("対象")],
                [@ir.Inline::Text("コマンド")],
                [@ir.Inline::Text("参照")],
              ],
              rows=[
                [
                  [@ir.Inline::Text("パーサ")],
                  [@ir.Inline::Code("a | b")],
                  [@ir.Inline::AdrRef("0012")],
                ],
                [
                  [@ir.Inline::Text("レンダラ")],
                  [@ir.Inline::Text("x | y")],
                  [@ir.Inline::Text("[[999]]")],
                ],
              ],
              span={ line: 2, col: 3, },
            ),
            @markdown.RawBlock::Paragraph(
              inlines=[
                @ir.Inline::Text("補足 "),
                @ir.Inline::AdrRef("0050"),
                @ir.Inline::Text("。"),
              ],
              span={ line: 7, col: 3, },
            ),
          ],
          span: { line: 1, col: 1, },
        },
        {
          inlines: [@ir.Inline::Text("二件目")],
          children: [
            @markdown.RawBlock::Table(
              headers=[[@ir.Inline::Text("項目")], [@ir.Inline::Text("値")]],
              rows=[
                [
                  [@ir.Inline::Text("遅延")],
                  [@ir.Inline::Strong([@ir.Inline::Text("12 ms")])],
                ],
              ],
              span={ line: 10, col: 3, },
            ),
          ],
          span: { line: 8, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  ])
}

///|
test "parse_markdown parses nested tables in ordered lists, star/plus bullets, and deep sub-lists" {
  let md =
    #|1. Ordered item
    #|   | H [[12]] | Val |
    #|   | --- | --- |
    #|   | ok | [[000001]] |
    #|   See `x | y` after table
    #|
    #|2. Deep item
    #|   * Star level 2
    #|     + Plus level 3
    #|       | K | V |
    #|       | --- | --- |
    #|       | a | [[000002]] |
    #|     Back in level 2
  let parsed = @markdown.parse_markdown(md, base_line=1)
  assert_eq(parsed.adr_refs, ["000001", "000002"])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[12]]", span: { line: 2, col: 8, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [@ir.Inline::Text("Ordered item")],
          children: [
            @markdown.RawBlock::Table(
              headers=[
                [@ir.Inline::Text("H [[12]]")],
                [@ir.Inline::Text("Val")],
              ],
              rows=[[[@ir.Inline::Text("ok")], [@ir.Inline::AdrRef("000001")]]],
              span={ line: 2, col: 4, },
            ),
            @markdown.RawBlock::Paragraph(
              inlines=[
                @ir.Inline::Text("See "),
                @ir.Inline::Code("x | y"),
                @ir.Inline::Text(" after table"),
              ],
              span={ line: 5, col: 4, },
            ),
          ],
          span: { line: 1, col: 1, },
        },
        {
          inlines: [@ir.Inline::Text("Deep item")],
          children: [
            @markdown.RawBlock::BulletList(
              items=[
                {
                  inlines: [@ir.Inline::Text("Star level 2")],
                  children: [
                    @markdown.RawBlock::BulletList(
                      items=[
                        {
                          inlines: [@ir.Inline::Text("Plus level 3")],
                          children: [
                            @markdown.RawBlock::Table(
                              headers=[
                                [@ir.Inline::Text("K")],
                                [@ir.Inline::Text("V")],
                              ],
                              rows=[
                                [
                                  [@ir.Inline::Text("a")],
                                  [@ir.Inline::AdrRef("000002")],
                                ],
                              ],
                              span={ line: 10, col: 8, },
                            ),
                          ],
                          span: { line: 9, col: 6, },
                        },
                      ],
                      span={ line: 9, col: 6, },
                    ),
                    @markdown.RawBlock::Paragraph(
                      inlines=[@ir.Inline::Text("Back in level 2")],
                      span={ line: 13, col: 6, },
                    ),
                  ],
                  span: { line: 8, col: 4, },
                },
              ],
              span={ line: 8, col: 4, },
            ),
          ],
          span: { line: 7, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  ])
}

///|
test "parse_markdown enforces nested table indent minimum and termination boundaries" {
  // Under-indented table candidate inside ordered list (2 < content_indent 3) stays paragraph.
  let under_indented =
    #|1. Ordered
    #|  | A | B |
    #|  | --- | --- |
  let parsed_under = @markdown.parse_markdown(under_indented)
  assert_eq(parsed_under.blocks, [
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [@ir.Inline::Text("Ordered | A | B | | --- | --- |")],
          children: [],
          span: { line: 1, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  ])

  // Dedent below content_indent terminates the table immediately.
  let dedented =
    #|1. Ordered
    #|   | A | B |
    #|   | --- | --- |
    #|   | 1 | 2 |
    #|  | dedented | row |
  let parsed_dedent = @markdown.parse_markdown(dedented)
  assert_eq(parsed_dedent.blocks, [
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [@ir.Inline::Text("Ordered")],
          children: [
            @markdown.RawBlock::Table(
              headers=[[@ir.Inline::Text("A")], [@ir.Inline::Text("B")]],
              rows=[[[@ir.Inline::Text("1")], [@ir.Inline::Text("2")]]],
              span={ line: 2, col: 4, },
            ),
            @markdown.RawBlock::Paragraph(
              inlines=[@ir.Inline::Text("| dedented | row |")],
              span={ line: 5, col: 3, },
            ),
          ],
          span: { line: 1, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  ])

  // Fence, sub-list, heading, and header-only nested tables stop cleanly.
  let boundaries =
    #|- Item
    #|  | A | B |
    #|  | --- | --- |
    #|  | 1 | 2 |
    #|  ```ev-flow
    #|  title: After
    #|  ```
    #|- With heading and sub-list
    #|  | H |
    #|  | --- |
    #|  - Sub | pipe
    #|  | X | Y |
    #|  | --- | --- |
    #|  ### Heading | pipe
    #|## Top | heading
  let parsed_bounds = @markdown.parse_markdown(boundaries)
  assert_eq(parsed_bounds.blocks, [
    @markdown.RawBlock::BulletList(
      items=[
        {
          inlines: [@ir.Inline::Text("Item")],
          children: [
            @markdown.RawBlock::Table(
              headers=[[@ir.Inline::Text("A")], [@ir.Inline::Text("B")]],
              rows=[[[@ir.Inline::Text("1")], [@ir.Inline::Text("2")]]],
              span={ line: 2, col: 3, },
            ),
            @markdown.RawBlock::EvFlowRaw(
              body="  title: After",
              content_span={ line: 6, col: 1, },
              fence_span={ line: 5, col: 3, },
            ),
          ],
          span: { line: 1, col: 1, },
        },
        {
          inlines: [@ir.Inline::Text("With heading and sub-list")],
          children: [
            @markdown.RawBlock::Table(
              headers=[[@ir.Inline::Text("H")]],
              rows=[],
              span={ line: 9, col: 3, },
            ),
            @markdown.RawBlock::BulletList(
              items=[
                {
                  inlines: [@ir.Inline::Text("Sub | pipe")],
                  children: [],
                  span: { line: 11, col: 3, },
                },
              ],
              span={ line: 11, col: 3, },
            ),
            @markdown.RawBlock::Table(
              headers=[[@ir.Inline::Text("X")], [@ir.Inline::Text("Y")]],
              rows=[],
              span={ line: 12, col: 3, },
            ),
            @markdown.RawBlock::Paragraph(
              inlines=[@ir.Inline::Text("### Heading | pipe")],
              span={ line: 14, col: 3, },
            ),
          ],
          span: { line: 8, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
    @markdown.RawBlock::Heading(
      level=2,
      text=[@ir.Inline::Text("Top | heading")],
      raw_text="Top | heading",
      span={ line: 15, col: 1, },
    ),
  ])
  // Indented ATX heading line containing '|' before a delimiter line is not a table.
  let heading_before_delim =
    #|- Item
    #|  ### A | B
    #|  | --- | --- |
  let parsed_hd = @markdown.parse_markdown(heading_before_delim)
  assert_eq(parsed_hd.blocks, [
    @markdown.RawBlock::BulletList(
      items=[
        {
          inlines: [@ir.Inline::Text("Item ### A | B | --- | --- |")],
          children: [],
          span: { line: 1, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  ])

  // Extra indent within content_indent + 3 and unpiped outer edges both parse as nested tables.
  let extra_and_unpiped =
    #|- Lead line 1
    #|  lead line 2
    #|    Col A | Col B
    #|    --- | :---:
    #|    v1 | v2
  let parsed_extra = @markdown.parse_markdown(extra_and_unpiped)
  assert_eq(parsed_extra.blocks, [
    @markdown.RawBlock::BulletList(
      items=[
        {
          inlines: [@ir.Inline::Text("Lead line 1 lead line 2")],
          children: [
            @markdown.RawBlock::Table(
              headers=[[@ir.Inline::Text("Col A")], [@ir.Inline::Text("Col B")]],
              rows=[[[@ir.Inline::Text("v1")], [@ir.Inline::Text("v2")]]],
              span={ line: 3, col: 5, },
            ),
          ],
          span: { line: 1, col: 1, },
        },
      ],
      span={ line: 1, col: 1, },
    ),
  ])
}

///|
test "parse_markdown handles adversarial backtick and pipe floods inside nested list tables in linear time" {
  // 1. Unmatched triple backtick followed by 5,000 piped inline code spans keeps column boundary exact.
  let code_pipe_buf = StringBuilder(capacity=32000)
  code_pipe_buf.write_string(
    "- Hostile item\n  | H1 | H2 |\n  | --- | --- |\n  | ```x ",
  )
  for _ in 0..<5000 {
    code_pipe_buf.write_string("`a|b`")
  }
  code_pipe_buf.write_string(" | tail |\n")
  let parsed1 = @markdown.parse_markdown(code_pipe_buf.to_string())
  assert_eq(parsed1.unclosed_fence, None)
  assert_eq(parsed1.blocks.length(), 1)
  match parsed1.blocks[0] {
    @markdown.RawBlock::BulletList(items~, ..) => {
      assert_eq(items.length(), 1)
      assert_eq(items[0].children.length(), 1)
      match items[0].children[0] {
        @markdown.RawBlock::Table(headers~, rows~, ..) => {
          assert_eq(headers.length(), 2)
          assert_eq(rows.length(), 1)
          assert_eq(rows[0][1], [@ir.Inline::Text("tail")])
        }
        _ => fail("expected nested Table")
      }
    }
    _ => fail("expected BulletList")
  }

  // 2. Odd-count unmatched backtick and pipe flood inside nested list table stays linear.
  let flood_buf = StringBuilder(capacity=36000)
  flood_buf.write_string("- Flood item\n  | H1 | H2 |\n  | --- | --- |\n  | ")
  for _ in 0..<10000 {
    flood_buf.write_string("`a|")
  }
  flood_buf.write_string("` |\n  ")
  for _ in 0..<5000 {
    flood_buf.write_string("``b ")
  }
  flood_buf.write_string("\n  normal tail\n")
  let parsed2 = @markdown.parse_markdown(flood_buf.to_string())
  assert_eq(parsed2.unclosed_fence, None)
  assert_eq(parsed2.blocks.length(), 1)
  match parsed2.blocks[0] {
    @markdown.RawBlock::BulletList(items~, ..) => {
      assert_eq(items.length(), 1)
      assert_eq(items[0].children.length(), 2)
    }
    _ => fail("expected BulletList")
  }
}

///|
test "parse_markdown lenient_refs accepts prefixes, whitespace, anchors, and labels" {
  let body =
    #|[[000001]] [[ 000001 ]] [[ADR-000001]] [[adr000001]] [[000001|Some label]] [[000001| ]] [[000001|000001]] [[000001#Decision]] [[000001 # Decision | label]] [[000001|left | right]] [[000001|*stars* and <b>]]
  let parsed = @markdown.parse_markdown(body, lenient_refs=true)
  assert_eq(parsed.adr_refs, ["000001"])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.literal_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::AdrRef("000001"),
        @ir.Inline::Text(" "),
        @ir.Inline::AdrRef("000001"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000001", label="ADR-000001"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000001", label="adr000001"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000001", label="Some label"),
        @ir.Inline::Text(" "),
        @ir.Inline::AdrRef("000001"),
        @ir.Inline::Text(" "),
        @ir.Inline::AdrRef("000001"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000001", label="000001#Decision"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000001", label="label"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000001", label="left | right"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000001", label="*stars* and <b>"),
      ],
      span={ line: 1, col: 1, },
    ),
  ])

  let (inlines, refs, bad) = @markdown.parse_inlines(
    "[[ADR-000002|Ref *em* <b>]] and [[000003|a | b]]",
    lenient_refs=true,
  )
  assert_eq(refs, ["000002", "000003"])
  assert_eq(bad, [])
  assert_eq(inlines, [
    @ir.Inline::LabeledAdrRef(id="000002", label="Ref *em* <b>"),
    @ir.Inline::Text(" and "),
    @ir.Inline::LabeledAdrRef(id="000003", label="a | b"),
  ])
}

///|
test "parse_markdown lenient_refs respects id_width=4" {
  let body = "[[0049]] [[ADR-0049|x]] [[000049]]"
  let parsed = @markdown.parse_markdown(
    body,
    base_line=3,
    id_width=4,
    lenient_refs=true,
  )
  assert_eq(parsed.adr_refs, ["0049"])
  assert_eq(parsed.literal_refs, [])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[000049]]", span: { line: 3, col: 25, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::AdrRef("0049"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="0049", label="x"),
        @ir.Inline::Text(" [[000049]]"),
      ],
      span={ line: 3, col: 1, },
    ),
  ])

  let (inlines, refs, bad) = @markdown.parse_inlines(
    "[[0049]] [[ADR-0050|x]] [[000049]]",
    line=3,
    base_col=1,
    id_width=4,
    lenient_refs=true,
  )
  assert_eq(refs, ["0049", "0050"])
  assert_eq(bad, [{ raw: "[[000049]]", span: { line: 3, col: 25, }, }])
  assert_eq(inlines, [
    @ir.Inline::AdrRef("0049"),
    @ir.Inline::Text(" "),
    @ir.Inline::LabeledAdrRef(id="0050", label="x"),
    @ir.Inline::Text(" [[000049]]"),
  ])
}

///|
test "parse_markdown lenient_refs records wrong digit count refs as invalid with exact spans" {
  let body = "See [[0001]], [[ADR-0001|x]], [[0000001#a]], [[12]]."
  let parsed = @markdown.parse_markdown(body, base_line=5, lenient_refs=true)
  assert_eq(parsed.adr_refs, [])
  assert_eq(parsed.literal_refs, ["[[12]]"])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[0001]]", span: { line: 5, col: 5, }, },
    { raw: "[[ADR-0001|x]]", span: { line: 5, col: 15, }, },
    { raw: "[[0000001#a]]", span: { line: 5, col: 31, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::Text("See [[0001]], [[ADR-0001|x]], [[0000001#a]], [[12]]."),
      ],
      span={ line: 5, col: 1, },
    ),
  ])
}

///|
test "parse_markdown lenient_refs treats non-ID tokens as literal_refs deduplicated and sorted" {
  let body =
    #|[[PM-2026-009]] [[12]] [[ADR-12]] [[glossary|Glossary]] [[]] [[#heading]] [[|label]] [[０００００１]] [[PM-2026-009]]
  let parsed = @markdown.parse_markdown(body, lenient_refs=true)
  assert_eq(parsed.adr_refs, [])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.literal_refs, [
    "[[#heading]]", "[[12]]", "[[ADR-12]]", "[[PM-2026-009]]", "[[]]", "[[glossary|Glossary]]",
    "[[|label]]", "[[０００００１]]",
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::Text(
          "[[PM-2026-009]] [[12]] [[ADR-12]] [[glossary|Glossary]] [[]] [[#heading]] [[|label]] [[０００００１]] [[PM-2026-009]]",
        ),
      ],
      span={ line: 1, col: 1, },
    ),
  ])

  let (inlines, refs, bad) = @markdown.parse_inlines(
    "[[PM-2026-009]] [[glossary|Glossary]]",
    lenient_refs=true,
  )
  assert_eq(refs, [])
  assert_eq(bad, [])
  assert_eq(inlines, [@ir.Inline::Text("[[PM-2026-009]] [[glossary|Glossary]]")])
}

///|
test "parse_markdown lenient_refs preserves leading bang before wikilink" {
  let body = "![[000002]]\n\n![[000003|Diagram]]"
  let parsed = @markdown.parse_markdown(body, lenient_refs=true)
  assert_eq(parsed.adr_refs, ["000002", "000003"])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.literal_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("!"), @ir.Inline::AdrRef("000002")],
      span={ line: 1, col: 1, },
    ),
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::Text("!"),
        @ir.Inline::LabeledAdrRef(id="000003", label="Diagram"),
      ],
      span={ line: 3, col: 1, },
    ),
  ])

  let (inlines, refs, bad) = @markdown.parse_inlines(
    "![[000002]]",
    lenient_refs=true,
  )
  assert_eq(refs, ["000002"])
  assert_eq(bad, [])
  assert_eq(inlines, [@ir.Inline::Text("!"), @ir.Inline::AdrRef("000002")])
}

///|
test "parse_markdown lenient_refs parses escaped pipe inside GFM table cell wikilink" {
  let body = "| Ref | Note |\n| --- | --- |\n| [[000001\\|label]] | ok |"
  let parsed = @markdown.parse_markdown(body, lenient_refs=true)
  assert_eq(parsed.adr_refs, ["000001"])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.literal_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Table(
      headers=[[@ir.Inline::Text("Ref")], [@ir.Inline::Text("Note")]],
      rows=[
        [
          [@ir.Inline::LabeledAdrRef(id="000001", label="label")],
          [@ir.Inline::Text("ok")],
        ],
      ],
      span={ line: 1, col: 1, },
    ),
  ])
}

///|
test "parse_markdown lenient_refs applies uniformly across blocks and skips code" {
  let body =
    #|## Heading [[000001|H]] [[PM-2026-001]]
    #|
    #|Paragraph **[[000002|S]]** and [[PM-2026-002]] with `[[000005|C]] [[PM-2026-005]] [[123]]`.
    #|
    #|- Bullet [[000003|B]] [[PM-2026-003]]
    #|
    #|1. Ordered [[000004|O]] [[PM-2026-004]]
    #|
    #|```
    #|[[000006|F]] [[PM-2026-006]] [[456]]
    #|```
  let parsed = @markdown.parse_markdown(body, lenient_refs=true)
  assert_eq(parsed.adr_refs, ["000001", "000002", "000003", "000004"])
  assert_eq(parsed.literal_refs, [
    "[[PM-2026-001]]", "[[PM-2026-002]]", "[[PM-2026-003]]", "[[PM-2026-004]]",
  ])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Heading(
      level=2,
      text=[
        @ir.Inline::Text("Heading "),
        @ir.Inline::LabeledAdrRef(id="000001", label="H"),
        @ir.Inline::Text(" [[PM-2026-001]]"),
      ],
      raw_text="Heading [[000001|H]] [[PM-2026-001]]",
      span={ line: 1, col: 1, },
    ),
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::Text("Paragraph "),
        @ir.Inline::Strong([@ir.Inline::LabeledAdrRef(id="000002", label="S")]),
        @ir.Inline::Text(" and [[PM-2026-002]] with "),
        @ir.Inline::Code("[[000005|C]] [[PM-2026-005]] [[123]]"),
        @ir.Inline::Text("."),
      ],
      span={ line: 3, col: 1, },
    ),
    @markdown.RawBlock::BulletList(
      items=[
        {
          inlines: [
            @ir.Inline::Text("Bullet "),
            @ir.Inline::LabeledAdrRef(id="000003", label="B"),
            @ir.Inline::Text(" [[PM-2026-003]]"),
          ],
          children: [],
          span: { line: 5, col: 1, },
        },
      ],
      span={ line: 5, col: 1, },
    ),
    @markdown.RawBlock::OrderedList(
      items=[
        {
          inlines: [
            @ir.Inline::Text("Ordered "),
            @ir.Inline::LabeledAdrRef(id="000004", label="O"),
            @ir.Inline::Text(" [[PM-2026-004]]"),
          ],
          children: [],
          span: { line: 7, col: 1, },
        },
      ],
      span={ line: 7, col: 1, },
    ),
    @markdown.RawBlock::CodeBlock(
      lang="",
      code="[[000006|F]] [[PM-2026-006]] [[456]]",
      span={ line: 9, col: 1, },
    ),
  ])
}

///|
test "parse_markdown lenient_refs handles adjacent tokens and trailing text" {
  let body = "[[000001|Ref]]tail [[PM-2026-009]]tail [[000001]][[000002|Two]] [[PM-2026-001]][[000003]]"
  let parsed = @markdown.parse_markdown(body, lenient_refs=true)
  assert_eq(parsed.adr_refs, ["000001", "000002", "000003"])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.literal_refs, ["[[PM-2026-001]]", "[[PM-2026-009]]"])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::LabeledAdrRef(id="000001", label="Ref"),
        @ir.Inline::Text("tail [[PM-2026-009]]tail "),
        @ir.Inline::AdrRef("000001"),
        @ir.Inline::LabeledAdrRef(id="000002", label="Two"),
        @ir.Inline::Text(" [[PM-2026-001]]"),
        @ir.Inline::AdrRef("000003"),
      ],
      span={ line: 1, col: 1, },
    ),
  ])

  let (inlines, refs, bad) = @markdown.parse_inlines(
    "[[000001|Ref]]tail [[000002]][[000003|Two]]",
    lenient_refs=true,
  )
  assert_eq(refs, ["000001", "000002", "000003"])
  assert_eq(bad, [])
  assert_eq(inlines, [
    @ir.Inline::LabeledAdrRef(id="000001", label="Ref"),
    @ir.Inline::Text("tail "),
    @ir.Inline::AdrRef("000002"),
    @ir.Inline::LabeledAdrRef(id="000003", label="Two"),
  ])
}

///|
test "parse_markdown lenient_refs handles long line of [[x]] tokens in linear time" {
  let buf = StringBuilder(capacity=52000)
  for _ in 0..<10000 {
    buf.write_string("[[x]]")
  }
  let line = buf.to_string()
  let parsed = @markdown.parse_markdown(line, lenient_refs=true)
  assert_eq(parsed.blocks.length(), 1)
  assert_eq(parsed.adr_refs, [])
  assert_eq(parsed.invalid_adr_refs, [])
  assert_eq(parsed.literal_refs, ["[[x]]"])

  let (inlines, refs, bad) = @markdown.parse_inlines(line, lenient_refs=true)
  assert_eq(inlines.length(), 1)
  assert_eq(refs, [])
  assert_eq(bad, [])
}

///|
test "parse_markdown default lenient_refs=false keeps legacy invalid_adr_refs and empty literal_refs" {
  let body = "[[PM-2026-009]] and [[000001|x]]"
  let parsed = @markdown.parse_markdown(body)
  assert_eq(parsed.adr_refs, [])
  assert_eq(parsed.literal_refs, [])
  assert_eq(parsed.invalid_adr_refs, [
    { raw: "[[PM-2026-009]]", span: { line: 1, col: 1, }, },
    { raw: "[[000001|x]]", span: { line: 1, col: 21, }, },
  ])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[@ir.Inline::Text("[[PM-2026-009]] and [[000001|x]]")],
      span={ line: 1, col: 1, },
    ),
  ])

  let (inlines, refs, bad) = @markdown.parse_inlines(body)
  assert_eq(refs, [])
  assert_eq(bad, [
    { raw: "[[PM-2026-009]]", span: { line: 1, col: 1, }, },
    { raw: "[[000001|x]]", span: { line: 1, col: 21, }, },
  ])
  assert_eq(inlines, [@ir.Inline::Text("[[PM-2026-009]] and [[000001|x]]")])
}

///|
test "parse_markdown lenient_refs trims full-width and no-break spaces around target and label" {
  let body = "[[\u{3000}000001\u{3000}]] [[000002|\u{3000}Core\u{00A0}]] [[000003|\u{3000}]] [[ADR-000004\u{3000}#Decision]]"
  let parsed = @markdown.parse_markdown(body, lenient_refs=true)
  assert_eq(parsed.adr_refs, ["000001", "000002", "000003", "000004"])
  assert_eq(parsed.literal_refs, [])
  assert_eq(parsed.blocks, [
    @markdown.RawBlock::Paragraph(
      inlines=[
        @ir.Inline::AdrRef("000001"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(id="000002", label="Core"),
        @ir.Inline::Text(" "),
        @ir.Inline::AdrRef("000003"),
        @ir.Inline::Text(" "),
        @ir.Inline::LabeledAdrRef(
          id="000004",
          label="ADR-000004\u{3000}#Decision",
        ),
      ],
      span={ line: 1, col: 1, },
    ),
  ])
}
