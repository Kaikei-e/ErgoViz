///|
/// Unicode zero-width combining and format code point ranges (non-control).
/// Sorted strictly ascending and disjoint for binary search.
let zero_width_ranges : FixedArray[(Int32, Int32)] = [
  (0x0300, 0x036F), // Combining Diacritical Marks
  (0x0483, 0x0489), // Cyrillic combining marks
  (0x1AB0, 0x1AFF), // Combining Diacritical Marks Extended
  (0x1DC0, 0x1DFF), // Combining Diacritical Marks Supplement
  (0x200B, 0x200F), // ZWSP, ZWNJ, ZWJ, LRM, RLM
  (0x202A, 0x202E), // Bidi embedding/override controls
  (0x2060, 0x206F), // Word Joiner, invisible operators, bidi isolates
  (0x20D0, 0x20FF), // Combining Diacritical Marks for Symbols
  (0x302A, 0x302D), // Ideographic Tone Marks (combining)
  (0x3099, 0x309A), // Combining Katakana-Hiragana Voiced/Semi-Voiced Marks
  (0xFE00, 0xFE0F), // Variation Selectors 1-16
  (0xFE20, 0xFE2F), // Combining Half Marks
  (0xFEFF, 0xFEFF), // Zero Width No-Break Space / BOM
  (0xE0100, 0xE01EF), // Variation Selectors Supplement
]

///|
/// Unicode UAX #11 East Asian Wide (W) and Fullwidth (F) code point ranges.
/// Halfwidth Katakana and Halfwidth Forms (U+FF61..U+FFDC, U+FFE8..U+FFEE)
/// are intentionally excluded so they evaluate to width 1.
/// Sorted strictly ascending and disjoint for binary search.
let wide_ranges : FixedArray[(Int32, Int32)] = [
  (0x1100, 0x115F), // Hangul Jamo Choseong
  (0x231A, 0x231B), // Watch, Hourglass
  (0x2329, 0x232A), // Left/Right-Pointing Angle Brackets
  (0x23E9, 0x23EC), // Media playback symbols
  (0x23F0, 0x23F0), // Alarm Clock
  (0x23F3, 0x23F3), // Hourglass Not Done
  (0x25FD, 0x25FE), // Medium Small Squares
  (0x2600, 0x27BF), // Miscellaneous Symbols and Dingbats
  (0x2934, 0x2935), // Curved arrows
  (0x2B05, 0x2B07), // Directional arrows
  (0x2B1B, 0x2B1C), // Large squares
  (0x2B50, 0x2B50), // White Medium Star
  (0x2B55, 0x2B55), // Heavy Large Circle
  (0x2E80, 0x2EFF), // CJK Radicals Supplement
  (0x2F00, 0x2FDF), // Kangxi Radicals
  (0x2FF0, 0x2FFF), // Ideographic Description Characters
  (0x3000, 0x303F), // CJK Symbols and Punctuation
  (0x3040, 0x30FF), // Hiragana and Katakana
  (0x3100, 0x312F), // Bopomofo
  (0x3130, 0x318F), // Hangul Compatibility Jamo
  (0x3190, 0x319F), // Kanbun
  (0x31A0, 0x31BF), // Bopomofo Extended
  (0x31C0, 0x31EF), // CJK Strokes
  (0x31F0, 0x31FF), // Katakana Phonetic Extensions
  (0x3200, 0x33FF), // Enclosed CJK Letters and Months, CJK Compatibility
  (0x3400, 0x4DBF), // CJK Unified Ideographs Extension A
  (0x4E00, 0x9FFF), // CJK Unified Ideographs
  (0xA000, 0xA4CF), // Yi Syllables and Radicals
  (0xA960, 0xA97C), // Hangul Jamo Extended-A
  (0xAC00, 0xD7A3), // Hangul Syllables
  (0xF900, 0xFAFF), // CJK Compatibility Ideographs
  (0xFE10, 0xFE19), // Vertical Forms
  (0xFE30, 0xFE6F), // CJK Compatibility Forms and Small Form Variants
  (0xFF01, 0xFF60), // Fullwidth ASCII Variants and Fullwidth Brackets
  (0xFFE0, 0xFFE6), // Fullwidth Symbol Variants
  (0x16FE0, 0x16FFF), // Ideographic Symbols and Punctuation
  (0x17000, 0x18AFF), // Tangut and Tangut Components
  (0x18B00, 0x18D7F), // Khitan Small Script and Tangut Supplement
  (0x1AFF0, 0x1B2FF), // Kana Extensions and Nushu
  (0x1F004, 0x1F004), // Mahjong Tile Red Dragon
  (0x1F0CF, 0x1F0CF), // Playing Card Black Joker
  (0x1F18E, 0x1F18E), // Negative Squared AB
  (0x1F191, 0x1F19A), // Squared CL..VS
  (0x1F200, 0x1F2FF), // Enclosed Ideographic Supplement
  (0x1F300, 0x1FAFF), // Emoji and Pictographs
  (0x20000, 0x2FFFD), // CJK Unified Ideographs Extensions B-F (SIP)
  (0x30000, 0x3FFFD), // CJK Unified Ideographs Extensions G-I (TIP)
]

///|
/// Unicode UAX #11 East Asian Ambiguous (A) code point ranges mapped to width 2
/// under the fixed Japanese-first ADR corpus policy (ADR-000006).
/// Sorted strictly ascending and disjoint for binary search.
let ambiguous_ranges : FixedArray[(Int32, Int32)] = [
  (0x00A1, 0x00A1), // Inverted Exclamation Mark
  (0x00A4, 0x00A4), // Currency Sign
  (0x00A7, 0x00A8), // Section Sign, Diaeresis
  (0x00B0, 0x00B1), // Degree Sign, Plus-Minus Sign
  (0x00B4, 0x00B4), // Acute Accent
  (0x00B6, 0x00B6), // Pilcrow Sign
  (0x00D7, 0x00D7), // Multiplication Sign
  (0x00F7, 0x00F7), // Division Sign
  (0x0391, 0x03A1), // Greek Capital Letters Alpha..Rho
  (0x03A3, 0x03A9), // Greek Capital Letters Sigma..Omega
  (0x03B1, 0x03C1), // Greek Small Letters alpha..rho
  (0x03C3, 0x03C9), // Greek Small Letters sigma..omega
  (0x0401, 0x0401), // Cyrillic Capital Letter Io
  (0x0410, 0x044F), // Cyrillic Letters A..ya
  (0x0451, 0x0451), // Cyrillic Small Letter io
  (0x2010, 0x2027), // General Punctuation Ambiguous (dashes, quotes, ellipsis)
  (0x2030, 0x203B), // Per Mille, Primes, Reference Mark
  (0x203E, 0x203E), // Overline
  (0x20AC, 0x20AC), // Euro Sign
  (0x2103, 0x2103), // Degree Celsius
  (0x2109, 0x2109), // Degree Fahrenheit
  (0x2116, 0x2116), // Numero Sign
  (0x2121, 0x2122), // Telephone Sign, Trade Mark Sign
  (0x2126, 0x2126), // Ohm Sign
  (0x212B, 0x212B), // Angstrom Sign
  (0x2160, 0x2182), // Roman Numerals
  (0x2190, 0x21FF), // Arrows
  (0x2200, 0x2203), // Mathematical Operators
  (0x2207, 0x2208),
  (0x220B, 0x220B),
  (0x2211, 0x2211),
  (0x221A, 0x221A),
  (0x221D, 0x2220),
  (0x2225, 0x2225),
  (0x2227, 0x222C),
  (0x222E, 0x222E),
  (0x2234, 0x2237),
  (0x223C, 0x223D),
  (0x2248, 0x2248),
  (0x224C, 0x224C),
  (0x2252, 0x2252),
  (0x2260, 0x2261),
  (0x2264, 0x2267),
  (0x226A, 0x226B),
  (0x226E, 0x226F),
  (0x2282, 0x2283),
  (0x2286, 0x2287),
  (0x2295, 0x2295),
  (0x2299, 0x2299),
  (0x22A5, 0x22A5),
  (0x22BF, 0x22BF),
  (0x2312, 0x2312), // Arc
  (0x2460, 0x24FF), // Enclosed Alphanumerics
  (0x2500, 0x257F), // Box Drawing
  (0x2580, 0x259F), // Block Elements
  (0x25A0, 0x25FF), // Geometric Shapes
  (0xFFFD, 0xFFFD), // Replacement Character
]

///|
fn in_ranges(cp : Int32, table : FixedArray[(Int32, Int32)]) -> Bool {
  let mut lo = 0
  let mut hi = table.length()
  while lo < hi {
    let mid = lo + (hi - lo) / 2
    let (start, end) = table[mid]
    if cp < start {
      hi = mid
    } else if cp > end {
      lo = mid + 1
    } else {
      return true
    }
  }
  false
}

///|
/// Return the deterministic display column width (0, 1, or 2) of a Unicode
/// scalar value using UAX #11 East Asian Width with Ambiguous (A) fixed to 2.
pub fn char_display_width(ch : Char) -> Int32 {
  let cp = ch.to_int()
  if cp >= 0x20 && cp <= 0x7E {
    return 1
  }
  if cp < 0x20 || (cp >= 0x7F && cp <= 0x9F) {
    return 0
  }
  if in_ranges(cp, zero_width_ranges) {
    return 0
  }
  if in_ranges(cp, wide_ranges) || in_ranges(cp, ambiguous_ranges) {
    return 2
  }
  1
}

///|
/// Estimate deterministic monospace display units by summing UAX #11 widths
/// across Unicode scalar values (handling UTF-16 surrogate pairs accurately).
pub fn estimate_text_units(text : String) -> Int32 {
  let mut total = 0
  for ch in text {
    total = total + char_display_width(ch)
  }
  total
}

///|
/// Map a document title's estimated display width to a 1..4 heading size step.
pub fn title_step(title : String) -> Int32 {
  let units = estimate_text_units(title)
  if units <= 32 {
    1
  } else if units <= 72 {
    2
  } else if units <= 100 {
    3
  } else {
    4
  }
}
