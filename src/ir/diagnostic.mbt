///|
/// 1-based source position within an ADR document.
#derive(Eq, Debug)
pub(all) struct Span {
  line : Int32
  col : Int32
}

///|
/// Validation plane defined by the Two-Plane Contract.
#derive(Eq, Debug)
pub(all) enum Plane {
  Plane1
  Plane2
}

///|
/// Returns the canonical lowercase string identifier for a validation plane.
pub fn Plane::as_str(self : Plane) -> String {
  match self {
    Plane1 => "plane1"
    Plane2 => "plane2"
  }
}

///|
/// Structured compiler diagnostic with source location and plane metadata.
#derive(Eq, Debug)
pub(all) struct Diagnostic {
  code : String
  plane : Plane
  span : Span
  message : String
}

///|
/// Constructs a diagnostic from flat 1-based line and column coordinates.
pub fn Diagnostic::new(
  code : String,
  plane : Plane,
  line : Int32,
  col : Int32,
  message : String,
) -> Diagnostic {
  { code, plane, span: { line, col, }, message, }
}

///|
fn next_code_point(s : String, idx : Int32) -> (Int32, Int32) {
  let cu = s.code_unit_at(idx).to_int()
  if cu >= 0xd800 && cu <= 0xdbff && idx + 1 < s.length() {
    let lo = s.code_unit_at(idx + 1).to_int()
    if lo >= 0xdc00 && lo <= 0xdfff {
      return (0x10000 + ((cu - 0xd800) << 10) + (lo - 0xdc00), 2)
    }
  }
  (cu, 1)
}

///|
fn compare_str_lex(a : String, b : String) -> Int32 {
  let len_a = a.length()
  let len_b = b.length()
  let mut i = 0
  let mut j = 0
  while i < len_a && j < len_b {
    let (cp_a, step_a) = next_code_point(a, i)
    let (cp_b, step_b) = next_code_point(b, j)
    if cp_a != cp_b {
      return cp_a.compare(cp_b)
    }
    i += step_a
    j += step_b
  }
  if i < len_a {
    1
  } else if j < len_b {
    -1
  } else {
    0
  }
}

///|
fn compare_diagnostics(a : Diagnostic, b : Diagnostic) -> Int32 {
  let line_cmp = a.span.line.compare(b.span.line)
  if line_cmp != 0 {
    return line_cmp
  }
  let col_cmp = a.span.col.compare(b.span.col)
  if col_cmp != 0 {
    return col_cmp
  }
  let code_cmp = compare_str_lex(a.code, b.code)
  if code_cmp != 0 {
    return code_cmp
  }
  let msg_cmp = compare_str_lex(a.message, b.message)
  if msg_cmp != 0 {
    return msg_cmp
  }
  compare_str_lex(a.plane.as_str(), b.plane.as_str())
}

///|
/// Returns a deterministically sorted copy of diagnostics ordered by
/// `(span.line, span.col, code, message)` without mutating the input array.
pub fn sort_diagnostics(diags : Array[Diagnostic]) -> Array[Diagnostic] {
  let sorted = diags.copy()
  sorted.sort_by(compare_diagnostics)
  sorted
}

///|
fn hex_digit(n : Int32) -> Char {
  match n {
    0 => '0'
    1 => '1'
    2 => '2'
    3 => '3'
    4 => '4'
    5 => '5'
    6 => '6'
    7 => '7'
    8 => '8'
    9 => '9'
    10 => 'a'
    11 => 'b'
    12 => 'c'
    13 => 'd'
    14 => 'e'
    _ => 'f'
  }
}

///|
fn write_json_string(buf : StringBuilder, s : String) -> Unit {
  buf.write_char('"')
  for ch in s {
    match ch {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\u{08}' => buf.write_string("\\b")
      '\u{0c}' => buf.write_string("\\f")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      _ => {
        let code = ch.to_int()
        if code < 0x20 {
          buf.write_string("\\u00")
          buf.write_char(hex_digit((code >> 4) & 0x0f))
          buf.write_char(hex_digit(code & 0x0f))
        } else {
          buf.write_char(ch)
        }
      }
    }
  }
  buf.write_char('"')
}

///|
/// Sorts diagnostics deterministically and serializes them into a compact
/// JSON array with fixed key order and RFC 8259 string escaping.
pub fn diagnostics_to_json(diags : Array[Diagnostic]) -> String {
  let sorted = sort_diagnostics(diags)
  let buf = StringBuilder()
  buf.write_char('[')
  for i, diag in sorted {
    if i > 0 {
      buf.write_char(',')
    }
    buf.write_string("{\"code\":")
    write_json_string(buf, diag.code)
    buf.write_string(",\"plane\":")
    write_json_string(buf, diag.plane.as_str())
    buf.write_string(",\"line\":")
    buf.write_string(diag.span.line.to_string())
    buf.write_string(",\"col\":")
    buf.write_string(diag.span.col.to_string())
    buf.write_string(",\"message\":")
    write_json_string(buf, diag.message)
    buf.write_char('}')
  }
  buf.write_char(']')
  buf.to_string()
}

///|
/// Render-time options passed to the HTML renderer and WASM boundary.
#derive(Eq, Debug)
pub(all) struct RenderOptions {
  expand_all : Bool
}

///|
/// Returns default render options (`expand_all = false`).
pub fn RenderOptions::default() -> RenderOptions {
  { expand_all: false, }
}

///|
/// Decodes the 32-bit WASM render flags bitmask, rejecting any unknown bits.
pub fn RenderOptions::from_flags(
  flags : Int32,
) -> Result[RenderOptions, Diagnostic] {
  if (flags & 1) != flags {
    return Err(
      Diagnostic::new(
        "E_WASM_UNKNOWN_FLAGS",
        Plane1,
        1,
        1,
        "Unknown render flags: reserved bits must be zero (got \{flags})",
      ),
    )
  }
  Ok({ expand_all: (flags & 1) != 0, })
}
