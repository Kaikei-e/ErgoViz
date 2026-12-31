///|
/// Structured consequence slot category recognized in headings and bold leads.
#derive(Eq, Debug)
pub(all) enum SlotKind {
  Pros
  ConsTradeoffs
  Risks
  Unknowns
  RevisitThreshold
}

///|
fn is_slot_trailing_punct(ch : Char) -> Bool {
  is_lead_delim(ch)
}

///|
fn is_slot_prefix_boundary(ch : Char) -> Bool {
  ch == '・' ||
  ch == 'と' ||
  ch == '、' ||
  ch == '／' ||
  ch == '/' ||
  ch == '（' ||
  ch == '(' ||
  ch == ' '
}

///|
let slot_allowlist : Array[(String, SlotKind)] = [
  ("Unknowns", SlotKind::Unknowns),
  ("Unverified", SlotKind::Unknowns),
  ("Open Questions", SlotKind::Unknowns),
  ("未確認", SlotKind::Unknowns),
  ("未確認事項", SlotKind::Unknowns),
  ("確かめていないこと", SlotKind::Unknowns),
  ("未決事項", SlotKind::Unknowns),
  ("確かめていない範囲", SlotKind::Unknowns),
  ("Revisit Threshold", SlotKind::RevisitThreshold),
  ("Verification Gates", SlotKind::RevisitThreshold),
  ("決定を覆す条件", SlotKind::RevisitThreshold),
  ("決定を覆す条件（Threshold）", SlotKind::RevisitThreshold),
  ("今後の検証ゲート", SlotKind::RevisitThreshold),
  ("見直し条件", SlotKind::RevisitThreshold),
  ("Pros", SlotKind::Pros),
  ("Gains", SlotKind::Pros),
  ("Benefits", SlotKind::Pros),
  ("得るもの", SlotKind::Pros),
  ("メリット", SlotKind::Pros),
  ("利点", SlotKind::Pros),
  ("Cons", SlotKind::ConsTradeoffs),
  ("Cons / Tradeoffs", SlotKind::ConsTradeoffs),
  ("Tradeoffs", SlotKind::ConsTradeoffs),
  ("Losses", SlotKind::ConsTradeoffs),
  ("失うもの", SlotKind::ConsTradeoffs),
  ("デメリット", SlotKind::ConsTradeoffs),
  ("トレードオフ", SlotKind::ConsTradeoffs),
  ("Risks", SlotKind::Risks),
  ("Accepted Risks", SlotKind::Risks),
  ("引き受けるリスク", SlotKind::Risks),
  ("リスク", SlotKind::Risks),
]

///|
fn strip_trailing_single_punct(raw : String) -> String {
  let trimmed = trim_ws(raw)
  let chars = to_chars(trimmed)
  let len = chars.length()
  if len > 0 && is_slot_trailing_punct(chars[len - 1]) {
    trim_ws(chars_slice_to_string(chars, 0, len - 1))
  } else {
    trimmed
  }
}

///|
/// Matches `key_chars` against `term` using exact or boundary-delimited prefix
/// matching, returning the matched scalar count so callers can pick the longest
/// matching allowlist term.
fn match_slot_term_len(key_chars : Array[Char], term : String) -> Int32? {
  let klen = key_chars.length()
  let mut i = 0
  for ch in term {
    if i >= klen || key_chars[i] != ch {
      return None
    }
    i += 1
  }
  if i == klen || is_slot_prefix_boundary(key_chars[i]) {
    Some(i)
  } else {
    None
  }
}

///|
/// Classifies a consequence slot key using longest exact or boundary-delimited
/// prefix matching against the slot allowlist.
pub fn classify_slot_key(raw_key : String) -> SlotKind? {
  let trimmed = trim_ws(raw_key)
  if trimmed.is_empty() {
    return None
  }
  let key_chars = to_chars(trimmed)
  let mut best_len = 0
  let mut best_kind : SlotKind? = None
  for entry in slot_allowlist {
    let (term, kind) = entry
    match match_slot_term_len(key_chars, term) {
      Some(matched_len) =>
        if matched_len > best_len {
          best_len = matched_len
          best_kind = Some(kind)
        }
      None => ()
    }
  }
  best_kind
}

///|
/// Classifies a consequence slot heading after stripping at most one trailing
/// punctuation mark.
pub fn classify_slot_heading(raw_text : String) -> SlotKind? {
  classify_slot_key(strip_trailing_single_punct(raw_text))
}

///|
/// Returns true when `raw_text` matches one of the recognized Alternatives
/// section headings.
pub fn is_alternatives_heading(raw_text : String) -> Bool {
  match raw_text {
    "Alternatives"
    | "Considered Alternatives"
    | "Alternatives Considered"
    | "Options Considered"
    | "検討した代替案"
    | "代替案と棄却理由" => true
    _ => false
  }
}
