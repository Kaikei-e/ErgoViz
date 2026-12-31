///|
fn leaf(label : String, note? : String) -> @layout.LayoutInputNode {
  { label, note, children: [], }
}

///|
fn branch(
  label : String,
  children : Array[@layout.LayoutInputNode],
  note? : String,
) -> @layout.LayoutInputNode {
  { label, note, children, }
}

///|
fn box_center_x(b : @layout.BoxRect) -> Int32 {
  b.x + b.width / 2
}

///|
fn abs_int(v : Int32) -> Int32 {
  if v < 0 {
    -v
  } else {
    v
  }
}

///|
fn assert_layout_invariants(
  layout : @layout.TreeLayout,
  expected_nodes : Int32,
) -> Unit raise {
  let margin = 16
  let min_h_gap = 20
  let min_box_w = 88
  assert_eq(layout.boxes.length(), expected_nodes)
  assert_true(layout.width > 0)
  assert_true(layout.height > 0)
  for i = 0; i < layout.boxes.length(); i = i + 1 {
    let b = layout.boxes[i]
    assert_eq(b.id, i)
    assert_true(b.width >= min_box_w)
    assert_true(b.height == 36 || b.height == 54)
    assert_true(b.x >= margin)
    assert_true(b.y >= margin)
    assert_true(b.x + b.width <= layout.width - margin)
    assert_true(b.y + b.height <= layout.height - margin)
    for j = i + 1; j < layout.boxes.length(); j = j + 1 {
      let other = layout.boxes[j]
      if b.depth == other.depth {
        assert_eq(b.y, other.y)
        let separated = b.x + b.width + min_h_gap <= other.x ||
          other.x + other.width + min_h_gap <= b.x
        assert_true(separated)
      } else {
        let vertically_disjoint = b.y + b.height < other.y ||
          other.y + other.height < b.y
        assert_true(vertically_disjoint)
      }
    }
  }
  for seg in layout.connectors {
    let is_vertical = seg.x1 == seg.x2 && seg.y1 < seg.y2
    let is_horizontal = seg.y1 == seg.y2 && seg.x1 < seg.x2
    assert_true(is_vertical || is_horizontal)
    assert_true(seg.x1 >= 0 && seg.x2 <= layout.width)
    assert_true(seg.y1 >= 0 && seg.y2 <= layout.height)
    for b in layout.boxes {
      if is_horizontal {
        let strictly_inside_y = seg.y1 > b.y && seg.y1 < b.y + b.height
        let overlaps_x = seg.x2 > b.x && seg.x1 < b.x + b.width
        assert_false(strictly_inside_y && overlaps_x)
      } else {
        let strictly_inside_x = seg.x1 > b.x && seg.x1 < b.x + b.width
        let overlaps_y = seg.y2 > b.y && seg.y1 < b.y + b.height
        assert_false(strictly_inside_x && overlaps_y)
      }
    }
  }
}

///|
test "uax11 char_display_width categories" {
  // Narrow / ASCII printable -> 1
  assert_eq(@layout.char_display_width(' '), 1)
  assert_eq(@layout.char_display_width('A'), 1)
  assert_eq(@layout.char_display_width('z'), 1)
  assert_eq(@layout.char_display_width('0'), 1)
  assert_eq(@layout.char_display_width('~'), 1)
  // Halfwidth Katakana -> 1
  assert_eq(@layout.char_display_width('ｱ'), 1)
  assert_eq(@layout.char_display_width('ﾝ'), 1)
  assert_eq(@layout.char_display_width('｡'), 1)
  // C0/C1 controls -> 0
  assert_eq(@layout.char_display_width('\u{0000}'), 0)
  assert_eq(@layout.char_display_width('\n'), 0)
  assert_eq(@layout.char_display_width('\t'), 0)
  assert_eq(@layout.char_display_width('\u{007F}'), 0)
  assert_eq(@layout.char_display_width('\u{0085}'), 0)
  assert_eq(@layout.char_display_width('\u{009F}'), 0)
  // Combining marks, ZWJ/ZWNJ/BOM, variation selectors -> 0
  assert_eq(@layout.char_display_width('\u{0301}'), 0)
  assert_eq(@layout.char_display_width('\u{1AB0}'), 0)
  assert_eq(@layout.char_display_width('\u{1DC0}'), 0)
  assert_eq(@layout.char_display_width('\u{20D0}'), 0)
  assert_eq(@layout.char_display_width('\u{FE20}'), 0)
  assert_eq(@layout.char_display_width('\u{3099}'), 0)
  assert_eq(@layout.char_display_width('\u{309A}'), 0)
  assert_eq(@layout.char_display_width('\u{200B}'), 0)
  assert_eq(@layout.char_display_width('\u{200D}'), 0)
  assert_eq(@layout.char_display_width('\u{FEFF}'), 0)
  assert_eq(@layout.char_display_width('\u{FE0F}'), 0)
  assert_eq(@layout.char_display_width('\u{E0100}'), 0)
  // Wide: Hiragana, Katakana, Kanji (BMP + Ext A + Ext B), Hangul
  assert_eq(@layout.char_display_width('あ'), 2)
  assert_eq(@layout.char_display_width('ア'), 2)
  assert_eq(@layout.char_display_width('漢'), 2)
  assert_eq(@layout.char_display_width('　'), 2)
  assert_eq(@layout.char_display_width('\u{3400}'), 2)
  assert_eq(@layout.char_display_width('𠮷'), 2)
  assert_eq(@layout.char_display_width('한'), 2)
  // Fullwidth ASCII & symbols -> 2
  assert_eq(@layout.char_display_width('Ａ'), 2)
  assert_eq(@layout.char_display_width('０'), 2)
  assert_eq(@layout.char_display_width('￥'), 2)
  // Ambiguous (A) = 2 fixed policy
  assert_eq(@layout.char_display_width('→'), 2)
  assert_eq(@layout.char_display_width('○'), 2)
  assert_eq(@layout.char_display_width('●'), 2)
  assert_eq(@layout.char_display_width('─'), 2)
  assert_eq(@layout.char_display_width('α'), 2)
  assert_eq(@layout.char_display_width('Д'), 2)
  assert_eq(@layout.char_display_width('…'), 2)
  assert_eq(@layout.char_display_width('※'), 2)
  assert_eq(@layout.char_display_width('①'), 2)
  assert_eq(@layout.char_display_width('Ⅰ'), 2)
  // Emoji & pictographs -> 2
  assert_eq(@layout.char_display_width('🚀'), 2)
  assert_eq(@layout.char_display_width('⌚'), 2)
  assert_eq(@layout.char_display_width('⏰'), 2)
  assert_eq(@layout.char_display_width('☀'), 2)
  assert_eq(@layout.char_display_width('✅'), 2)
}

///|
test "estimate_text_units handles utf16 surrogate pairs and combining marks" {
  assert_eq(@layout.estimate_text_units(""), 0)
  assert_eq(@layout.estimate_text_units("Hello"), 5)
  assert_eq(@layout.estimate_text_units("ひらがな"), 8)
  assert_eq(@layout.estimate_text_units("設計決定"), 8)
  assert_eq(@layout.estimate_text_units("ｱｲｳ"), 3)
  assert_eq(@layout.estimate_text_units("ＡＢＣ"), 6)
  assert_eq(@layout.estimate_text_units("A→B ○"), 7)
  // Combining marks contribute 0
  assert_eq(@layout.estimate_text_units("e\u{0301}"), 1)
  assert_eq(@layout.estimate_text_units("か\u{3099}"), 2)
  assert_eq(@layout.estimate_text_units("☀\u{FE0F}"), 2)
  // Surrogate pairs count as 1 Unicode scalar (width 2), not 2 UTF-16 units
  assert_eq(@layout.estimate_text_units("🚀"), 2)
  assert_eq(@layout.estimate_text_units("𠮷野家"), 6)
  assert_eq(@layout.estimate_text_units("ADR設計: A→B ○"), 16)
}

///|
test "title_step maps text units at 32/33, 72/73, and 100/101 boundaries" {
  assert_eq(@layout.title_step(""), 1)
  // ASCII: 1 unit per character
  let ascii32 = "12345678901234567890123456789012"
  let ascii33 = ascii32 + "3"
  let ascii72 = ascii32 + ascii32 + "12345678"
  let ascii73 = ascii72 + "9"
  let ascii100 = ascii72 + "1234567890123456789012345678"
  let ascii101 = ascii100 + "9"
  assert_eq(@layout.title_step(ascii32), 1)
  assert_eq(@layout.title_step(ascii33), 2)
  assert_eq(@layout.title_step(ascii72), 2)
  assert_eq(@layout.title_step(ascii73), 3)
  assert_eq(@layout.title_step(ascii100), 3)
  assert_eq(@layout.title_step(ascii101), 4)
  // Japanese text: 2 units per character
  let jp16 = "あいうえおかきくけこさしすせそた"
  let jp17 = jp16 + "ち"
  let jp36 = jp16 + jp16 + "あいウエ"
  let jp37 = jp36 + "オ"
  let jp50 = jp36 + "かきくけこさしすせそたちつて"
  let jp51 = jp50 + "と"
  assert_eq(@layout.estimate_text_units(jp16), 32)
  assert_eq(@layout.estimate_text_units(jp17), 34)
  assert_eq(@layout.estimate_text_units(jp36), 72)
  assert_eq(@layout.estimate_text_units(jp37), 74)
  assert_eq(@layout.estimate_text_units(jp50), 100)
  assert_eq(@layout.estimate_text_units(jp51), 102)
  assert_eq(@layout.title_step(jp16), 1)
  assert_eq(@layout.title_step(jp17), 2)
  assert_eq(@layout.title_step(jp36), 2)
  assert_eq(@layout.title_step(jp37), 3)
  assert_eq(@layout.title_step(jp50), 3)
  assert_eq(@layout.title_step(jp51), 4)
  // Mixed Japanese + ASCII hitting exact odd boundaries (33, 73, 101)
  let jp15 = "あいうえおかきくけこさしすせそ"
  assert_eq(@layout.title_step(jp15 + "ab"), 1)
  assert_eq(@layout.title_step(jp15 + "abc"), 2)
  let jp35 = jp16 + jp16 + "あいう"
  assert_eq(@layout.title_step(jp35 + "ab"), 2)
  assert_eq(@layout.title_step(jp35 + "abc"), 3)
  let jp49 = jp36 + "かきくけこさしすせそたちつ"
  assert_eq(@layout.title_step(jp49 + "ab"), 3)
  assert_eq(@layout.title_step(jp49 + "abc"), 4)
}

///|
test "default_compact_limits and tree metrics" {
  let lim = @layout.default_compact_limits()
  assert_eq(lim.max_nodes, 15)
  assert_eq(lim.max_depth, 4)
  assert_eq(lim.max_label_units, 24)
  assert_eq(lim.max_note_units, 28)
  let single = leaf("Root")
  assert_eq(@layout.tree_node_count(single), 1)
  assert_eq(@layout.tree_max_depth(single), 0)
  let deep = branch("Root", [
    branch("L1", [branch("L2", [branch("L3", [leaf("L4")])])]),
    leaf("R1"),
  ])
  assert_eq(@layout.tree_node_count(deep), 6)
  assert_eq(@layout.tree_max_depth(deep), 4)
}

///|
test "is_compact_tree acceptance and rejection boundaries" {
  // Root without children (depth 0) is rejected
  assert_false(@layout.is_compact_tree(leaf("Root")))
  // Empty root label is rejected
  assert_false(@layout.is_compact_tree(branch("", [leaf("Child")])))
  // Flat depth-1 tree within limits is accepted
  assert_true(@layout.is_compact_tree(branch("Root", [leaf("A"), leaf("B")])))
  // Exact max_nodes = 15 accepted, 16 rejected
  let children_14 : Array[@layout.LayoutInputNode] = []
  for i = 0; i < 14; i = i + 1 {
    children_14.push(leaf("N"))
  }
  assert_true(@layout.is_compact_tree(branch("Root", children_14)))
  let children_15 : Array[@layout.LayoutInputNode] = []
  for i = 0; i < 15; i = i + 1 {
    children_15.push(leaf("N"))
  }
  assert_false(@layout.is_compact_tree(branch("Root", children_15)))
  // Exact max_depth = 4 accepted, depth 5 rejected
  let depth4 = branch("D0", [
    branch("D1", [branch("D2", [branch("D3", [leaf("D4")])])]),
  ])
  assert_true(@layout.is_compact_tree(depth4))
  let depth5 = branch("D0", [
    branch("D1", [branch("D2", [branch("D3", [branch("D4", [leaf("D5")])])])]),
  ])
  assert_false(@layout.is_compact_tree(depth5))
  // Exact label units = 24 (12 Kanji) accepted, 26 (13 Kanji) rejected
  let label24 = "一二三四五六七八九十百千"
  let label26 = "一二三四五六七八九十百千万"
  assert_true(@layout.is_compact_tree(branch("Root", [leaf(label24)])))
  assert_false(@layout.is_compact_tree(branch("Root", [leaf(label26)])))
  // Exact note units = 28 (14 Kanji) accepted, 30 (15 Kanji) rejected
  let note28 = "一二三四五六七八九十百千万億"
  let note30 = "一二三四五六七八九十百千万億兆"
  assert_true(
    @layout.is_compact_tree(branch("Root", [leaf("OK", note=note28)])),
  )
  assert_false(
    @layout.is_compact_tree(branch("Root", [leaf("OK", note=note30)])),
  )
  // Custom limits override defaults
  let strict : @layout.CompactLimits = {
    max_nodes: 2,
    max_depth: 1,
    max_label_units: 4,
    max_note_units: 4,
  }
  assert_true(@layout.is_compact_tree(branch("R", [leaf("A")]), limits=strict))
  assert_false(
    @layout.is_compact_tree(branch("R", [leaf("A"), leaf("B")]), limits=strict),
  )
  assert_false(
    @layout.is_compact_tree(branch("RootX", [leaf("A")]), limits=strict),
  )
}

///|
test "layout_compact_tree handles single root gracefully" {
  let layout = @layout.layout_compact_tree(leaf("Solo"))
  assert_layout_invariants(layout, 1)
  assert_eq(layout.connectors.length(), 0)
  assert_eq(layout.boxes[0].x, 16)
  assert_eq(layout.boxes[0].y, 16)
  assert_eq(layout.boxes[0].width, 88)
  assert_eq(layout.boxes[0].height, 36)
  assert_eq(layout.width, 88 + 32)
  assert_eq(layout.height, 36 + 32)
}

///|
test "layout_compact_tree centers parent and connects orthogonal segments" {
  let tree = branch("Decision", [leaf("Option A"), leaf("Option B")])
  let layout = @layout.layout_compact_tree(tree)
  assert_layout_invariants(layout, 3)
  let root = layout.boxes[0]
  let left = layout.boxes[1]
  let right = layout.boxes[2]
  assert_eq(root.depth, 0)
  assert_eq(left.depth, 1)
  assert_eq(right.depth, 1)
  let parent_cx = box_center_x(root)
  let children_mid_sum = box_center_x(left) + box_center_x(right)
  assert_true(abs_int(children_mid_sum - 2 * parent_cx) <= 1)
  // 2 children -> 1 vertical stem + 1 horizontal bus + 2 vertical drops = 4 segments
  assert_eq(layout.connectors.length(), 4)
  assert_eq(layout.connectors[0].x1, parent_cx)
  assert_eq(layout.connectors[0].y1, root.y + root.height)
  assert_eq(layout.connectors[1].x1, box_center_x(left))
  assert_eq(layout.connectors[1].x2, box_center_x(right))
  assert_eq(layout.connectors[2].x2, box_center_x(left))
  assert_eq(layout.connectors[2].y2, left.y)
  assert_eq(layout.connectors[3].x2, box_center_x(right))
  assert_eq(layout.connectors[3].y2, right.y)
}

///|
test "layout_compact_tree non-overlap on asymmetric deep and wide-leaf trees" {
  // Left subtree much deeper than right subtree, with wide leaves under narrow parents
  let left_deep = branch("R", [
    branch("A", [
      branch("A1", [
        leaf("設計決定の根拠一"),
        leaf("設計決定の根拠二"),
      ]),
      leaf("A2"),
    ]),
    branch("B", [leaf("選択肢→採用○")]),
  ])
  let layout_l = @layout.layout_compact_tree(left_deep)
  assert_layout_invariants(layout_l, 8)
  // Right subtree much deeper than left subtree
  let right_deep = branch("R", [
    leaf("L"),
    branch("B", [
      leaf("B1"),
      branch("B2", [
        leaf("広幅ノード左一"),
        leaf("広幅ノード右二"),
      ]),
    ]),
  ])
  let layout_r = @layout.layout_compact_tree(right_deep)
  assert_layout_invariants(layout_r, 7)
  // Cousin collision: narrow siblings with very wide leaves underneath
  let cousin_stress = branch("Root", [
    branch("L", [
      leaf("左の広幅子ノードA"),
      leaf("左の広幅子ノードB"),
    ]),
    branch("R", [
      leaf("右の広幅子ノードC"),
      leaf("右の広幅子ノードD"),
    ]),
  ])
  let layout_c = @layout.layout_compact_tree(cousin_stress)
  assert_layout_invariants(layout_c, 7)
  // 3-child non-adjacent collision: deep wide C0, shallow C1, deep wide C2
  let non_adjacent = branch("Root", [
    branch("C0", [
      branch("C0a", [
        leaf("深い左ノード一二三"),
        leaf("深い左ノード四五六"),
      ]),
    ]),
    leaf("C1"),
    branch("C2", [
      branch("C2a", [
        leaf("深い右ノード一二三"),
        leaf("深い右ノード四五六"),
      ]),
    ]),
  ])
  let layout_n = @layout.layout_compact_tree(non_adjacent)
  assert_layout_invariants(layout_n, 10)
}

///|
test "layout_compact_tree handles mixed note heights on same depth row" {
  let tree = branch(
    "ADR",
    [
      branch("Short", [leaf("Leaf 1"), leaf("Leaf 2")]),
      leaf("WithNote", note="補足メモ: 検証済み"),
    ],
    note="決定概要",
  )
  let layout = @layout.layout_compact_tree(tree)
  assert_layout_invariants(layout, 5)
  assert_eq(layout.boxes[0].height, 54)
  assert_eq(layout.boxes[1].height, 36)
  assert_eq(layout.boxes[4].height, 54)
  // Same depth row shares top y, and next depth clears tallest box (54)
  assert_eq(layout.boxes[1].y, layout.boxes[4].y)
  assert_true(layout.boxes[2].y >= layout.boxes[4].y + 54 + 36)
}

///|
test "layout_compact_tree handles unary chains and wide parents cleanly" {
  // Narrow -> wide -> narrow unary chain stays centered along one vertical axis
  let chain = branch("R", [
    branch("とても長い中間ラベル文字", [leaf("End")]),
  ])
  let chain_layout = @layout.layout_compact_tree(chain)
  assert_layout_invariants(chain_layout, 3)
  assert_eq(chain_layout.connectors.length(), 2)
  let c0 = box_center_x(chain_layout.boxes[0])
  let c1 = box_center_x(chain_layout.boxes[1])
  let c2 = box_center_x(chain_layout.boxes[2])
  assert_eq(c0, c1)
  assert_eq(c1, c2)
  // Wide parents over narrow children maintain H_GAP at parent depth
  let wide_parents = branch("Top", [
    branch("左の非常に長い親ラベル一二", [leaf("L1"), leaf("L2")]),
    branch("右の非常に長い親ラベル三四", [leaf("R1"), leaf("R2")]),
  ])
  let wp_layout = @layout.layout_compact_tree(wide_parents)
  assert_layout_invariants(wp_layout, 7)
  // Inward-bulging contours: left branch grows right, right branch grows left
  let inward = branch("Root", [
    branch("L", [
      leaf("LL"),
      branch("LR", [
        leaf("内側左葉ノード一"),
        leaf("内側左葉ノード二"),
      ]),
    ]),
    branch("R", [
      branch("RL", [
        leaf("内側右葉ノード一"),
        leaf("内側右葉ノード二"),
      ]),
      leaf("RR"),
    ]),
  ])
  let inward_layout = @layout.layout_compact_tree(inward)
  assert_layout_invariants(inward_layout, 11)
}

///|
test "layout_compact_tree is deterministic and snapshot-stable" {
  let tree = branch("Root", [
    branch("左枝", [leaf("A"), leaf("B", note="詳細")]),
    leaf("右枝→○"),
  ])
  let first = @layout.layout_compact_tree(tree)
  let second = @layout.layout_compact_tree(tree)
  assert_eq(first, second)
  assert_layout_invariants(first, 5)
  debug_inspect(
    first,
    content=(
      #|{
      #|  width: 298,
      #|  height: 230,
      #|  boxes: [
      #|    {
      #|      id: 0,
      #|      label: "Root",
      #|      note: None,
      #|      x: 128,
      #|      y: 16,
      #|      width: 88,
      #|      height: 36,
      #|      depth: 0,
      #|    },
      #|    {
      #|      id: 1,
      #|      label: "左枝",
      #|      note: None,
      #|      x: 70,
      #|      y: 88,
      #|      width: 88,
      #|      height: 36,
      #|      depth: 1,
      #|    },
      #|    {
      #|      id: 2,
      #|      label: "A",
      #|      note: None,
      #|      x: 16,
      #|      y: 160,
      #|      width: 88,
      #|      height: 36,
      #|      depth: 2,
      #|    },
      #|    {
      #|      id: 3,
      #|      label: "B",
      #|      note: Some("詳細"),
      #|      x: 124,
      #|      y: 160,
      #|      width: 88,
      #|      height: 54,
      #|      depth: 2,
      #|    },
      #|    {
      #|      id: 4,
      #|      label: "右枝→○",
      #|      note: None,
      #|      x: 178,
      #|      y: 88,
      #|      width: 104,
      #|      height: 36,
      #|      depth: 1,
      #|    },
      #|  ],
      #|  connectors: [
      #|    { x1: 172, y1: 52, x2: 172, y2: 70 },
      #|    { x1: 114, y1: 70, x2: 230, y2: 70 },
      #|    { x1: 114, y1: 70, x2: 114, y2: 88 },
      #|    { x1: 230, y1: 70, x2: 230, y2: 88 },
      #|    { x1: 114, y1: 124, x2: 114, y2: 142 },
      #|    { x1: 60, y1: 142, x2: 168, y2: 142 },
      #|    { x1: 60, y1: 142, x2: 60, y2: 160 },
      #|    { x1: 168, y1: 142, x2: 168, y2: 160 },
      #|  ],
      #|}
    ),
  )
}
