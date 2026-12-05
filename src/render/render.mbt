///|
fn render_head(
  buf : StringBuilder,
  title : String,
  css : String,
  css_hash : String,
) -> Unit {
  buf.write_string("<!DOCTYPE html><html lang=\"en\"><head>")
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
fn render_chip_group(
  buf : StringBuilder,
  aria_label : String,
  group_label : String,
  chip_class : String,
  items : Array[String],
  as_adr_ref : Bool,
) -> Unit {
  if items.is_empty() {
    return
  }
  buf.write_string("<div class=\"ev-chip-group\" aria-label=\"")
  write_escaped_attr(buf, aria_label)
  buf.write_string("\"><span class=\"ev-chip-label\">")
  write_escaped_text(buf, group_label)
  buf.write_string("</span>")
  for item in items {
    buf.write_string("<span class=\"ev-chip ")
    buf.write_string(chip_class)
    buf.write_string("\">")
    if as_adr_ref {
      buf.write_string("[[")
      write_escaped_text(buf, item)
      buf.write_string("]]")
    } else {
      write_escaped_text(buf, item)
    }
    buf.write_string("</span>")
  }
  buf.write_string("</div>")
}

///|
fn status_css_class(status : @ir.AdrStatus) -> String {
  match status {
    @ir.AdrStatus::Proposed => "ev-status-proposed"
    @ir.AdrStatus::Accepted => "ev-status-accepted"
    @ir.AdrStatus::Superseded => "ev-status-superseded"
    @ir.AdrStatus::Withdrawn => "ev-status-withdrawn"
    @ir.AdrStatus::Custom(_) => "ev-status-custom"
  }
}

///|
fn render_header(buf : StringBuilder, fm : @ir.Frontmatter) -> Unit {
  buf.write_string(
    "<header class=\"ev-header\"><div class=\"ev-meta-bar\"><span class=\"ev-badge-status ",
  )
  buf.write_string(status_css_class(fm.status))
  buf.write_string("\">")
  write_escaped_text(buf, fm.status.as_str())
  buf.write_string("</span><time class=\"ev-date\" datetime=\"")
  write_escaped_attr(buf, fm.date)
  buf.write_string("\">")
  write_escaped_text(buf, fm.date)
  buf.write_string("</time></div><h1 class=\"ev-title\">")
  write_escaped_text(buf, fm.title)
  buf.write_string("</h1>")

  let has_meta = !fm.affected_components.is_empty() ||
    !fm.tags.is_empty() ||
    !fm.depends_on.is_empty() ||
    !fm.supersedes.is_empty()
  if has_meta {
    buf.write_string("<div class=\"ev-meta-groups\">")
    render_chip_group(
      buf,
      "Affected components",
      "Components",
      "ev-chip-component",
      fm.affected_components,
      false,
    )
    render_chip_group(buf, "Tags", "Tags", "ev-chip-tag", fm.tags, false)
    render_chip_group(
      buf,
      "Depends on",
      "Depends on",
      "ev-chip-ref",
      fm.depends_on,
      true,
    )
    render_chip_group(
      buf,
      "Supersedes",
      "Supersedes",
      "ev-chip-ref ev-chip-supersedes",
      fm.supersedes,
      true,
    )
    buf.write_string("</div>")
  }
  buf.write_string("</header>")
}

///|
fn render_unknown_cells_note(
  buf : StringBuilder,
  unknown_cell_count : Int32,
) -> Unit {
  if unknown_cell_count <= 0 {
    return
  }
  buf.write_string("<p class=\"ev-unknown-cells-note\">")
  buf.write_string(unknown_cell_count.to_string())
  if unknown_cell_count == 1 {
    buf.write_string(" unknown rating cell (?) in decision matrices.</p>")
  } else {
    buf.write_string(" unknown rating cells (?) in decision matrices.</p>")
  }
}

///|
fn render_tldr(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  let total_unknowns = doc.unknown_items.length() + doc.audit.unknown_cell_count
  let has_unknowns = total_unknowns > 0 || !doc.unknowns.is_empty()
  let card_cls = if has_unknowns {
    "ev-card ev-unknowns-card ev-unknowns-active"
  } else {
    "ev-card ev-unknowns-card ev-unknowns-clear"
  }

  buf.write_string(
    "<section class=\"ev-tldr\" aria-label=\"Decision Summary\"><div class=\"ev-tldr-grid\">",
  )
  buf.write_string("<div class=\"")
  buf.write_string(card_cls)
  buf.write_string(
    "\"><div class=\"ev-card-header\"><h2 class=\"ev-card-title\">Unknowns</h2><span class=\"ev-count-badge\">",
  )
  buf.write_string(total_unknowns.to_string())
  buf.write_string("</span></div><div class=\"ev-card-body\">")

  if !doc.unknowns.is_empty() {
    for block in doc.unknowns {
      render_block(buf, block, doc, state)
    }
    render_unknown_cells_note(buf, doc.audit.unknown_cell_count)
  } else if !doc.unknown_items.is_empty() {
    buf.write_string("<ul class=\"ev-list\">")
    for item in doc.unknown_items {
      buf.write_string("<li>")
      write_escaped_text(buf, item)
      buf.write_string("</li>")
    }
    buf.write_string("</ul>")
    render_unknown_cells_note(buf, doc.audit.unknown_cell_count)
  } else if doc.audit.unknown_cell_count > 0 {
    render_unknown_cells_note(buf, doc.audit.unknown_cell_count)
  } else {
    buf.write_string(
      "<p class=\"ev-empty-notice\">No explicit unknowns recorded.</p>",
    )
  }
  buf.write_string("</div></div>")

  if !doc.revisit_thresholds.is_empty() {
    buf.write_string(
      "<div class=\"ev-card ev-revisit-card\"><div class=\"ev-card-header\"><h2 class=\"ev-card-title\">Revisit Threshold</h2></div><div class=\"ev-card-body\">",
    )
    for block in doc.revisit_thresholds {
      render_block(buf, block, doc, state)
    }
    buf.write_string("</div></div>")
  }
  buf.write_string("</div>")

  if !doc.compares.is_empty() {
    buf.write_string("<div class=\"ev-tldr-compares\">")
    for compare_idx, cmp in doc.compares {
      render_compare_block(buf, cmp, compare_idx, doc.audit)
    }
    buf.write_string("</div>")
  }
  buf.write_string("</section>")
}

///|
fn render_sections(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  options : @ir.RenderOptions,
  state : RenderState,
) -> Unit {
  if doc.sections.is_empty() {
    return
  }
  buf.write_string("<section class=\"ev-sections\" aria-label=\"ADR Details\">")
  for sec in doc.sections {
    if options.expand_all {
      buf.write_string("<details class=\"ev-section\" open>")
    } else {
      buf.write_string("<details class=\"ev-section\">")
    }
    let count = sec.blocks.length()
    buf.write_string(
      "<summary class=\"ev-section-summary\"><span class=\"ev-section-heading\">",
    )
    write_escaped_text(buf, sec.heading)
    buf.write_string("</span> <span class=\"ev-section-count\">(")
    buf.write_string(count.to_string())
    if count == 1 {
      buf.write_string(" block)</span></summary>")
    } else {
      buf.write_string(" blocks)</span></summary>")
    }
    buf.write_string("<div class=\"ev-section-body\">")
    if sec.blocks.is_empty() {
      buf.write_string("<p class=\"ev-empty-notice\">No details recorded.</p>")
    } else {
      for block in sec.blocks {
        render_block(buf, block, doc, state)
      }
    }
    buf.write_string("</div></details>")
  }
  buf.write_string("</section>")
}

///|
fn render_unreferenced_trees(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  let mut has_orphan = false
  for i = 0; i < doc.trees.length(); i = i + 1 {
    if !state.rendered_trees[i] {
      has_orphan = true
      break
    }
  }
  if !has_orphan {
    return
  }
  buf.write_string("<section class=\"ev-trees\" aria-label=\"Diagrams\">")
  for i = 0; i < doc.trees.length(); i = i + 1 {
    if !state.rendered_trees[i] {
      state.rendered_trees[i] = true
      render_tree_block(buf, doc.trees[i], state)
    }
  }
  buf.write_string("</section>")
}

///|
/// Renders a validated `DocumentIR` into a single self-contained Zero-JS HTML5
/// document with strict `<meta>` CSP hash enforcement.
pub fn render_html(doc : @ir.DocumentIR, options : @ir.RenderOptions) -> String {
  let css = builtin_stylesheet()
  let css_hash = @crypto.sha256_utf8_base64(css)
  let rendered_trees = Array::make(doc.trees.length(), false)
  let state : RenderState = { next_tree_id: 1, rendered_trees, }

  let buf = StringBuilder(capacity=css.length() + 4096)
  render_head(buf, doc.frontmatter.title, css, css_hash)
  buf.write_string("<body><div class=\"ev-page\">")
  render_header(buf, doc.frontmatter)
  buf.write_string("<main class=\"ev-main\">")
  render_tldr(buf, doc, state)
  render_sections(buf, doc, options, state)
  render_unreferenced_trees(buf, doc, state)
  buf.write_string("</main></div></body></html>")
  buf.to_string()
}
