///|
/// Retained linear-memory buffers pinned against MoonBit reference-count
/// reclamation until the host calls `dealloc(ptr, size)`.
let held : Map[Int32, FixedArray[Byte]] = Map([])

///|
/// Returns the linear-memory byte address of a `FixedArray[Byte]` payload.
/// On `--target wasm`, `FixedArray[Byte]` payload starts at offset 0.
#borrow(buf)
extern "wasm" fn raw_ptr_of_bytes(buf : FixedArray[Byte]) -> Int32 =
  #|(func (param i32) (result i32)
  #|  (local.get 0))

///|
fn write_u32_le(buf : FixedArray[Byte], offset : Int32, value : Int32) -> Unit {
  buf[offset] = (value & 0xff).to_byte()
  buf[offset + 1] = ((value >> 8) & 0xff).to_byte()
  buf[offset + 2] = ((value >> 16) & 0xff).to_byte()
  buf[offset + 3] = ((value >> 24) & 0xff).to_byte()
}

///|
/// Maximum accepted UTF-8 input payload size (4 MiB).
const MAX_INPUT_BYTES : Int32 = 4_194_304

///|
/// Maximum payload bytes that fit inside an 8-byte envelope without signed i32
/// length overflow (`0x7fffffff - 8`).
const MAX_ENVELOPE_PAYLOAD : Int32 = 0x7ffffff7

///|
/// Allocates and pins an 8-byte LE header + UTF-8 payload envelope:
/// `[status: u32 LE, payload_len: u32 LE, payload...]`.
fn pack_envelope(status : Int32, payload : Bytes) -> Int32 {
  let payload_len = payload.length()
  if payload_len < 0 || payload_len > MAX_ENVELOPE_PAYLOAD {
    return single_error_envelope(
      "E_WASM_OUTPUT_TOO_LARGE", "Compiled output exceeds maximum WASM envelope size",
    )
  }
  let out_buf = FixedArray::make(8 + payload_len, b'\x00')
  write_u32_le(out_buf, 0, status)
  write_u32_le(out_buf, 4, payload_len)
  for i in 0..<payload_len {
    out_buf[8 + i] = payload[i]
  }
  let out_ptr = raw_ptr_of_bytes(out_buf)
  held[out_ptr] = out_buf
  out_ptr
}

///|
fn error_envelope(diags : Array[@ir.Diagnostic]) -> Int32 {
  pack_envelope(1, @utf8.encode(@ir.diagnostics_to_json(diags)))
}

///|
fn single_error_envelope(code : String, message : String) -> Int32 {
  error_envelope([@ir.Diagnostic::new(code, @ir.Plane::Plane1, 1, 1, message)])
}

///|
/// Allocates a linear-memory byte buffer of length `max(size, 0)` and pins it
/// until released via `dealloc`.
#export_name("alloc")
pub fn alloc(size : Int32) -> Int32 {
  let n = if size < 0 { 0 } else { size }
  let buf = FixedArray::make(n, b'\x00')
  let ptr = raw_ptr_of_bytes(buf)
  held[ptr] = buf
  ptr
}

///|
/// Releases a linear-memory buffer previously returned by `alloc`,
/// `compile_utf8`, or `compile_utf8_with_config`. Unknown pointers are ignored
/// as a safe no-op.
#export_name("dealloc")
pub fn dealloc(ptr : Int32, _size : Int32) -> Unit {
  held.remove(ptr)
}

///|
fn read_pinned_utf8(
  ptr : Int32,
  len : Int32,
  label : String,
) -> Result[String, Int32] {
  if len == 0 {
    return Ok("")
  }
  let input_bytes = match held.get(ptr) {
    None =>
      return Err(
        single_error_envelope(
          "E_WASM_INVALID_ARGS",
          "Invalid WASM \{label} pointer: buffer is not allocated",
        ),
      )
    Some(buf) =>
      if len > buf.length() {
        return Err(
          single_error_envelope(
            "E_WASM_INVALID_ARGS",
            "Invalid WASM \{label} length: len (\{len}) exceeds allocated buffer size (\{buf.length()})",
          ),
        )
      } else {
        Bytes::makei(len, fn(i) { buf[i] })
      }
  }
  let decoded = @utf8.decode(input_bytes[:]) catch {
    _ =>
      return Err(
        single_error_envelope(
          "E_INVALID_UTF8",
          "Input \{label} bytes are not valid UTF-8",
        ),
      )
  }
  Ok(decoded)
}

///|
/// Compiles a UTF-8 DocDag ADR byte slice `[ptr, ptr + len)` with the given
/// 32-bit `flags` bitmask, returning a pinned envelope buffer pointer.
///
/// Never traps on malformed UTF-8, invalid pointer/length arguments, or
/// unknown flag bits; all failures return a `status == 1` JSON diagnostic
/// envelope.
#export_name("compile_utf8")
pub fn compile_utf8(ptr : Int32, len : Int32, flags : Int32) -> Int32 {
  if ptr < 0 || len < 0 {
    return single_error_envelope(
      "E_WASM_INVALID_ARGS",
      "Invalid WASM arguments: ptr (\{ptr}) and len (\{len}) must be non-negative",
    )
  }
  let opts = match @ir.RenderOptions::from_flags(flags) {
    Ok(v) => v
    Err(diag) => return error_envelope([diag])
  }
  if len > MAX_INPUT_BYTES {
    return single_error_envelope(
      "E_INPUT_TOO_LARGE",
      "Input exceeds maximum allowed size of \{MAX_INPUT_BYTES} bytes (got \{len})",
    )
  }
  let source = match read_pinned_utf8(ptr, len, "input") {
    Ok(s) => s
    Err(err_ptr) => return err_ptr
  }
  match @compiler.compile(source, opts) {
    Ok(html) => pack_envelope(0, @utf8.encode(html))
    Err(diags) => error_envelope(diags)
  }
}

///|
/// Compiles a UTF-8 DocDag ADR byte slice `[doc_ptr, doc_ptr + doc_len)` using
/// an optional UTF-8 `docdag.yaml` config slice `[cfg_ptr, cfg_ptr + cfg_len)`
/// and the 32-bit `flags` bitmask, returning a pinned 8B LE envelope pointer.
///
/// When `cfg_len == 0`, runs with ErgoViz Profile A defaults identically to
/// `compile_utf8`. Never traps on invalid bounds, malformed UTF-8, oversized
/// payloads, or unknown flags.
#export_name("compile_utf8_with_config")
pub fn compile_utf8_with_config(
  doc_ptr : Int32,
  doc_len : Int32,
  cfg_ptr : Int32,
  cfg_len : Int32,
  flags : Int32,
) -> Int32 {
  if doc_ptr < 0 || doc_len < 0 || cfg_ptr < 0 || cfg_len < 0 {
    return single_error_envelope(
      "E_WASM_INVALID_ARGS",
      "Invalid WASM arguments: doc_ptr (\{doc_ptr}), doc_len (\{doc_len}), cfg_ptr (\{cfg_ptr}), and cfg_len (\{cfg_len}) must be non-negative",
    )
  }
  let opts = match @ir.RenderOptions::from_flags(flags) {
    Ok(v) => v
    Err(diag) => return error_envelope([diag])
  }
  if doc_len > MAX_INPUT_BYTES {
    return single_error_envelope(
      "E_INPUT_TOO_LARGE",
      "Input document exceeds maximum allowed size of \{MAX_INPUT_BYTES} bytes (got \{doc_len})",
    )
  }
  if cfg_len > MAX_INPUT_BYTES {
    return single_error_envelope(
      "E_INPUT_TOO_LARGE",
      "Input config exceeds maximum allowed size of \{MAX_INPUT_BYTES} bytes (got \{cfg_len})",
    )
  }
  let source = match read_pinned_utf8(doc_ptr, doc_len, "document") {
    Ok(s) => s
    Err(err_ptr) => return err_ptr
  }
  let compiled = if cfg_len == 0 {
    @compiler.compile(source, opts)
  } else {
    let cfg_source = match read_pinned_utf8(cfg_ptr, cfg_len, "config") {
      Ok(s) => s
      Err(err_ptr) => return err_ptr
    }
    @compiler.compile_with_config(source, cfg_source, opts)
  }
  match compiled {
    Ok(html) => pack_envelope(0, @utf8.encode(html))
    Err(diags) => error_envelope(diags)
  }
}
