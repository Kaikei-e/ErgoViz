///|
fn has_kana(s : String) -> Bool {
  for ch in s {
    let code = ch.to_int()
    if code >= 0x3040 && code <= 0x30ff {
      return true
    }
  }
  false
}

///|
fn blocks_have_kana_heading(blocks : Array[@ir.Block]) -> Bool {
  for block in blocks {
    match block {
      @ir.Block::Heading(raw_text~, ..) => if has_kana(raw_text) { return true }
      @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
        for item in items {
          if blocks_have_kana_heading(item.children) {
            return true
          }
        }
      _ => ()
    }
  }
  false
}

///|
/// Deterministically detects document language from Hiragana/Katakana presence
/// (`U+3040..U+30FF`) in the ADR title, H1 document title, top-level H2 section
/// headings, or nested subheadings (`Block::Heading`).
fn detect_document_lang(doc : @ir.DocumentIR) -> String {
  if has_kana(doc.frontmatter.title) {
    return "ja"
  }
  match doc.doc_title_h1 {
    Some(h1) => if has_kana(h1) { return "ja" }
    None => ()
  }
  for sec in doc.sections {
    if has_kana(sec.heading) || blocks_have_kana_heading(sec.blocks) {
      return "ja"
    }
  }
  "en"
}

///|
fn render_head(
  buf : StringBuilder,
  lang : String,
  title : String,
  css : String,
  css_hash : String,
) -> Unit {
  buf.write_string("<!DOCTYPE html><html lang=\"")
  buf.write_string(lang)
  buf.write_string("\"><head>")
  // W3C CSP3 §3.3: <meta> CSP MUST be the very first child inside <head>.
  buf.write_string(
    "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; script-src 'none'; object-src 'none'; img-src 'none'; base-uri 'none'; form-action 'none'; style-src-elem 'sha256-",
  )
  buf.write_string(css_hash)
  buf.write_string("'; style-src-attr 'none';\">")
  buf.write_string("<meta charset=\"utf-8\">")
  buf.write_string("<meta name=\"referrer\" content=\"no-referrer\">")
  buf.write_string(
    "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
  )
  buf.write_string("<title>")
  write_escaped_text(buf, title)
  buf.write_string("</title><style>")
  buf.write_string(css)
  buf.write_string("</style></head>")
}

///|
fn has_related_part(parts : Array[@outline.DocPart]) -> Bool {
  for part in parts {
    if part.kind == @ir.SectionKind::Related {
      return true
    }
  }
  false
}

///|
/// Renders a validated `DocumentIR` into a single self-contained Zero-JS HTML5
/// document with strict `<meta>` CSP hash enforcement.
pub fn render_html(doc : @ir.DocumentIR, options : @ir.RenderOptions) -> String {
  let css = builtin_stylesheet()
  let css_hash = @crypto.sha256_utf8_base64(css)
  let lang = detect_document_lang(doc)
  let related_rows = @outline.related_rows(doc)
  let state = RenderState::new(doc, related_rows)
  let parts = @outline.document_parts(doc)
  let has_generated_related = !related_rows.is_empty() &&
    !has_related_part(parts)

  let buf = StringBuilder(capacity=css.length() + 8192)
  render_head(buf, lang, doc.frontmatter.title, css, css_hash)
  buf.write_string("<body><div class=\"ev-page\">")
  render_header(buf, doc, options.expand_all, state)
  buf.write_string("<div class=\"ev-body\">")
  render_index(buf, doc, parts, has_generated_related, options.expand_all)
  buf.write_string("<main class=\"ev-main\">")
  render_sections(buf, doc, parts, related_rows, has_generated_related, state)
  render_other_frontmatter(buf, doc.frontmatter.extra_fields)
  render_footer(buf, doc.frontmatter.tags)
  buf.write_string("</main></div></div></body></html>")
  buf.to_string()
}
