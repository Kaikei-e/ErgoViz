///|
fn sv_ascii_lower_cu(cu : Int32) -> Int32 {
  if cu >= 0x41 && cu <= 0x5a {
    cu + 32
  } else {
    cu
  }
}

///|
fn sv_find_substr(haystack : String, needle : String, start : Int32) -> Int32 {
  let h_len = haystack.length()
  let n_len = needle.length()
  if n_len == 0 {
    return start
  }
  if start < 0 || n_len > h_len {
    return -1
  }
  let limit = h_len - n_len
  let mut i = start
  while i <= limit {
    let mut matched = true
    let mut j = 0
    while j < n_len {
      if haystack.code_unit_at(i + j) != needle.code_unit_at(j) {
        matched = false
        break
      }
      j += 1
    }
    if matched {
      return i
    }
    i += 1
  }
  -1
}

///|
fn sv_find_substr_ci(
  haystack : String,
  needle : String,
  start : Int32,
) -> Int32 {
  let h_len = haystack.length()
  let n_len = needle.length()
  if n_len == 0 {
    return start
  }
  if start < 0 || n_len > h_len {
    return -1
  }
  let limit = h_len - n_len
  let mut i = start
  while i <= limit {
    let mut matched = true
    let mut j = 0
    while j < n_len {
      let a = sv_ascii_lower_cu(haystack.code_unit_at(i + j).to_int())
      let b = sv_ascii_lower_cu(needle.code_unit_at(j).to_int())
      if a != b {
        matched = false
        break
      }
      j += 1
    }
    if matched {
      return i
    }
    i += 1
  }
  -1
}

///|
fn sv_contains(haystack : String, needle : String) -> Bool {
  sv_find_substr(haystack, needle, 0) >= 0
}

///|
fn sv_contains_ci(haystack : String, needle : String) -> Bool {
  sv_find_substr_ci(haystack, needle, 0) >= 0
}

///|
fn sv_count(haystack : String, needle : String) -> Int32 {
  let n_len = needle.length()
  if n_len == 0 {
    return 0
  }
  let mut count : Int32 = 0
  let mut pos : Int32 = 0
  while true {
    let found = sv_find_substr(haystack, needle, pos)
    if found < 0 {
      break
    }
    count += 1
    pos = found + n_len
  }
  count
}

///|
fn sv_slice(s : String, start : Int32, end : Int32) -> String {
  let buf = StringBuilder()
  let mut i = start
  while i < end {
    let cu = s.code_unit_at(i).to_int()
    if cu >= 0xd800 && cu <= 0xdbff && i + 1 < end {
      let lo = s.code_unit_at(i + 1).to_int()
      if lo >= 0xdc00 && lo <= 0xdfff {
        let cp = 0x10000 + ((cu - 0xd800) << 10) + (lo - 0xdc00)
        buf.write_char(cp.unsafe_to_char())
        i += 2
        continue
      }
    }
    buf.write_char(cu.unsafe_to_char())
    i += 1
  }
  buf.to_string()
}

///|
fn sv_extract_between(
  haystack : String,
  open_marker : String,
  close_marker : String,
) -> String? {
  let s = sv_find_substr(haystack, open_marker, 0)
  if s < 0 {
    return None
  }
  let content_start = s + open_marker.length()
  let e = sv_find_substr(haystack, close_marker, content_start)
  if e < 0 {
    return None
  }
  Some(sv_slice(haystack, content_start, e))
}

///|
fn sv_extract_body(html : String) -> String {
  let idx = sv_find_substr(html, "</head>", 0)
  if idx < 0 {
    return html
  }
  sv_slice(html, idx + 7, html.length())
}

///|
fn sv_is_tag_name_char(cu : Int32) -> Bool {
  (cu >= 0x41 && cu <= 0x5a) ||
  (cu >= 0x61 && cu <= 0x7a) ||
  (cu >= 0x30 && cu <= 0x39) ||
  cu == 0x2d
}

///|
fn sv_is_tag_delim(cu : Int32) -> Bool {
  cu == 0x20 ||
  cu == 0x09 ||
  cu == 0x0a ||
  cu == 0x0d ||
  cu == 0x3e ||
  cu == 0x2f
}

///|
fn sv_is_ws_cu(cu : Int32) -> Bool {
  cu == 0x20 || cu == 0x09 || cu == 0x0a || cu == 0x0d
}

///|
fn sv_find_tag_end(html : String, tag_start : Int32) -> Int32 {
  let len = html.length()
  let mut i = tag_start + 1
  let mut in_quote = false
  while i < len {
    let cu = html.code_unit_at(i).to_int()
    if cu == 0x22 {
      in_quote = !in_quote
    } else if !in_quote && cu == 0x3e {
      return i + 1
    }
    i += 1
  }
  -1
}

///|
fn sv_read_tag_name(html : String, name_start : Int32) -> String {
  let len = html.length()
  let mut i = name_start
  while i < len && sv_is_tag_name_char(html.code_unit_at(i).to_int()) {
    i += 1
  }
  sv_slice(html, name_start, i)
}

///|
/// Extracts the balanced HTML element beginning at `tag_start` (`<tag...>...`)
/// and returns `(element_html, end_pos)`.
fn sv_extract_balanced_element(
  html : String,
  tag_start : Int32,
) -> (String, Int32)? {
  let len = html.length()
  if tag_start < 0 ||
    tag_start >= len ||
    html.code_unit_at(tag_start).to_int() != 0x3c {
    return None
  }
  let tag_name = sv_read_tag_name(html, tag_start + 1)
  if tag_name.is_empty() {
    return None
  }
  let open_end = sv_find_tag_end(html, tag_start)
  if open_end < 0 {
    return None
  }
  // Self-closing tag
  if open_end >= 2 && html.code_unit_at(open_end - 2).to_int() == 0x2f {
    return Some((sv_slice(html, tag_start, open_end), open_end))
  }
  let name_len = tag_name.length()
  let mut depth : Int32 = 1
  let mut pos = open_end
  while pos < len {
    let lt = sv_find_substr(html, "<", pos)
    if lt < 0 {
      return None
    }
    if lt + 1 < len && html.code_unit_at(lt + 1).to_int() == 0x2f {
      // Closing tag </name>
      let close_name = sv_read_tag_name(html, lt + 2)
      let close_end = sv_find_tag_end(html, lt)
      if close_end < 0 {
        return None
      }
      if close_name == tag_name {
        depth -= 1
        if depth == 0 {
          return Some((sv_slice(html, tag_start, close_end), close_end))
        }
      }
      pos = close_end
    } else if lt + 1 + name_len <= len &&
      sv_read_tag_name(html, lt + 1) == tag_name &&
      (
        lt + 1 + name_len == len ||
        sv_is_tag_delim(html.code_unit_at(lt + 1 + name_len).to_int())
      ) {
      let next_end = sv_find_tag_end(html, lt)
      if next_end < 0 {
        return None
      }
      if !(next_end >= 2 && html.code_unit_at(next_end - 2).to_int() == 0x2f) {
        depth += 1
      }
      pos = next_end
    } else {
      let skip_end = sv_find_tag_end(html, lt)
      if skip_end < 0 {
        return None
      }
      pos = skip_end
    }
  }
  None
}

///|
/// Checks whether an HTML start tag's `class="..."` attribute contains the
/// exact whitespace-delimited CSS class token `token`.
fn sv_start_tag_has_class(start_tag : String, token : String) -> Bool {
  let class_attr = match sv_extract_between(start_tag, "class=\"", "\"") {
    Some(v) => v
    None => return false
  }
  let len = class_attr.length()
  let mut i : Int32 = 0
  while i < len {
    while i < len && sv_is_ws_cu(class_attr.code_unit_at(i).to_int()) {
      i += 1
    }
    let start = i
    while i < len && !sv_is_ws_cu(class_attr.code_unit_at(i).to_int()) {
      i += 1
    }
    if i > start && sv_slice(class_attr, start, i) == token {
      return true
    }
  }
  false
}

///|
/// Extracts all non-nested (topmost) HTML elements whose `class` attribute
/// includes any of the exact tokens in `tokens`.
fn sv_extract_top_elements_by_classes(
  html : String,
  tokens : Array[String],
) -> Array[String] {
  let out : Array[String] = []
  let len = html.length()
  let mut pos : Int32 = 0
  while pos < len {
    let lt = sv_find_substr(html, "<", pos)
    if lt < 0 {
      break
    }
    if lt + 1 >= len {
      break
    }
    let next_cu = html.code_unit_at(lt + 1).to_int()
    if next_cu == 0x2f || next_cu == 0x21 {
      let end = sv_find_tag_end(html, lt)
      if end < 0 {
        break
      }
      pos = end
      continue
    }
    let tag_end = sv_find_tag_end(html, lt)
    if tag_end < 0 {
      break
    }
    let start_tag = sv_slice(html, lt, tag_end)
    let mut matched = false
    for tok in tokens {
      if sv_start_tag_has_class(start_tag, tok) {
        matched = true
        break
      }
    }
    if matched {
      match sv_extract_balanced_element(html, lt) {
        Some((elem, elem_end)) => {
          out.push(elem)
          pos = elem_end
        }
        None => pos = tag_end
      }
    } else {
      pos = tag_end
    }
  }
  out
}

///|
fn sv_extract_first_element_by_class(html : String, token : String) -> String? {
  let items = sv_extract_top_elements_by_classes(html, [token])
  if items.is_empty() {
    None
  } else {
    Some(items[0])
  }
}

///|
fn sv_extract_elements_by_tag(
  html : String,
  tag_name : String,
) -> Array[String] {
  let out : Array[String] = []
  let len = html.length()
  let mut pos : Int32 = 0
  while pos < len {
    let lt = sv_find_substr(html, "<", pos)
    if lt < 0 || lt + 1 >= len {
      break
    }
    let tag_end = sv_find_tag_end(html, lt)
    if tag_end < 0 {
      break
    }
    if sv_read_tag_name(html, lt + 1) == tag_name {
      match sv_extract_balanced_element(html, lt) {
        Some((elem, elem_end)) => {
          out.push(elem)
          pos = elem_end
        }
        None => pos = tag_end
      }
    } else {
      pos = tag_end
    }
  }
  out
}

///|
fn sv_remove_first_substr(haystack : String, needle : String) -> String {
  let idx = sv_find_substr(haystack, needle, 0)
  if idx < 0 {
    return haystack
  }
  sv_slice(haystack, 0, idx) +
  sv_slice(haystack, idx + needle.length(), haystack.length())
}

///|
fn sv_extract_main(body : String) -> String? {
  sv_extract_first_element_by_class(body, "ev-main")
}

///|
fn sv_extract_header(body : String) -> String? {
  sv_extract_first_element_by_class(body, "ev-lineage")
}

///|
fn sv_collect_html_ids(body : String) -> Map[String, Bool] {
  let ids : Map[String, Bool] = Map([])
  let len = body.length()
  let mut i : Int32 = 0
  while i < len {
    if body.code_unit_at(i).to_int() != 0x3c {
      i += 1
      continue
    }
    i += 1
    let mut in_quote = false
    while i < len {
      let cu = body.code_unit_at(i).to_int()
      if cu == 0x22 {
        in_quote = !in_quote
        i += 1
        continue
      }
      if !in_quote && cu == 0x3e {
        i += 1
        break
      }
      if !in_quote &&
        cu == 0x20 &&
        i + 4 < len &&
        body.code_unit_at(i + 1).to_int() == 0x69 &&
        body.code_unit_at(i + 2).to_int() == 0x64 &&
        body.code_unit_at(i + 3).to_int() == 0x3d &&
        body.code_unit_at(i + 4).to_int() == 0x22 {
        let val_start = i + 5
        let mut val_end = val_start
        while val_end < len && body.code_unit_at(val_end).to_int() != 0x22 {
          val_end += 1
        }
        let id_val = sv_slice(body, val_start, val_end)
        if !id_val.is_empty() {
          ids[id_val] = true
        }
        i = val_end + 1
        continue
      }
      i += 1
    }
  }
  ids
}

///|
fn sv_find_unresolved_fragment_href(html : String) -> String? {
  let body = sv_extract_body(html)
  let ids = sv_collect_html_ids(body)
  let len = body.length()
  let mut pos : Int32 = 0
  while pos < len {
    let idx = sv_find_substr(body, "href=\"#", pos)
    if idx < 0 {
      break
    }
    let frag_start = idx + 7
    let mut frag_end = frag_start
    while frag_end < len && body.code_unit_at(frag_end).to_int() != 0x22 {
      frag_end += 1
    }
    let frag = sv_slice(body, frag_start, frag_end)
    if frag.is_empty() || !ids.contains(frag) {
      return Some(frag)
    }
    pos = frag_end + 1
  }
  None
}

///|
fn sv_find_duplicate_html_id(html : String) -> String? {
  let body = sv_extract_body(html)
  let len = body.length()
  let seen : Map[String, Bool] = Map([])
  let mut i : Int32 = 0
  while i < len {
    if body.code_unit_at(i).to_int() != 0x3c {
      i += 1
      continue
    }
    i += 1
    let mut in_quote = false
    while i < len {
      let cu = body.code_unit_at(i).to_int()
      if cu == 0x22 {
        in_quote = !in_quote
        i += 1
        continue
      }
      if !in_quote && cu == 0x3e {
        i += 1
        break
      }
      if !in_quote &&
        cu == 0x20 &&
        i + 4 < len &&
        body.code_unit_at(i + 1).to_int() == 0x69 &&
        body.code_unit_at(i + 2).to_int() == 0x64 &&
        body.code_unit_at(i + 3).to_int() == 0x3d &&
        body.code_unit_at(i + 4).to_int() == 0x22 {
        let val_start = i + 5
        let mut val_end = val_start
        while val_end < len && body.code_unit_at(val_end).to_int() != 0x22 {
          val_end += 1
        }
        let id_val = sv_slice(body, val_start, val_end)
        if id_val.is_empty() || seen.contains(id_val) {
          return Some(id_val)
        }
        seen[id_val] = true
        i = val_end + 1
        continue
      }
      i += 1
    }
  }
  None
}

///|
fn sv_jp_config_yaml() -> String {
  (
    #|preset: adr
    #|id_width: 4
    #|status_values:
    #|  - proposed
    #|  - accepted
    #|  - superseded
    #|  - withdrawn
    #|sections:
    #|  required:
    #|    - "コンテキスト"
    #|    - "決定"
    #|    - "根拠（調査結果・出典）"
    #|    - "検討した代替案"
    #|    - "影響とトレードオフ"
    #|    - "関連ADR"
    #|  level: 2
    #|  ordered: true
    #|
  )
}

///|
fn sv_jp_fixture_adr() -> String {
  (
    #|---
    #|title: 分散キャッシュの整合性制御プロトコルを採用する
    #|date: 2026-06-20
    #|status: proposed
    #|depends-on:
    #|  - "0001"
    #|  - "0002"
    #|  - "0003"
    #|  - "0004"
    #|  - "0005"
    #|  - "0006"
    #|  - "0007"
    #|  - "0008"
    #|---
    #|# ADR-0042: 分散キャッシュの整合性制御プロトコルを採用する
    #|
    #|## コンテキスト
    #|
    #|複数ノード間でキャッシュの古い読み取りを防ぐため、決定論的な失効と再同期の規約が必要になった。
    #|
    #|## 決定
    #|
    #|### 1. 読み取り経路の一貫性契約
    #|
    #|- すべてのキャッシュ参照は [[0001]] と [[0002]] の規約に従い `cache_epoch` を検証する。
    #|  - エポック不一致時は同期フォールバックを実行する。
    #|  - 検証結果は呼び出し元へ決定論的に返す。
    #|
    #|### 2. 失効通知の配信順序
    #|
    #|- 書き込みノードは失効イベントを単調増加の連番で配信する。
    #|  - 受信側は連番の欠落を検知したら再同期を要求する。
    #|
    #|### 3. 再同期タイムアウトの上限
    #|
    #|- 再同期処理の上限時間を明示的に固定する。
    #|  - タイムアウト超過時は読み取り専用モードへ遷移する。
    #|
    #|## 根拠（調査結果・出典）
    #|
    #|1. **内部コードの事実**：
    #|   - 読み取り経路のエントリ点は `core/a/b.go:10-20` に定義されている。
    #|   - 失効キューの初期化は `pkg/x.go:35` で行われ、`go test` 実行時は単一スレッドで動く。
    #|2. **外部仕様と計測**：
    #|   - 一貫性モデルの前提は [spec](https://example.com/spec) の規定に準拠する。
    #|
    #|## 検討した代替案
    #|
    #|1. **案 A を採用する案（棄却）**
    #|   - グローバルロックの競合が顕著になり、読み取り遅延が悪化する。
    #|2. **案 B（不採用）**
    #|   - 最終的整合性のみでは古い値の読み取りを防げない。
    #|3. **案 C の比較（2 案を比較し (b) を採用）**
    #|   - **(a) 旧案（旧草案・棄却）**：ブロードキャスト送信数がノード数の二乗で増加する。
    #|   - **(b) 新案（採用）**：エポック番号の軽量照合により通信量を線形に抑える。
    #|
    #|## 影響とトレードオフ
    #|
    #|- **得るもの**：
    #|  - 読み取り経路の一貫性が決定論的に保証される。
    #|  - 障害検知から再同期までの境界条件が明文化される。
    #|- **失うもの・書き換えコスト**：
    #|  - 既存のキャッシュクライアントにエポック検証フィールドを追加する必要がある。
    #|- **引き受けるリスクと後続への先送り**：
    #|  - マルチリージョン構成での遅延最適化は後続 ADR へ先送りする。
    #|- **今後の検証ゲート**：
    #|  - 3 ノード構成の負荷試験で p99 遅延が 15ms 未満であることを確認する。
    #|- **未確認事項**：
    #|  - 高負荷時の再同期レイテンシ分布。
    #|  - 障害復旧後のキャッシュウォームアップ時間。
    #|
    #|## 関連ADR
    #|
    #|- [[0001]]：読み取り経路の基本方針を前提とする。
    #|- [[0002]]・[[0003]]：失効プロトコルの基盤仕様を参照する。
    #|- [[0009]]（`ref`）：運用監視の参考実装。
    #|- 補足のみの行
    #|
  )
}

///|
fn sv_compile_jp(options : @ir.RenderOptions) -> String {
  match
    @compiler.compile_with_config(
      sv_jp_fixture_adr(),
      sv_jp_config_yaml(),
      options,
    ) {
    Ok(html) => html
    Err(diags) =>
      abort("unexpected compile error: " + @ir.diagnostics_to_json(diags))
  }
}

///|
test "structural viz section order and ids: continuous main renders sections in contract order with source-based ids" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)

  let header = match sv_extract_header(body) {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  assert_true(sv_contains(header, "ev-is-proposed"))
  assert_true(
    sv_contains(
      header, "<p class=\"ev-state\"><strong class=\"ev-state-word\">proposed</strong><span class=\"ev-state-note\">Not binding yet</span></p>",
    ),
  )
  assert_true(sv_contains(header, "<span class=\"ev-id\">ADR-0042</span>"))
  assert_true(
    sv_contains(header, "<time datetime=\"2026-06-20\">2026-06-20</time>"),
  )

  let index_nav = match sv_extract_first_element_by_class(body, "ev-index") {
    Some(n) => n
    None => fail("missing ev-index navigation")
  }
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main container")
  }
  let sections = sv_extract_top_elements_by_classes(main_html, ["ev-section"])
  assert_eq(sections.length(), 6)

  assert_true(sv_contains(sections[0], "ev-section-decision"))
  assert_true(sv_contains(sections[0], "id=\"ev-s2\""))
  assert_true(sv_contains(sections[1], "ev-section-alternatives"))
  assert_true(sv_contains(sections[1], "id=\"ev-s4\""))
  assert_true(sv_contains(sections[2], "ev-section-consequences"))
  assert_true(sv_contains(sections[2], "id=\"ev-s5\""))
  assert_true(sv_contains(sections[3], "ev-section-context"))
  assert_true(sv_contains(sections[3], "id=\"ev-s1\""))
  assert_true(sv_contains(sections[4], "ev-section-evidence"))
  assert_true(sv_contains(sections[4], "id=\"ev-s3\""))
  assert_true(sv_contains(sections[5], "ev-section-related"))
  assert_true(sv_contains(sections[5], "id=\"ev-s6\""))

  // Index follows rendered order and nests Decision's 3 clauses, never Consequences.
  let p_s2 = sv_find_substr(index_nav, "href=\"#ev-s2\"", 0)
  let p_s4 = sv_find_substr(index_nav, "href=\"#ev-s4\"", 0)
  let p_s5 = sv_find_substr(index_nav, "href=\"#ev-s5\"", 0)
  let p_s1 = sv_find_substr(index_nav, "href=\"#ev-s1\"", 0)
  let p_s3 = sv_find_substr(index_nav, "href=\"#ev-s3\"", 0)
  let p_s6 = sv_find_substr(index_nav, "href=\"#ev-s6\"", 0)
  assert_true(
    p_s2 >= 0 &&
    p_s2 < p_s4 &&
    p_s4 < p_s5 &&
    p_s5 < p_s1 &&
    p_s1 < p_s3 &&
    p_s3 < p_s6,
  )
  assert_eq(sv_count(index_nav, "<details class=\"ev-index-more\""), 1)
  assert_true(sv_contains(index_nav, "<summary>3 clauses</summary>"))
  assert_true(sv_contains(index_nav, "href=\"#ev-s2-h1\""))
  assert_true(sv_contains(index_nav, "href=\"#ev-s2-h2\""))
  assert_true(sv_contains(index_nav, "href=\"#ev-s2-h3\""))
}

///|
test "structural viz clause list: Decision renders ordered ev-clauses before H3 headings with split ordinals" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main container")
  }
  let decision = match
    sv_extract_first_element_by_class(main_html, "ev-section-decision") {
    Some(d) => d
    None => fail("missing ev-section-decision")
  }
  let clauses_el = match
    sv_extract_first_element_by_class(decision, "ev-clauses") {
    Some(c) => c
    None => fail("missing ev-clauses in Decision")
  }
  assert_false(sv_contains(clauses_el, "ev-clauses-plain"))
  let items = sv_extract_top_elements_by_classes(clauses_el, ["ev-clause"])
  assert_eq(items.length(), 3)

  assert_true(sv_contains(items[0], "href=\"#ev-s2-h1\""))
  assert_true(sv_contains(items[0], "<span class=\"ev-no\">1.</span>"))
  assert_true(
    sv_contains(items[0], "<span>読み取り経路の一貫性契約</span>"),
  )
  assert_true(sv_contains(items[1], "href=\"#ev-s2-h2\""))
  assert_true(sv_contains(items[1], "<span class=\"ev-no\">2.</span>"))
  assert_true(sv_contains(items[1], "<span>失効通知の配信順序</span>"))
  assert_true(sv_contains(items[2], "href=\"#ev-s2-h3\""))
  assert_true(sv_contains(items[2], "<span class=\"ev-no\">3.</span>"))
  assert_true(
    sv_contains(items[2], "<span>再同期タイムアウトの上限</span>"),
  )

  let clauses_pos = sv_find_substr(decision, "class=\"ev-clauses\"", 0)
  let h1_pos = sv_find_substr(decision, "id=\"ev-s2-h1\"", 0)
  assert_true(clauses_pos >= 0 && h1_pos > clauses_pos)
  assert_true(
    sv_contains(
      decision, "<h3 class=\"ev-heading ev-h3\" id=\"ev-s2-h1\"><span class=\"ev-no\">1.</span> 読み取り経路の一貫性契約</h3>",
    ),
  )
  assert_true(
    sv_contains(
      decision, "<h3 class=\"ev-heading ev-h3\" id=\"ev-s2-h2\"><span class=\"ev-no\">2.</span> 失効通知の配信順序</h3>",
    ),
  )
  assert_true(
    sv_contains(
      decision, "<h3 class=\"ev-heading ev-h3\" id=\"ev-s2-h3\"><span class=\"ev-no\">3.</span> 再同期タイムアウトの上限</h3>",
    ),
  )
}

///|
test "structural viz options: Alternatives renders explicit verdicts, nested sub-options, and reason-prefix verdicts" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main container")
  }
  let alt = match
    sv_extract_first_element_by_class(main_html, "ev-section-alternatives") {
    Some(p) => p
    None => fail("missing ev-section-alternatives")
  }
  assert_false(sv_contains(alt, "ev-options-summary"))
  assert_false(sv_contains(alt, "ev-option-no"))

  let sub_el = match sv_extract_first_element_by_class(alt, "ev-options-sub") {
    Some(s) => s
    None => fail("missing ev-options-sub container")
  }
  let top_only = sv_remove_first_substr(alt, sub_el)
  let top_options = sv_extract_top_elements_by_classes(alt, ["ev-option"])
  assert_eq(top_options.length(), 3)
  assert_eq(
    sv_extract_top_elements_by_classes(top_only, ["ev-option"]).length(),
    3,
  )

  let sub_items = sv_extract_top_elements_by_classes(sub_el, ["ev-option"])
  assert_eq(sub_items.length(), 2)

  assert_eq(sv_count(top_only, "ev-option-rejected"), 2)
  assert_eq(sv_count(top_only, "ev-option-adopted"), 0)
  assert_eq(sv_count(top_only, "ev-option-plain"), 1)
  assert_eq(sv_count(sub_el, "ev-option-rejected"), 1)
  assert_eq(sv_count(sub_el, "ev-option-adopted"), 1)
  assert_true(sv_contains(sub_el, "\u{2715}"))
  assert_true(sv_contains(sub_el, "\u{2713}"))

  // Option 1 displays stripped title without （棄却）.
  assert_true(sv_contains(top_options[0], "案 A を採用する案"))
  assert_false(sv_contains(top_options[0], "（棄却）"))

  // Option 3 has no outer verdict badge.
  let opt3_own = sv_remove_first_substr(top_options[2], sub_el)
  assert_true(
    sv_contains(
      opt3_own, "案 C の比較（2 案を比較し (b) を採用）",
    ),
  )
  assert_false(sv_contains(opt3_own, "ev-verdict"))

  // Reason-prefix verdict: verdict word + delimiter at start of rest sets verdict and keeps rest unchanged.
  let reason_prefix_adr =
    #|---
    #|title: Reason-prefix verdict recognition
    #|date: 2026-06-20
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed.
    #|## Context
    #|Evaluating options.
    #|## Decision
    #|Adopt option E.
    #|## Alternatives
    #|- **案 D**：却下。スループットが要件を満たさない。
    #|- **案 E**：採用。決定論的である。
    #|- **Option F**: Rejected. Too complex to maintain.
    #|## Consequences
    #|Documented tradeoffs.
  let rp_html = match
    @compiler.compile(reason_prefix_adr, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let rp_body = sv_extract_body(rp_html)
  let rp_alt = match
    sv_extract_first_element_by_class(rp_body, "ev-section-alternatives") {
    Some(s) => s
    None => fail("missing ev-section-alternatives")
  }
  let rp_opts = sv_extract_top_elements_by_classes(rp_alt, ["ev-option"])
  assert_eq(rp_opts.length(), 3)
  assert_true(sv_contains(rp_opts[0], "ev-option-rejected"))
  assert_true(
    sv_contains(
      rp_opts[0],
      "却下。スループットが要件を満たさない。",
    ),
  )
  assert_true(sv_contains(rp_opts[1], "ev-option-adopted"))
  assert_true(sv_contains(rp_opts[1], "採用。決定論的である。"))
  assert_true(sv_contains(rp_opts[2], "ev-option-rejected"))
  assert_true(sv_contains(rp_opts[2], "Rejected. Too complex to maintain."))
}

///|
test "structural viz ledger: Consequences renders bold-lead slots into ev-ledger entries without quadrant grid" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main container")
  }
  let consequences = match
    sv_extract_first_element_by_class(main_html, "ev-section-consequences") {
    Some(c) => c
    None => fail("missing ev-section-consequences")
  }
  assert_false(sv_contains(consequences, "ev-quad-grid"))

  let ledger = match
    sv_extract_first_element_by_class(consequences, "ev-ledger") {
    Some(l) => l
    None => fail("missing ev-ledger in Consequences")
  }
  assert_false(sv_contains(ledger, "ev-lead-list"))
  let entries = sv_extract_top_elements_by_classes(ledger, ["ev-entry"])
  assert_eq(entries.length(), 5)

  assert_true(sv_contains(entries[0], "ev-entry-gain"))
  assert_true(sv_contains(entries[0], "id=\"ev-s5-b1-i1\""))
  assert_true(sv_contains(entries[0], "得るもの"))
  assert_true(
    sv_contains(
      entries[0],
      "読み取り経路の一貫性が決定論的に保証される。",
    ),
  )
  assert_true(
    sv_contains(
      entries[0],
      "障害検知から再同期までの境界条件が明文化される。",
    ),
  )

  assert_true(sv_contains(entries[1], "ev-entry-loss"))
  assert_true(sv_contains(entries[1], "id=\"ev-s5-b1-i2\""))
  assert_true(sv_contains(entries[1], "失うもの・書き換えコスト"))
  assert_true(
    sv_contains(
      entries[1],
      "既存のキャッシュクライアントにエポック検証フィールドを追加する必要がある。",
    ),
  )

  assert_true(sv_contains(entries[2], "ev-entry-risk"))
  assert_true(sv_contains(entries[2], "id=\"ev-s5-b1-i3\""))
  assert_true(
    sv_contains(entries[2], "引き受けるリスクと後続への先送り"),
  )
  assert_true(
    sv_contains(
      entries[2],
      "マルチリージョン構成での遅延最適化は後続 ADR へ先送りする。",
    ),
  )

  assert_true(sv_contains(entries[3], "ev-entry-revisit"))
  assert_true(sv_contains(entries[3], "id=\"ev-s5-b1-i4\""))
  assert_true(sv_contains(entries[3], "今後の検証ゲート"))
  assert_true(
    sv_contains(
      entries[3],
      "3 ノード構成の負荷試験で p99 遅延が 15ms 未満であることを確認する。",
    ),
  )

  assert_true(sv_contains(entries[4], "ev-entry-unknown"))
  assert_true(sv_contains(entries[4], "id=\"ev-s5-b1-i5\""))
  assert_true(sv_contains(entries[4], "未確認事項"))
  assert_true(
    sv_contains(entries[4], "高負荷時の再同期レイテンシ分布。"),
  )
  assert_true(
    sv_contains(
      entries[4],
      "障害復旧後のキャッシュウォームアップ時間。",
    ),
  )
}

///|
test "structural viz header unknowns: ev-out surfaces unknowns count, revisit item, and anchored links" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let header = match sv_extract_header(body) {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  let out_col = match sv_extract_first_element_by_class(header, "ev-out") {
    Some(o) => o
    None => fail("missing ev-out column in header")
  }

  let rev = match
    sv_extract_first_element_by_class(out_col, "ev-open-revisit") {
    Some(r) => r
    None => fail("missing ev-open-revisit")
  }
  assert_true(sv_contains(rev, "Revisit if"))
  assert_true(
    sv_contains(
      rev, "3 ノード構成の負荷試験で p99 遅延が 15ms 未満であることを確認する。",
    ),
  )
  assert_true(sv_contains(rev, "href=\"#ev-s5-b1-i4\""))

  let unk = match
    sv_extract_first_element_by_class(out_col, "ev-open-unknowns") {
    Some(u) => u
    None => fail("missing ev-open-unknowns")
  }
  assert_false(sv_contains(unk, "ev-open-none"))
  assert_true(sv_contains(unk, "<span class=\"ev-open-count\">2</span>"))
  assert_true(
    sv_contains(unk, "高負荷時の再同期レイテンシ分布。"),
  )
  assert_true(
    sv_contains(
      unk, "障害復旧後のキャッシュウォームアップ時間。",
    ),
  )
  assert_eq(sv_count(unk, "href=\"#ev-s5-b1-i5\""), 2)

  // Both anchor targets exist in main.
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main")
  }
  assert_eq(sv_count(main_html, "id=\"ev-s5-b1-i4\""), 1)
  assert_eq(sv_count(main_html, "id=\"ev-s5-b1-i5\""), 1)
}

///|
test "structural viz related table: Related renders depends-on and mentioned rows and preserves leftover item" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main container")
  }
  let related = match
    sv_extract_first_element_by_class(main_html, "ev-section-related") {
    Some(r) => r
    None => fail("missing ev-section-related")
  }
  let ref_table = match
    sv_extract_first_element_by_class(related, "ev-ref-table") {
    Some(t) => t
    None => fail("missing ev-ref-table")
  }
  let tbody = match sv_extract_between(ref_table, "<tbody>", "</tbody>") {
    Some(tb) => tb
    None => fail("missing tbody in ev-ref-table")
  }
  let rows = sv_extract_elements_by_tag(tbody, "tr")
  assert_eq(rows.length(), 9)

  assert_true(sv_contains(rows[0], "id=\"ev-ref-0001\""))
  assert_true(sv_contains(rows[0], "<th scope=\"row\">0001</th>"))
  assert_true(sv_contains(rows[0], "<td>depends-on</td>"))
  assert_true(
    sv_contains(
      rows[0],
      "読み取り経路の基本方針を前提とする。",
    ),
  )

  assert_true(sv_contains(rows[1], "id=\"ev-ref-0002\""))
  assert_true(sv_contains(rows[1], "<td>depends-on</td>"))
  assert_true(sv_contains(rows[2], "id=\"ev-ref-0003\""))
  assert_true(sv_contains(rows[2], "<td>depends-on</td>"))
  assert_true(sv_contains(rows[7], "id=\"ev-ref-0008\""))
  assert_true(sv_contains(rows[7], "<td>depends-on</td>"))

  assert_true(sv_contains(rows[8], "id=\"ev-ref-0009\""))
  assert_true(sv_contains(rows[8], "<th scope=\"row\">0009</th>"))
  assert_true(sv_contains(rows[8], "<td>mentioned</td>"))
  assert_true(sv_contains(rows[8], "(ref) 運用監視の参考実装。"))

  // Non-matching item is excluded from the table and rendered in a list after it.
  assert_false(sv_contains(ref_table, "補足のみの行"))
  let table_start = sv_find_substr(related, ref_table, 0)
  assert_true(table_start >= 0)
  let after_table = sv_slice(
    related,
    table_start + ref_table.length(),
    related.length(),
  )
  assert_true(sv_contains(after_table, "<ul"))
  assert_true(sv_contains(after_table, "<li>補足のみの行</li>"))

  // In-text [[0001]] renders as a bracketless link to #ev-ref-0001.
  assert_true(
    sv_contains(
      main_html, "<a class=\"ev-adr-ref\" href=\"#ev-ref-0001\">0001</a>",
    ),
  )
  assert_false(sv_contains(main_html, "[[0001]]"))
}

///|
test "structural viz header: 7+ depends-on refs collapse into ev-meta-more details" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let header = match sv_extract_header(body) {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  let in_col = match sv_extract_first_element_by_class(header, "ev-in") {
    Some(c) => c
    None => fail("missing ev-in column in header")
  }
  assert_true(sv_contains(in_col, "ev-edge-depends"))
  assert_true(sv_contains(in_col, "<details class=\"ev-meta-more\">"))
  let meta_more = match
    sv_extract_first_element_by_class(in_col, "ev-meta-more") {
    Some(d) => d
    None => fail("missing ev-meta-more details element")
  }
  assert_true(
    sv_contains(
      meta_more, "<summary class=\"ev-edge-label\">Depends on (8)</summary>",
    ),
  )
  assert_true(
    sv_contains(
      meta_more, "<a class=\"ev-edge-id\" href=\"#ev-ref-0001\">0001</a>",
    ),
  )
  assert_true(
    sv_contains(
      meta_more, "<a class=\"ev-edge-id\" href=\"#ev-ref-0008\">0008</a>",
    ),
  )
  assert_false(sv_contains(meta_more, "[[0001]]"))

  let expanded = sv_compile_jp({ expand_all: true, })
  let expanded_body = sv_extract_body(expanded)
  let expanded_header = match sv_extract_header(expanded_body) {
    Some(h) => h
    None => fail("missing ev-lineage header in expanded output")
  }
  assert_true(
    sv_contains(expanded_header, "<details class=\"ev-meta-more\" open>"),
  )
  let expanded_index = match
    sv_extract_first_element_by_class(expanded_body, "ev-index") {
    Some(n) => n
    None => fail("missing ev-index in expanded output")
  }
  assert_true(
    sv_contains(expanded_index, "<details class=\"ev-index-more\" open>"),
  )
}

///|
test "structural viz completeness: every authored sentence appears once in main and all links resolve" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main container")
  }

  let single_markers : Array[String] = [
    "複数ノード間でキャッシュの古い読み取りを防ぐため、決定論的な失効と再同期の規約が必要になった。",
    "すべてのキャッシュ参照は", "を検証する。", "エポック不一致時は同期フォールバックを実行する。",
    "検証結果は呼び出し元へ決定論的に返す。", "書き込みノードは失効イベントを単調増加の連番で配信する。",
    "受信側は連番の欠落を検知したら再同期を要求する。", "再同期処理の上限時間を明示的に固定する。",
    "タイムアウト超過時は読み取り専用モードへ遷移する。",
    "内部コードの事実", "読み取り経路のエントリ点は", "に定義されている。",
    "失効キューの初期化は", "実行時は単一スレッドで動く。",
    "外部仕様と計測", "一貫性モデルの前提は", "の規定に準拠する。",
    "案 A を採用する案", "グローバルロックの競合が顕著になり、読み取り遅延が悪化する。",
    "案 B", "最終的整合性のみでは古い値の読み取りを防げない。",
    "案 C の比較（2 案を比較し (b) を採用）", "ブロードキャスト送信数がノード数の二乗で増加する。",
    "エポック番号の軽量照合により通信量を線形に抑える。",
    "読み取り経路の一貫性が決定論的に保証される。", "障害検知から再同期までの境界条件が明文化される。",
    "既存のキャッシュクライアントにエポック検証フィールドを追加する必要がある。",
    "マルチリージョン構成での遅延最適化は後続 ADR へ先送りする。",
    "3 ノード構成の負荷試験で p99 遅延が 15ms 未満であることを確認する。",
    "高負荷時の再同期レイテンシ分布。", "障害復旧後のキャッシュウォームアップ時間。",
    "読み取り経路の基本方針を前提とする。", "運用監視の参考実装。",
    "補足のみの行",
  ]
  for marker in single_markers {
    assert_eq(sv_count(main_html, marker), 1)
  }
  // Shared description for [[0002]]・[[0003]] populates both rows 0002 and 0003 in ev-ref-table.
  assert_eq(
    sv_count(
      main_html, "失効プロトコルの基盤仕様を参照する。",
    ),
    2,
  )

  assert_eq(sv_find_duplicate_html_id(html), None)
  assert_eq(sv_find_unresolved_fragment_href(html), None)
}

///|
test "structural viz invariants: Zero-JS, single style CSP, determinism, and no inputs hold" {
  let html1 = sv_compile_jp(@ir.RenderOptions::default())
  let html2 = sv_compile_jp(@ir.RenderOptions::default())

  assert_eq(html1, html2)
  assert_false(sv_contains_ci(html1, "style=\""))
  assert_false(sv_contains_ci(html1, "<script"))
  assert_false(sv_contains_ci(html1, "<form"))
  assert_false(sv_contains_ci(html1, "<details name="))
  assert_false(sv_contains_ci(html1, "<foreignobject"))
  assert_false(sv_contains_ci(html1, "<use"))
  assert_false(sv_contains_ci(html1, "xlink:href"))
  assert_false(sv_contains_ci(html1, "<input"))
  assert_false(sv_contains_ci(html1, "<label"))
  assert_eq(sv_count(html1, "<style>"), 1)
  assert_eq(sv_count(html1, "</style>"), 1)
  assert_eq(sv_find_duplicate_html_id(html1), None)
  assert_eq(sv_find_unresolved_fragment_href(html1), None)

  assert_true(
    sv_contains(
      html1, "<head><meta http-equiv=\"Content-Security-Policy\" content=\"",
    ),
  )
  let csp = match
    sv_extract_between(
      html1, "<meta http-equiv=\"Content-Security-Policy\" content=\"", "\">",
    ) {
    Some(v) => v
    None => fail("missing CSP meta tag")
  }
  let css = match sv_extract_between(html1, "<style>", "</style>") {
    Some(v) => v
    None => fail("missing style block")
  }
  let expected_hash = @crypto.sha256_utf8_base64(css)
  assert_true(sv_contains(csp, "style-src-elem 'sha256-" + expected_hash + "'"))
}

///|
test "structural viz promoted alternatives: Decision H3 検討した代替案 becomes its own Alternatives section outside clause list" {
  let cfg =
    #|preset: adr
    #|id_width: 4
    #|status_values: [proposed, accepted]
    #|sections:
    #|  required:
    #|    - "コンテキスト"
    #|    - "決定"
    #|    - "影響とトレードオフ"
    #|  level: 2
    #|  ordered: true
  let src =
    #|---
    #|title: 決定節内の代替案見出しを独立節へ昇格する
    #|date: 2026-06-20
    #|status: accepted
    #|---
    #|## コンテキスト
    #|背景説明。
    #|
    #|## 決定
    #|決定の要旨。
    #|
    #|### 1. 基本方針
    #|- 方針の詳細。
    #|
    #|### 2. 運用規約
    #|- 規約の詳細。
    #|
    #|### 検討した代替案
    #|1. **案 X（棄却）**
    #|   - 性能が不足する。
    #|2. **案 Y（採用）**
    #|   - 要件を満たす。
    #|
    #|### 3. 移行計画
    #|- 段階的に切り替える。
    #|
    #|## 影響とトレードオフ
    #|- **得るもの**：一貫した運用。
  let html = match
    @compiler.compile_with_config(src, cfg, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let body = sv_extract_body(html)
  let main_html = match sv_extract_main(body) {
    Some(m) => m
    None => fail("missing ev-main container")
  }

  let decision = match
    sv_extract_first_element_by_class(main_html, "ev-section-decision") {
    Some(d) => d
    None => fail("missing ev-section-decision")
  }
  assert_true(
    sv_contains(
      decision, "<p class=\"ev-paragraph ev-lede\">決定の要旨。</p>",
    ),
  )
  let clauses = match
    sv_extract_first_element_by_class(decision, "ev-clauses") {
    Some(c) => c
    None => fail("missing ev-clauses in Decision")
  }
  assert_eq(
    sv_extract_top_elements_by_classes(clauses, ["ev-clause"]).length(),
    3,
  )
  assert_true(sv_contains(clauses, "基本方針"))
  assert_true(sv_contains(clauses, "運用規約"))
  assert_true(sv_contains(clauses, "移行計画"))
  assert_false(sv_contains(clauses, "検討した代替案"))
  assert_false(sv_contains(decision, "案 X"))
  assert_false(sv_contains(decision, "案 Y"))

  let alt = match
    sv_extract_first_element_by_class(main_html, "ev-section-alternatives") {
    Some(a) => a
    None => fail("missing promoted ev-section-alternatives")
  }
  assert_true(
    sv_contains(
      alt, "<h2 class=\"ev-section-title\" id=\"ev-s2-h3\">検討した代替案</h2>",
    ),
  )
  assert_true(sv_contains(alt, "ev-options"))
  assert_true(sv_contains(alt, "ev-option-rejected"))
  assert_true(sv_contains(alt, "案 X"))
  assert_true(sv_contains(alt, "ev-option-adopted"))
  assert_true(sv_contains(alt, "案 Y"))

  let index_nav = match sv_extract_first_element_by_class(body, "ev-index") {
    Some(n) => n
    None => fail("missing ev-index")
  }
  assert_true(sv_contains(index_nav, "href=\"#ev-s2-h3\""))
  assert_true(sv_contains(index_nav, "<summary>3 clauses</summary>"))
  assert_eq(sv_find_duplicate_html_id(html), None)
  assert_eq(sv_find_unresolved_fragment_href(html), None)
}
