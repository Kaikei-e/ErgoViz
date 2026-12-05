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
/// Releases a linear-memory buffer previously returned by `alloc` or
/// `compile_utf8`. Unknown pointers are ignored as a safe no-op.
#export_name("dealloc")
pub fn dealloc(ptr : Int32, _size : Int32) -> Unit {
  held.remove(ptr)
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
  let input_bytes = if len == 0 {
    Bytes::make(0, b'\x00')
  } else {
    match held.get(ptr) {
      None =>
        return single_error_envelope(
          "E_WASM_INVALID_ARGS", "Invalid WASM input pointer: buffer is not allocated",
        )
      Some(buf) =>
        if len > buf.length() {
          return single_error_envelope(
            "E_WASM_INVALID_ARGS",
            "Invalid WASM input length: len (\{len}) exceeds allocated buffer size (\{buf.length()})",
          )
        } else {
          Bytes::makei(len, fn(i) { buf[i] })
        }
    }
  }
  let source = @utf8.decode(input_bytes[:]) catch {
    _ =>
      return single_error_envelope(
        "E_INVALID_UTF8", "Input bytes are not valid UTF-8",
      )
  }
  match @compiler.compile(source, opts) {
    Ok(html) => pack_envelope(0, @utf8.encode(html))
    Err(diags) => error_envelope(diags)
  }
}
