///|
extern "wasm" fn mem_load_u8(addr : Int32) -> Int32 =
  #|(func (param i32) (result i32)
  #|  (i32.load8_u (local.get 0)))

///|
extern "wasm" fn mem_store_u8(addr : Int32, val : Int32) -> Unit =
  #|(func (param i32) (param i32)
  #|  (i32.store8 (local.get 0) (local.get 1)))

///|
fn read_u32_le(addr : Int32) -> Int32 {
  mem_load_u8(addr) |
  (mem_load_u8(addr + 1) << 8) |
  (mem_load_u8(addr + 2) << 16) |
  (mem_load_u8(addr + 3) << 24)
}

///|
fn read_envelope_and_free(out_ptr : Int32) -> (Int32, String) raise {
  let status = read_u32_le(out_ptr)
  let payload_len = read_u32_le(out_ptr + 4)
  assert_true(payload_len >= 0)
  let payload_bytes = Bytes::makei(payload_len, fn(i) {
    mem_load_u8(out_ptr + 8 + i).to_byte()
  })
  @wasm_abi.dealloc(out_ptr, 8 + payload_len)
  let text = @utf8.decode(payload_bytes[:])
  (status, text)
}

///|
fn call_compile_bytes(input : Bytes, flags : Int32) -> (Int32, String) raise {
  let len = input.length()
  let in_ptr = @wasm_abi.alloc(len)
  assert_true(in_ptr >= 0)
  for i in 0..<len {
    mem_store_u8(in_ptr + i, input[i].to_int())
  }
  let out_ptr = @wasm_abi.compile_utf8(in_ptr, len, flags)
  @wasm_abi.dealloc(in_ptr, len)
  read_envelope_and_free(out_ptr)
}

///|
fn call_compile_str(src : String, flags : Int32) -> (Int32, String) raise {
  call_compile_bytes(@utf8.encode(src), flags)
}

///|
fn contains_str(haystack : String, needle : String) -> Bool {
  let h_len = haystack.length()
  let n_len = needle.length()
  if n_len == 0 {
    return true
  }
  if n_len > h_len {
    return false
  }
  let limit = h_len - n_len
  let mut i = 0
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
      return true
    }
    i += 1
  }
  false
}

///|
fn sample_adr() -> String {
  (
    #|---
    #|title: "WASM ABI テスト"
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|日本語テキストと emoji 🚀 を含む入力。
    #|## Decision
    #|線形メモリ UTF-8 エンベロープを使用する。
    #|### 1. 入力
    #|UTF-8 バイト列を受け取る。
    #|### 2. 出力
    #|状態と本文を返す。
    #|## Consequences
    #|### Unknowns
    #|- ブラウザ印刷時の折り畳み挙動。
    #|
  )
}

///|
test "compile_utf8 compiles valid UTF-8 ADR with flags=0 and flags=1" {
  let src = sample_adr()
  let (st0, html0) = call_compile_str(src, 0)
  assert_eq(st0, 0)
  assert_true(contains_str(html0, "<!DOCTYPE html>"))
  assert_true(contains_str(html0, "WASM ABI テスト"))
  assert_true(contains_str(html0, "emoji 🚀"))
  assert_true(contains_str(html0, "<details class=\"ev-index-more\">"))
  assert_false(contains_str(html0, "<details class=\"ev-index-more\" open>"))

  let (st1, html1) = call_compile_str(src, 1)
  assert_eq(st1, 0)
  assert_true(contains_str(html1, "<details class=\"ev-index-more\" open>"))
  assert_false(contains_str(html1, "<details class=\"ev-index-more\">"))
}

///|
test "compile_utf8 supports oversized allocated buffer like runner.wat" {
  let payload = @utf8.encode(sample_adr())
  let cap = payload.length() + 1024
  let in_ptr = @wasm_abi.alloc(cap)
  for i in 0..<payload.length() {
    mem_store_u8(in_ptr + i, payload[i].to_int())
  }
  let out_ptr = @wasm_abi.compile_utf8(in_ptr, payload.length(), 0)
  @wasm_abi.dealloc(in_ptr, cap)
  let (st, html) = read_envelope_and_free(out_ptr)
  assert_eq(st, 0)
  assert_true(contains_str(html, "WASM ABI テスト"))
}

///|
test "compile_utf8 returns status 1 JSON diagnostics for Plane 1 errors and empty input" {
  let (st_empty, json_empty) = call_compile_bytes(Bytes::make(0, b'\x00'), 0)
  assert_eq(st_empty, 1)
  assert_true(contains_str(json_empty, "\"code\":\"E_FM_MISSING\""))
  assert_true(contains_str(json_empty, "\"plane\":\"plane1\""))

  let bad_adr =
    #|---
    #|title: Bad date
    #|date: 2026-02-29
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|Dec
    #|## Consequences
    #|Cons
  let (st_bad, json_bad) = call_compile_str(bad_adr, 0)
  assert_eq(st_bad, 1)
  assert_true(contains_str(json_bad, "\"code\":\"E_FM_INVALID_DATE\""))
}

///|
test "compile_utf8 rejects malformed UTF-8 without trapping" {
  let bad_utf8 : Bytes = [b'\xff', b'\xfe', b'\xfd']
  let (st, json) = call_compile_bytes(bad_utf8, 0)
  assert_eq(st, 1)
  assert_true(contains_str(json, "\"code\":\"E_INVALID_UTF8\""))

  // Truncated 3-byte Japanese sequence.
  let truncated : Bytes = [b'\xe6', b'\x97']
  let (st2, json2) = call_compile_bytes(truncated, 0)
  assert_eq(st2, 1)
  assert_true(contains_str(json2, "\"code\":\"E_INVALID_UTF8\""))

  // Overlong 2-byte NUL (0xC0 0x80) and UTF-8 encoded surrogate U+D800 (0xED 0xA0 0x80).
  let overlong : Bytes = [b'\xc0', b'\x80']
  let (st3, json3) = call_compile_bytes(overlong, 0)
  assert_eq(st3, 1)
  assert_true(contains_str(json3, "\"code\":\"E_INVALID_UTF8\""))

  let surrogate : Bytes = [b'\xed', b'\xa0', b'\x80']
  let (st4, json4) = call_compile_bytes(surrogate, 0)
  assert_eq(st4, 1)
  assert_true(contains_str(json4, "\"code\":\"E_INVALID_UTF8\""))
}

///|
test "compile_utf8 rejects negative ptr/len, unallocated ptr, overflow len, and unknown flags without trapping" {
  let out_neg_ptr = @wasm_abi.compile_utf8(-1, 4, 0)
  let (st1, j1) = read_envelope_and_free(out_neg_ptr)
  assert_eq(st1, 1)
  assert_true(contains_str(j1, "\"code\":\"E_WASM_INVALID_ARGS\""))

  let out_neg_len = @wasm_abi.compile_utf8(0, -5, 0)
  let (st2, j2) = read_envelope_and_free(out_neg_len)
  assert_eq(st2, 1)
  assert_true(contains_str(j2, "\"code\":\"E_WASM_INVALID_ARGS\""))

  let out_unalloc = @wasm_abi.compile_utf8(12345678, 4, 0)
  let (st3, j3) = read_envelope_and_free(out_unalloc)
  assert_eq(st3, 1)
  assert_true(contains_str(j3, "\"code\":\"E_WASM_INVALID_ARGS\""))

  // Overflow: len > allocated buf.length()
  let small_ptr = @wasm_abi.alloc(4)
  let out_overflow = @wasm_abi.compile_utf8(small_ptr, 5, 0)
  let (st4, j4) = read_envelope_and_free(out_overflow)
  assert_eq(st4, 1)
  assert_true(contains_str(j4, "\"code\":\"E_WASM_INVALID_ARGS\""))
  @wasm_abi.dealloc(small_ptr, 4)

  // Calling compile_utf8 after dealloc must fail cleanly with E_WASM_INVALID_ARGS.
  let out_freed = @wasm_abi.compile_utf8(small_ptr, 4, 0)
  let (st5, j5) = read_envelope_and_free(out_freed)
  assert_eq(st5, 1)
  assert_true(contains_str(j5, "\"code\":\"E_WASM_INVALID_ARGS\""))

  // Unknown flags (2 and -1)
  let (st6, j6) = call_compile_str(sample_adr(), 2)
  assert_eq(st6, 1)
  assert_true(contains_str(j6, "\"code\":\"E_WASM_UNKNOWN_FLAGS\""))

  let (st7, j7) = call_compile_str(sample_adr(), -1)
  assert_eq(st7, 1)
  assert_true(contains_str(j7, "\"code\":\"E_WASM_UNKNOWN_FLAGS\""))
}

///|
test "alloc handles negative/zero size and dealloc ignores unknown or repeated frees" {
  let p_neg = @wasm_abi.alloc(-10)
  assert_true(p_neg >= 0)
  @wasm_abi.dealloc(p_neg, 0)
  @wasm_abi.dealloc(p_neg, 0)
  @wasm_abi.dealloc(-1, 0)
  @wasm_abi.dealloc(98765432, 16)

  // Repeated alloc / compile / dealloc cycles stay deterministic and clean.
  let src = sample_adr()
  let mut baseline = ""
  for i in 0..<10 {
    let (st, html) = call_compile_str(src, 0)
    assert_eq(st, 0)
    if i == 0 {
      baseline = html
    } else {
      assert_eq(html, baseline)
    }
  }
}

///|
test "compile_utf8 rejects inputs exceeding 4 MiB with E_INPUT_TOO_LARGE" {
  let oversized_len = 4_194_305
  let in_ptr = @wasm_abi.alloc(oversized_len)
  assert_true(in_ptr >= 0)
  let out_ptr = @wasm_abi.compile_utf8(in_ptr, oversized_len, 0)
  @wasm_abi.dealloc(in_ptr, oversized_len)
  let (st, json) = read_envelope_and_free(out_ptr)
  assert_eq(st, 1)
  assert_true(contains_str(json, "\"code\":\"E_INPUT_TOO_LARGE\""))
  assert_true(contains_str(json, "\"plane\":\"plane1\""))
}

///|
fn call_compile_bytes_with_config(
  doc_bytes : Bytes,
  cfg_bytes : Bytes,
  flags : Int32,
) -> (Int32, String) raise {
  let doc_len = doc_bytes.length()
  let doc_ptr = @wasm_abi.alloc(doc_len)
  assert_true(doc_ptr >= 0)
  for i in 0..<doc_len {
    mem_store_u8(doc_ptr + i, doc_bytes[i].to_int())
  }
  let cfg_len = cfg_bytes.length()
  let cfg_ptr = if cfg_len == 0 { 0 } else { @wasm_abi.alloc(cfg_len) }
  assert_true(cfg_ptr >= 0)
  for i in 0..<cfg_len {
    mem_store_u8(cfg_ptr + i, cfg_bytes[i].to_int())
  }
  let out_ptr = @wasm_abi.compile_utf8_with_config(
    doc_ptr, doc_len, cfg_ptr, cfg_len, flags,
  )
  @wasm_abi.dealloc(doc_ptr, doc_len)
  if cfg_len > 0 {
    @wasm_abi.dealloc(cfg_ptr, cfg_len)
  }
  read_envelope_and_free(out_ptr)
}

///|
fn call_compile_str_with_config(
  src : String,
  cfg : String,
  flags : Int32,
) -> (Int32, String) raise {
  call_compile_bytes_with_config(@utf8.encode(src), @utf8.encode(cfg), flags)
}

///|
test "compile_utf8_with_config matches compile_utf8 when cfg_len == 0 and compiles 4-digit Japanese ADR with config" {
  let src = sample_adr()
  let (st_orig0, html_orig0) = call_compile_str(src, 0)
  let (st_cfg0, html_cfg0) = call_compile_str_with_config(src, "", 0)
  assert_eq(st_orig0, 0)
  assert_eq(st_cfg0, 0)
  assert_eq(html_cfg0, html_orig0)

  let (st_orig1, html_orig1) = call_compile_str(src, 1)
  let (st_cfg1, html_cfg1) = call_compile_str_with_config(src, "", 1)
  assert_eq(st_orig1, 0)
  assert_eq(st_cfg1, 0)
  assert_eq(html_cfg1, html_orig1)

  let jp_cfg =
    #|preset: adr
    #|id_width: 4
    #|sections:
    #|  required:
    #|    - "ステータス|Status"
    #|    - "背景|Context"
    #|    - "決定|Decision"
    #|    - "影響とトレードオフ|Consequences"
    #|  level: 2
    #|  ordered: true
  let jp_adr =
    #|---
    #|title: "WASM 設定注入テスト"
    #|date: 2026-06-15
    #|status: accepted
    #|depends-on: ["0049"]
    #|---
    #|## ステータス
    #|Accepted
    #|## 背景
    #|参照 [[0049]] を確認する。
    #|## 決定
    #|第5エクスポートを追加する。
    #|### 1. 入力
    #|設定を UTF-8 で受け取る。
    #|### 2. 互換性
    #|既存の 4 エクスポートは変えない。
    #|## 影響とトレードオフ
    #|### 未確認
    #|- 外部ホストの互換性。
  let (st_jp0, html_jp0) = call_compile_str_with_config(jp_adr, jp_cfg, 0)
  assert_eq(st_jp0, 0)
  assert_true(contains_str(html_jp0, "WASM 設定注入テスト"))
  assert_true(
    contains_str(
      html_jp0, "<a class=\"ev-adr-ref\" href=\"#ev-ref-0049\">0049</a>",
    ),
  )
  assert_true(
    contains_str(
      html_jp0, "<span>Unknowns</span><span class=\"ev-open-count\">1</span>",
    ),
  )
  assert_true(contains_str(html_jp0, "<details class=\"ev-index-more\">"))

  let (st_jp1, html_jp1) = call_compile_str_with_config(jp_adr, jp_cfg, 1)
  assert_eq(st_jp1, 0)
  assert_true(contains_str(html_jp1, "<details class=\"ev-index-more\" open>"))

  let (st_bad_cfg, json_bad_cfg) = call_compile_str_with_config(
    jp_adr, "preset: spec\n", 0,
  )
  assert_eq(st_bad_cfg, 1)
  assert_true(
    contains_str(json_bad_cfg, "\"code\":\"E_CONFIG_UNSUPPORTED_PRESET\""),
  )
}

///|
test "compile_utf8_with_config rejects invalid bounds, UTF-8, oversized buffers, and unknown flags without trapping" {
  let valid_doc = @utf8.encode(sample_adr())
  let doc_ptr = @wasm_abi.alloc(valid_doc.length())
  for i in 0..<valid_doc.length() {
    mem_store_u8(doc_ptr + i, valid_doc[i].to_int())
  }
  let valid_cfg = @utf8.encode("preset: adr\n")
  let cfg_ptr = @wasm_abi.alloc(valid_cfg.length())
  for i in 0..<valid_cfg.length() {
    mem_store_u8(cfg_ptr + i, valid_cfg[i].to_int())
  }

  // Negative args
  let neg_cases : Array[(Int32, Int32, Int32, Int32)] = [
    (-1, 4, 0, 0),
    (doc_ptr, -1, 0, 0),
    (doc_ptr, valid_doc.length(), -1, 0),
    (doc_ptr, valid_doc.length(), cfg_ptr, -1),
  ]
  for c in neg_cases {
    let (dp, dl, cp, cl) = c
    let out = @wasm_abi.compile_utf8_with_config(dp, dl, cp, cl, 0)
    let (st, j) = read_envelope_and_free(out)
    assert_eq(st, 1)
    assert_true(contains_str(j, "\"code\":\"E_WASM_INVALID_ARGS\""))
  }

  // Unallocated cfg_ptr with cfg_len > 0 and unallocated doc_ptr with doc_len > 0
  let (st_unalloc_doc, j_unalloc_doc) = read_envelope_and_free(
    @wasm_abi.compile_utf8_with_config(12345678, 4, 0, 0, 0),
  )
  assert_eq(st_unalloc_doc, 1)
  assert_true(contains_str(j_unalloc_doc, "\"code\":\"E_WASM_INVALID_ARGS\""))

  let (st_unalloc_cfg, j_unalloc_cfg) = read_envelope_and_free(
    @wasm_abi.compile_utf8_with_config(
      doc_ptr,
      valid_doc.length(),
      12345678,
      4,
      0,
    ),
  )
  assert_eq(st_unalloc_cfg, 1)
  assert_true(contains_str(j_unalloc_cfg, "\"code\":\"E_WASM_INVALID_ARGS\""))

  // Overflow doc_len and cfg_len
  let (st_ov_doc, j_ov_doc) = read_envelope_and_free(
    @wasm_abi.compile_utf8_with_config(doc_ptr, valid_doc.length() + 1, 0, 0, 0),
  )
  assert_eq(st_ov_doc, 1)
  assert_true(contains_str(j_ov_doc, "\"code\":\"E_WASM_INVALID_ARGS\""))

  let (st_ov_cfg, j_ov_cfg) = read_envelope_and_free(
    @wasm_abi.compile_utf8_with_config(
      doc_ptr,
      valid_doc.length(),
      cfg_ptr,
      valid_cfg.length() + 1,
      0,
    ),
  )
  assert_eq(st_ov_cfg, 1)
  assert_true(contains_str(j_ov_cfg, "\"code\":\"E_WASM_INVALID_ARGS\""))

  // Unknown flags
  let (st_flags, j_flags) = read_envelope_and_free(
    @wasm_abi.compile_utf8_with_config(
      doc_ptr,
      valid_doc.length(),
      cfg_ptr,
      valid_cfg.length(),
      2,
    ),
  )
  assert_eq(st_flags, 1)
  assert_true(contains_str(j_flags, "\"code\":\"E_WASM_UNKNOWN_FLAGS\""))

  // Oversized doc_len and cfg_len (> 4 MiB)
  let (st_big_doc, j_big_doc) = read_envelope_and_free(
    @wasm_abi.compile_utf8_with_config(doc_ptr, 4_194_305, 0, 0, 0),
  )
  assert_eq(st_big_doc, 1)
  assert_true(contains_str(j_big_doc, "\"code\":\"E_INPUT_TOO_LARGE\""))

  let (st_big_cfg, j_big_cfg) = read_envelope_and_free(
    @wasm_abi.compile_utf8_with_config(
      doc_ptr,
      valid_doc.length(),
      cfg_ptr,
      4_194_305,
      0,
    ),
  )
  assert_eq(st_big_cfg, 1)
  assert_true(contains_str(j_big_cfg, "\"code\":\"E_INPUT_TOO_LARGE\""))

  @wasm_abi.dealloc(doc_ptr, valid_doc.length())
  @wasm_abi.dealloc(cfg_ptr, valid_cfg.length())

  // Malformed UTF-8 in doc and cfg
  let bad_utf8 : Bytes = [b'\xff', b'\xfe']
  let (st_doc_u8, j_doc_u8) = call_compile_bytes_with_config(
    bad_utf8,
    @utf8.encode("preset: adr\n"),
    0,
  )
  assert_eq(st_doc_u8, 1)
  assert_true(contains_str(j_doc_u8, "\"code\":\"E_INVALID_UTF8\""))

  let (st_cfg_u8, j_cfg_u8) = call_compile_bytes_with_config(
    valid_doc, bad_utf8, 0,
  )
  assert_eq(st_cfg_u8, 1)
  assert_true(contains_str(j_cfg_u8, "\"code\":\"E_INVALID_UTF8\""))
}
