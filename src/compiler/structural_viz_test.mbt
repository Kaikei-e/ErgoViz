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
fn sv_extract_panel(body : String, panel_num : Int32) -> String? {
  sv_extract_first_element_by_id(body, "ev-panel-" + panel_num.to_string())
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
fn sv_extract_first_element_by_id(html : String, id_val : String) -> String? {
  let needle = "id=\"" + id_val + "\""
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
    let start_tag = sv_slice(html, lt, tag_end)
    if sv_contains(start_tag, needle) {
      match sv_extract_balanced_element(html, lt) {
        Some((elem, _)) => return Some(elem)
        None => return None
      }
    }
    pos = tag_end
  }
  None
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
fn sv_starts_with(s : String, prefix : String) -> Bool {
  if prefix.length() > s.length() {
    return false
  }
  sv_find_substr(s, prefix, 0) == 0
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
test "structural viz slots: outside-colon and bounded-prefix leads populate 4-quadrant board and Overview unknowns" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)

  assert_false(sv_contains(body, "No explicit unknowns recorded."))

  let overview = match sv_extract_panel(body, 1) {
    Some(p) => p
    None => fail("missing Overview panel (ev-panel-1)")
  }
  let unknowns_card = match
    sv_extract_first_element_by_class(overview, "ev-unknowns-card") {
    Some(c) => c
    None => fail("missing high-salience Unknowns card in Overview")
  }
  assert_true(sv_contains(unknowns_card, "ev-unknowns-active"))
  assert_true(
    sv_contains(
      unknowns_card, "高負荷時の再同期レイテンシ分布。",
    ),
  )
  assert_true(
    sv_contains(
      unknowns_card, "障害復旧後のキャッシュウォームアップ時間。",
    ),
  )

  let tradeoffs = match sv_extract_panel(body, 3) {
    Some(p) => p
    None => fail("missing Tradeoffs & Unknowns panel (ev-panel-3)")
  }
  assert_true(sv_contains(tradeoffs, "class=\"ev-quad-grid\""))
  let quad_gains = match
    sv_extract_first_element_by_class(tradeoffs, "ev-quad-gains") {
    Some(q) => q
    None => fail("missing ev-quad-gains")
  }
  assert_true(
    sv_contains(
      quad_gains, "読み取り経路の一貫性が決定論的に保証される。",
    ),
  )
  assert_true(
    sv_contains(
      quad_gains, "障害検知から再同期までの境界条件が明文化される。",
    ),
  )
  let quad_losses = match
    sv_extract_first_element_by_class(tradeoffs, "ev-quad-losses") {
    Some(q) => q
    None => fail("missing ev-quad-losses")
  }
  assert_true(
    sv_contains(
      quad_losses, "既存のキャッシュクライアントにエポック検証フィールドを追加する必要がある。",
    ),
  )
  let quad_risks = match
    sv_extract_first_element_by_class(tradeoffs, "ev-quad-risks") {
    Some(q) => q
    None => fail("missing ev-quad-risks")
  }
  assert_true(
    sv_contains(
      quad_risks, "マルチリージョン構成での遅延最適化は後続 ADR へ先送りする。",
    ),
  )
  let quad_unknowns = match
    sv_extract_first_element_by_class(tradeoffs, "ev-quad-unknowns") {
    Some(q) => q
    None => fail("missing ev-quad-unknowns")
  }
  assert_true(
    sv_contains(
      quad_unknowns, "高負荷時の再同期レイテンシ分布。",
    ),
  )
  assert_true(
    sv_contains(
      quad_unknowns, "障害復旧後のキャッシュウォームアップ時間。",
    ),
  )
  assert_true(
    sv_contains(
      quad_unknowns, "3 ノード構成の負荷試験で p99 遅延が 15ms 未満であることを確認する。",
    ),
  )
}

///|
test "structural viz KPI strip: Overview renders section-scoped KPI tiles and Zero-JS lens labels" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let overview = match sv_extract_panel(body, 1) {
    Some(p) => p
    None => fail("missing Overview panel (ev-panel-1)")
  }
  assert_true(sv_contains(overview, "class=\"ev-kpis\""))
  let kpis = match sv_extract_first_element_by_class(overview, "ev-kpis") {
    Some(k) => k
    None => fail("missing ev-kpis container")
  }

  let dec_tile = match
    sv_extract_first_element_by_class(kpis, "ev-kpi-decisions") {
    Some(t) => t
    None => fail("missing ev-kpi-decisions tile")
  }
  assert_true(sv_contains(dec_tile, "href=\"#ev-dmap\""))
  assert_true(sv_contains(dec_tile, ">3<"))

  let opt_tile = match
    sv_extract_first_element_by_class(kpis, "ev-kpi-options") {
    Some(t) => t
    None => fail("missing ev-kpi-options tile")
  }
  assert_true(sv_starts_with(opt_tile, "<label"))
  assert_true(sv_contains(opt_tile, "for=\"ev-lens-2\""))
  assert_true(sv_contains(opt_tile, ">3<"))
  assert_true(sv_contains(opt_tile, "2 rejected · 0 adopted"))

  let tr_tile = match
    sv_extract_first_element_by_class(kpis, "ev-kpi-tradeoffs") {
    Some(t) => t
    None => fail("missing ev-kpi-tradeoffs tile")
  }
  assert_true(sv_starts_with(tr_tile, "<label"))
  assert_true(sv_contains(tr_tile, "for=\"ev-lens-3\""))

  let unk_tile = match
    sv_extract_first_element_by_class(kpis, "ev-kpi-unknowns") {
    Some(t) => t
    None => fail("missing ev-kpi-unknowns tile")
  }
  assert_true(sv_contains(unk_tile, "ev-kpi-alert"))

  let ev_tile = match
    sv_extract_first_element_by_class(kpis, "ev-kpi-evidence") {
    Some(t) => t
    None => fail("missing ev-kpi-evidence tile")
  }
  assert_true(sv_starts_with(ev_tile, "<label"))
  assert_true(sv_contains(ev_tile, "for=\"ev-lens-4\""))
  assert_true(sv_contains(ev_tile, "2 code refs · 1 links"))

  let rel_tile = match
    sv_extract_first_element_by_class(kpis, "ev-kpi-related") {
    Some(t) => t
    None => fail("missing ev-kpi-related tile")
  }
  assert_true(sv_starts_with(rel_tile, "<label"))
  assert_true(sv_contains(rel_tile, "for=\"ev-lens-5\""))
}

///|
test "structural viz decision map: Overview renders 3-item decision map with anchor links and ref chips" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let overview = match sv_extract_panel(body, 1) {
    Some(p) => p
    None => fail("missing Overview panel (ev-panel-1)")
  }
  let dmap = match sv_extract_first_element_by_id(overview, "ev-dmap") {
    Some(d) => d
    None => fail("missing id=\"ev-dmap\" in Overview")
  }
  assert_eq(sv_count(dmap, "class=\"ev-dmap-item\""), 3)
  let items = sv_extract_top_elements_by_classes(dmap, ["ev-dmap-item"])
  assert_eq(items.length(), 3)

  assert_true(sv_contains(items[0], "href=\"#ev-s2-h1\""))
  assert_true(sv_contains(items[1], "href=\"#ev-s2-h2\""))
  assert_true(sv_contains(items[2], "href=\"#ev-s2-h3\""))

  // Target anchor IDs exist in the Overview panel.
  assert_eq(sv_count(overview, "id=\"ev-s2-h1\""), 1)
  assert_eq(sv_count(overview, "id=\"ev-s2-h2\""), 1)
  assert_eq(sv_count(overview, "id=\"ev-s2-h3\""), 1)

  // Card 1 surfaces [[0001]] and [[0002]] reference chips.
  let chips = sv_extract_top_elements_by_classes(items[0], ["ev-dmap-ref"])
  assert_eq(chips.length(), 2)
  assert_true(sv_contains(chips[0], "[[0001]]"))
  assert_true(sv_contains(chips[1], "[[0002]]"))
}

///|
test "structural viz option cards: Alternatives renders option summary, nested sub-options, and explicit verdict badges" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let alt = match sv_extract_panel(body, 2) {
    Some(p) => p
    None => fail("missing Alternatives panel (ev-panel-2)")
  }
  assert_true(
    sv_contains(
      alt, "<p class=\"ev-options-summary\">3 options · 2 rejected · 0 adopted</p>",
    ),
  )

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

  let sub_items = sv_extract_top_elements_by_classes(sub_el, [
    "ev-option", "ev-option-sub",
  ])
  assert_eq(sub_items.length(), 2)

  // Top-level verdict counts: 2 rejected, 0 adopted.
  assert_eq(sv_count(top_only, "ev-verdict-rejected"), 2)
  assert_eq(sv_count(top_only, "ev-verdict-adopted"), 0)

  // Sub-option verdict counts: 1 rejected, 1 adopted.
  assert_eq(sv_count(sub_el, "ev-verdict-rejected"), 1)
  assert_eq(sv_count(sub_el, "ev-verdict-adopted"), 1)

  // Option 1 displays stripped title without （棄却）.
  assert_true(sv_contains(top_options[0], "案 A を採用する案"))
  assert_false(sv_contains(top_options[0], "（棄却）"))

  // Option 3 has no top-level verdict badge.
  let opt3_own = sv_remove_first_substr(top_options[2], sub_el)
  assert_true(
    sv_contains(
      opt3_own, "案 C の比較（2 案を比較し (b) を採用）",
    ),
  )
  assert_false(sv_contains(opt3_own, "ev-verdict-rejected"))
  assert_false(sv_contains(opt3_own, "ev-verdict-adopted"))
}

///|
test "structural viz evidence index: Evidence renders index table linking ordered bold-lead anchors" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let evidence = match sv_extract_panel(body, 4) {
    Some(p) => p
    None => fail("missing Evidence & Context panel (ev-panel-4)")
  }
  assert_true(sv_contains(evidence, "<table class=\"ev-evidence-index\">"))
  let table = match
    sv_extract_first_element_by_class(evidence, "ev-evidence-index") {
    Some(t) => t
    None => fail("missing ev-evidence-index table")
  }
  let captions = sv_extract_elements_by_tag(table, "caption")
  assert_eq(captions.length(), 1)
  assert_true(sv_contains(captions[0], "Evidence index"))

  let tbody = match sv_extract_between(table, "<tbody>", "</tbody>") {
    Some(tb) => tb
    None => fail("missing tbody in ev-evidence-index")
  }
  let rows = sv_extract_elements_by_tag(tbody, "tr")
  assert_eq(rows.length(), 2)
  assert_true(sv_contains(rows[0], "href=\"#ev-s3-b1-i1\""))
  assert_true(sv_contains(rows[1], "href=\"#ev-s3-b1-i2\""))
  assert_eq(sv_count(evidence, "id=\"ev-s3-b1-i1\""), 1)
  assert_eq(sv_count(evidence, "id=\"ev-s3-b1-i2\""), 1)
}

///|
test "structural viz related table: Related renders edge-classified ref table and preserves trailing list items" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let panel5 = match sv_extract_panel(body, 5) {
    Some(p) => p
    None => fail("missing Graph & Full Text panel (ev-panel-5)")
  }
  let archive_idx = sv_find_substr(panel5, "<section class=\"ev-sections\"", 0)
  assert_true(archive_idx >= 0)
  let before_archive = sv_slice(panel5, 0, archive_idx)

  assert_true(sv_contains(before_archive, "<table class=\"ev-ref-table\">"))
  let ref_table = match
    sv_extract_first_element_by_class(before_archive, "ev-ref-table") {
    Some(t) => t
    None => fail("missing ev-ref-table")
  }
  let tbody = match sv_extract_between(ref_table, "<tbody>", "</tbody>") {
    Some(tb) => tb
    None => fail("missing tbody in ev-ref-table")
  }
  let rows = sv_extract_elements_by_tag(tbody, "tr")
  assert_eq(rows.length(), 3)

  assert_true(sv_contains(rows[0], "[[0001]]"))
  assert_true(sv_contains(rows[0], "ev-edge-depends-on"))
  assert_true(sv_contains(rows[1], "[[0002]]"))
  assert_true(sv_contains(rows[1], "[[0003]]"))
  assert_true(sv_contains(rows[1], "ev-edge-depends-on"))
  assert_true(sv_contains(rows[2], "[[0009]]"))
  assert_true(sv_contains(rows[2], "ev-edge-ref"))

  // Non-matching item is excluded from the table and rendered in a list after it.
  assert_false(sv_contains(ref_table, "補足のみの行"))
  let table_start = sv_find_substr(before_archive, ref_table, 0)
  assert_true(table_start >= 0)
  let after_table = sv_slice(
    before_archive,
    table_start + ref_table.length(),
    before_archive.length(),
  )
  assert_true(sv_contains(after_table, "<ul"))
  assert_true(sv_contains(after_table, "<li>補足のみの行</li>"))
}

///|
test "structural viz rail: lenses emit outline rail and Source Archive emits no ev-s anchor IDs" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)

  assert_true(sv_count(body, "<nav class=\"ev-rail\"") >= 1)

  let archive_idx = sv_find_substr(body, "<section class=\"ev-sections\"", 0)
  assert_true(archive_idx >= 0)
  let archive = sv_slice(body, archive_idx, body.length())
  assert_false(sv_contains(archive, "id=\"ev-s"))
}

///|
test "structural viz header: 7+ depends-on refs collapse into ev-meta-more details" {
  let html = sv_compile_jp(@ir.RenderOptions::default())
  let body = sv_extract_body(html)
  let header = match sv_extract_first_element_by_class(body, "ev-header") {
    Some(h) => h
    None => fail("missing ev-header")
  }
  assert_true(sv_contains(header, "<details class=\"ev-meta-more\""))
  let meta_more = match
    sv_extract_first_element_by_class(header, "ev-meta-more") {
    Some(d) => d
    None => fail("missing ev-meta-more details element")
  }
  let summaries = sv_extract_elements_by_tag(meta_more, "summary")
  assert_eq(summaries.length(), 1)
  assert_true(sv_contains(summaries[0], "Depends on: 8 ADRs"))
  assert_true(sv_contains(meta_more, "[[0001]]"))
  assert_true(sv_contains(meta_more, "[[0008]]"))

  let expanded = sv_compile_jp({ expand_all: true, })
  let expanded_body = sv_extract_body(expanded)
  let expanded_header = match
    sv_extract_first_element_by_class(expanded_body, "ev-header") {
    Some(h) => h
    None => fail("missing ev-header in expanded output")
  }
  assert_true(
    sv_contains(expanded_header, "<details class=\"ev-meta-more\" open>"),
  )
}

///|
test "structural viz invariants: Zero-JS, single style CSP, determinism, and unique IDs hold" {
  let html1 = sv_compile_jp(@ir.RenderOptions::default())
  let html2 = sv_compile_jp(@ir.RenderOptions::default())

  assert_eq(html1, html2)
  assert_false(sv_contains_ci(html1, "style=\""))
  assert_false(sv_contains_ci(html1, "<script"))
  assert_false(sv_contains_ci(html1, "<form"))
  assert_false(sv_contains_ci(html1, "<details name="))
  assert_eq(sv_count(html1, "<style>"), 1)
  assert_eq(sv_count(html1, "</style>"), 1)
  assert_eq(sv_find_duplicate_html_id(html1), None)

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
test "structural viz regression: minimal English ADR omits KPI tiles for missing sections" {
  let en_minimal =
    #|---
    #|title: Use static single-file output
    #|date: 2026-06-20
    #|status: accepted
    #|affected_components:
    #|  - compiler
    #|---
    #|# ADR-000090: Use static single-file output
    #|
    #|## Status
    #|
    #|Accepted.
    #|
    #|## Context
    #|
    #|Single-file artifacts simplify offline review.
    #|
    #|## Decision
    #|
    #|### 1. Emit one inline stylesheet
    #|
    #|- Keep all rules inside a single style element.
    #|
    #|### 2. Forbid runtime scripts
    #|
    #|- Rely on semantic HTML and CSS state controls only.
    #|
    #|## Consequences
    #|
    #|### Pros
    #|
    #|- Portable standalone HTML output.
    #|
    #|### Cons / Tradeoffs
    #|
    #|- No dynamic client-side sorting.
    #|
  let html = match @compiler.compile(en_minimal, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let body = sv_extract_body(html)
  let overview = match sv_extract_panel(body, 1) {
    Some(p) => p
    None => fail("missing Overview panel (ev-panel-1)")
  }
  assert_true(sv_contains(overview, "class=\"ev-kpis\""))
  let kpis = match sv_extract_first_element_by_class(overview, "ev-kpis") {
    Some(k) => k
    None => fail("missing ev-kpis container")
  }

  // Present sections get KPI tiles.
  assert_true(sv_contains(kpis, "ev-kpi-decisions"))
  assert_true(sv_contains(kpis, "ev-kpi-tradeoffs"))
  assert_true(sv_contains(kpis, "ev-kpi-unknowns"))
  assert_false(sv_contains(kpis, "ev-kpi-alert"))

  // Missing sections (Alternatives, Evidence, Related) must not emit KPI tiles.
  assert_false(sv_contains(kpis, "ev-kpi-options"))
  assert_false(sv_contains(kpis, "ev-kpi-evidence"))
  assert_false(sv_contains(kpis, "ev-kpi-related"))
}
