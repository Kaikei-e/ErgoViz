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
  assert_true(contains_str(html0, "<details class=\"ev-section\">"))
  assert_false(contains_str(html0, "<details class=\"ev-section\" open>"))

  let (st1, html1) = call_compile_str(src, 1)
  assert_eq(st1, 0)
  assert_true(contains_str(html1, "<details class=\"ev-section\" open>"))
  assert_false(contains_str(html1, "<details class=\"ev-section\">"))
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
