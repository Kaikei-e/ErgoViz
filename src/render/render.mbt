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
fn render_chip_group(
  buf : StringBuilder,
  aria_label : String,
  group_label : String,
  chip_class : String,
  items : Array[String],
  as_adr_ref : Bool,
  show_label~ : Bool = true,
) -> Unit {
  buf.write_string("<span class=\"ev-chip-group\" aria-label=\"")
  write_escaped_attr(buf, aria_label)
  buf.write_string("\">")
  if show_label {
    buf.write_string("<span class=\"ev-chip-label\">")
    write_escaped_text(buf, group_label)
    buf.write_string(":</span> ")
  }
  for i, item in items {
    if i > 0 {
      buf.write_string(", ")
    }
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
  buf.write_string("</span>")
}

///|
fn render_meta_group(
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
  buf.write_string("<span class=\"ev-meta-sep\" aria-hidden=\"true\">·</span>")
  render_chip_group(buf, aria_label, group_label, chip_class, items, as_adr_ref)
}

///|
fn render_compact_meta_group(
  buf : StringBuilder,
  aria_label : String,
  group_label : String,
  chip_class : String,
  items : Array[String],
  expand_all : Bool,
) -> Unit {
  if items.is_empty() {
    return
  }
  if items.length() <= 6 {
    render_meta_group(buf, aria_label, group_label, chip_class, items, true)
    return
  }
  buf.write_string("<span class=\"ev-meta-sep\" aria-hidden=\"true\">·</span>")
  if expand_all {
    buf.write_string("<details class=\"ev-meta-more\" open><summary>")
  } else {
    buf.write_string("<details class=\"ev-meta-more\"><summary>")
  }
  write_escaped_text(buf, group_label)
  buf.write_string(": ")
  buf.write_string(items.length().to_string())
  buf.write_string(" ADRs</summary>")
  render_chip_group(
    buf,
    aria_label,
    group_label,
    chip_class,
    items,
    true,
    show_label=false,
  )
  buf.write_string("</details>")
}

///|
fn render_telemetry_item(
  buf : StringBuilder,
  label : String,
  count : Int32,
  with_sep : Bool,
) -> Unit {
  if with_sep {
    buf.write_string(
      "<span class=\"ev-meta-sep\" aria-hidden=\"true\">·</span>",
    )
  }
  buf.write_string("<span class=\"ev-telemetry-item\">")
  write_escaped_text(buf, label)
  buf.write_string(": <strong>")
  buf.write_string(count.to_string())
  buf.write_string("</strong></span>")
}

///|
fn render_header_with_options(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  ref_count : Int32,
  expand_all : Bool,
) -> Unit {
  let fm = doc.frontmatter
  let total_unknowns = doc.unknown_items.length() + doc.audit.unknown_cell_count

  buf.write_string(
    "<header class=\"ev-header\"><div class=\"ev-header-inner\"><h1 class=\"ev-title\">",
  )
  write_escaped_text(buf, fm.title)
  buf.write_string(
    "</h1><div class=\"ev-meta-bar\"><span class=\"ev-badge-status ",
  )
  buf.write_string(status_css_class(fm.status))
  buf.write_string("\">")
  write_escaped_text(buf, fm.status.as_str())
  buf.write_string("</span><time class=\"ev-date\" datetime=\"")
  write_escaped_attr(buf, fm.date)
  buf.write_string("\">")
  write_escaped_text(buf, fm.date)
  buf.write_string("</time>")
  render_meta_group(
    buf,
    "Affected components",
    "Components",
    "ev-chip-component",
    fm.affected_components,
    false,
  )
  render_meta_group(buf, "Tags", "Tags", "ev-chip-tag", fm.tags, false)
  render_compact_meta_group(
    buf,
    "Depends on",
    "Depends on",
    "ev-chip-ref",
    fm.depends_on,
    expand_all,
  )
  render_compact_meta_group(
    buf,
    "Supersedes",
    "Supersedes",
    "ev-chip-ref ev-chip-supersedes",
    fm.supersedes,
    expand_all,
  )
  buf.write_string("</div><p class=\"ev-telemetry\">")
  render_telemetry_item(buf, "Unknowns", total_unknowns, false)
  render_telemetry_item(buf, "Refs", ref_count, true)
  render_telemetry_item(buf, "Sections", doc.sections.length(), true)
  if !doc.compares.is_empty() {
    render_telemetry_item(buf, "Compares", doc.compares.length(), true)
  }
  if !doc.flows.is_empty() {
    render_telemetry_item(buf, "Flows", doc.flows.length(), true)
  }
  if !doc.metrics.is_empty() {
    render_telemetry_item(buf, "Metrics", doc.metrics.length(), true)
  }
  buf.write_string("</p></div></header>")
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
  let has_unknowns = total_unknowns > 0
  let has_verdict = !doc.compares.is_empty()
  let has_revisit = !doc.revisit_thresholds.is_empty()
  if !has_unknowns && !has_verdict && !has_revisit {
    return
  }

  buf.write_string(
    "<section class=\"ev-tldr\" aria-label=\"Decision Summary\"><div class=\"ev-tldr-grid\">",
  )

  // Card 1: High-salience Unknowns summary (emitted only when unknowns > 0)
  if has_unknowns {
    buf.write_string(
      "<div class=\"ev-card ev-unknowns-card ev-unknowns-active\"><div class=\"ev-card-header\"><h3 class=\"ev-card-title\">Unknowns</h3><span class=\"ev-count-badge\">",
    )
    buf.write_string(total_unknowns.to_string())
    buf.write_string("</span></div><div class=\"ev-card-body\">")

    if !doc.unknowns.is_empty() {
      for block in doc.unknowns {
        render_block(buf, block, state, false, false)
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
    } else {
      render_unknown_cells_note(buf, doc.audit.unknown_cell_count)
    }
    buf.write_string("</div></div>")
  }

  // Card 2: Compact verdict summary when ev-compare matrices exist
  if has_verdict {
    buf.write_string(
      "<div class=\"ev-card ev-verdict-card\"><div class=\"ev-card-header\"><h3 class=\"ev-card-title\">Verdict</h3>",
    )
    if doc.compares.length() > 1 {
      buf.write_string("<span class=\"ev-count-badge\">")
      buf.write_string(doc.compares.length().to_string())
      buf.write_string("</span>")
    }
    buf.write_string("</div><div class=\"ev-card-body\">")
    for compare_idx, cmp in doc.compares {
      let label = compare_verdict_label(cmp)
      buf.write_string("<p class=\"ev-verdict-line\">Recommended: <strong>")
      write_escaped_text(buf, label)
      buf.write_string("</strong></p>")
      let weak_count = count_weak_for_compare(state, compare_idx)
      if weak_count > 0 {
        buf.write_string("<p class=\"ev-verdict-weak-note\">")
        buf.write_string(weak_count.to_string())
        if weak_count == 1 {
          buf.write_string(
            " weak or unknown verdict criterion flagged in Alternatives.</p>",
          )
        } else {
          buf.write_string(
            " weak or unknown verdict criteria flagged in Alternatives.</p>",
          )
        }
      } else {
        match find_uncritical_verdict(state, compare_idx) {
          Some(sig) => {
            let sig_label = if sig.verdict_label.is_empty() {
              label
            } else {
              sig.verdict_label
            }
            buf.write_string(
              "<p class=\"ev-audit-notice ev-verdict-audit\" role=\"note\"><strong>Audit note:</strong> \"",
            )
            write_escaped_text(buf, sig_label)
            buf.write_string(
              "\" scores highest on all criteria while Cons / Tradeoffs is empty.</p>",
            )
          }
          None => ()
        }
      }
    }
    buf.write_string("</div></div>")
  }

  // Card 3: Compact Revisit Threshold summary when present
  if has_revisit {
    buf.write_string(
      "<div class=\"ev-card ev-revisit-card\"><div class=\"ev-card-header\"><h3 class=\"ev-card-title\">Revisit Threshold</h3></div><div class=\"ev-card-body\">",
    )
    for block in doc.revisit_thresholds {
      render_block(buf, block, state, false, false)
    }
    buf.write_string("</div></div>")
  }

  buf.write_string("</div></section>")
}

///|
fn has_section_kind(doc : @ir.DocumentIR, target : @ir.SectionKind) -> Bool {
  for sec in doc.sections {
    if sec.kind == target {
      return true
    }
  }
  false
}

///|
fn is_other_section(sec : @ir.Section) -> Bool {
  match sec.kind {
    @ir.SectionKind::Other(_) => true
    _ => false
  }
}

///|
fn index_overview_blocks(
  blocks : Array[@ir.Block],
  flows : Map[String, Array[@ir.FlowBlock]],
  trees : Map[String, Array[@ir.TreeBlock]],
) -> Unit {
  for block in blocks {
    match block {
      @ir.Block::Flow(flow) => push_span_bucket(flows, flow.span, flow)
      @ir.Block::Tree(tree) => push_span_bucket(trees, tree.span, tree)
      @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
        for item in items {
          index_overview_blocks(item.children, flows, trees)
        }
      _ => ()
    }
  }
}

///|
fn index_metrics_blocks(
  blocks : Array[@ir.Block],
  metrics : Map[String, Array[@ir.MetricsBlock]],
) -> Unit {
  for block in blocks {
    match block {
      @ir.Block::Metrics(mb) => push_span_bucket(metrics, mb.span, mb)
      @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
        for item in items {
          index_metrics_blocks(item.children, metrics)
        }
      _ => ()
    }
  }
}

///|
priv struct RailSection {
  anchor_id : String
  section_index : Int32
  heading : String
  h3_headings : Array[String]
}

///|
fn collect_h3_headings(blocks : Array[@ir.Block], out : Array[String]) -> Unit {
  for block in blocks {
    match block {
      @ir.Block::Heading(level~, text~, raw_text~) =>
        if level == 3 {
          let label = if text.is_empty() {
            raw_text
          } else {
            inlines_plain_string(text)
          }
          out.push(label)
        }
      @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
        for item in items {
          collect_h3_headings(item.children, out)
        }
      _ => ()
    }
  }
}

///|
fn push_rail_section(
  rail : Array[RailSection],
  sec : @ir.Section,
  section_index : Int32,
) -> Unit {
  let h3_headings : Array[String] = []
  collect_h3_headings(sec.blocks, h3_headings)
  rail.push({
    anchor_id: section_anchor_id(section_index),
    section_index,
    heading: sec.heading,
    h3_headings,
  })
}

///|
fn render_rail(buf : StringBuilder, rail : Array[RailSection]) -> Unit {
  let mut total_links : Int32 = 0
  for entry in rail {
    total_links += 1 + entry.h3_headings.length()
  }
  if total_links < 2 {
    return
  }
  buf.write_string(
    "<nav class=\"ev-rail\" aria-label=\"On this lens\"><p class=\"ev-rail-title\">On this lens</p><ol class=\"ev-rail-list\">",
  )
  for entry in rail {
    buf.write_string("<li><a href=\"#")
    buf.write_string(entry.anchor_id)
    buf.write_string("\">")
    write_escaped_text(buf, entry.heading)
    buf.write_string("</a>")
    if !entry.h3_headings.is_empty() {
      buf.write_string("<ol>")
      for h_idx, h_text in entry.h3_headings {
        buf.write_string("<li><a href=\"#")
        buf.write_string(heading_anchor_id(entry.section_index, h_idx + 1))
        buf.write_string("\">")
        write_escaped_text(buf, h_text)
        buf.write_string("</a></li>")
      }
      buf.write_string("</ol>")
    }
    buf.write_string("</li>")
  }
  buf.write_string("</ol></nav>")
}

///|
fn render_inline_section_anchored(
  buf : StringBuilder,
  sec : @ir.Section,
  section_index : Int32,
  state : RenderState,
  extra_cls : String,
  omit_hoisted_compare_ref~ : Bool = false,
) -> Unit {
  buf.write_string("<article class=\"ev-lens-section")
  if !extra_cls.is_empty() {
    buf.write_char(' ')
    buf.write_string(extra_cls)
  }
  buf.write_string("\"><h3 class=\"ev-lens-section-heading\"")
  if section_index > 0 {
    buf.write_string(" id=\"")
    buf.write_string(section_anchor_id(section_index))
    buf.write_char('"')
  }
  buf.write_char('>')
  write_escaped_text(buf, sec.heading)
  buf.write_string("</h3>")
  if sec.blocks.is_empty() {
    buf.write_string("<p class=\"ev-empty-notice\">No details recorded.</p>")
  } else {
    buf.write_string("<div class=\"ev-lens-section-body\">")
    if section_index > 0 {
      render_section_blocks_with_anchors(
        buf,
        sec.blocks,
        section_index,
        state,
        true,
        omit_hoisted_compare_ref,
      )
    } else {
      for block in sec.blocks {
        render_block(buf, block, state, true, omit_hoisted_compare_ref)
      }
    }
    buf.write_string("</div>")
  }
  buf.write_string("</article>")
}

///|
fn render_lens_overview(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  dep_ref_count : Int32,
  has_lens_2 : Bool,
  has_lens_3 : Bool,
  has_lens_4 : Bool,
  state : RenderState,
) -> Unit {
  let rail : Array[RailSection] = []
  let dmap_entries = collect_decision_map(doc)
  buf.write_string(
    "<section class=\"ev-panel ev-panel-1\" id=\"ev-panel-1\" aria-labelledby=\"ev-tab-1\"><h2 class=\"ev-panel-heading\">Overview &amp; Flow</h2><div class=\"ev-lens-layout\"><div class=\"ev-lens-main\">",
  )
  render_kpi_strip(
    buf, doc, dmap_entries, dep_ref_count, has_lens_2, has_lens_3, has_lens_4,
  )
  render_tldr(buf, doc, state)
  if !dmap_entries.is_empty() {
    rail.push({
      anchor_id: "ev-dmap",
      section_index: 0,
      heading: "Decision map",
      h3_headings: [],
    })
    render_decision_map(buf, dmap_entries)
  }

  let has_decision = has_section_kind(doc, @ir.SectionKind::Decision)
  let inline_flows : Map[String, Array[@ir.FlowBlock]] = Map([])
  let inline_trees : Map[String, Array[@ir.TreeBlock]] = Map([])
  if !doc.flows.is_empty() || !doc.trees.is_empty() {
    for sec in doc.sections {
      match sec.kind {
        @ir.SectionKind::Status | @ir.SectionKind::Decision =>
          index_overview_blocks(sec.blocks, inline_flows, inline_trees)
        @ir.SectionKind::Other(_) =>
          if !has_decision {
            index_overview_blocks(sec.blocks, inline_flows, inline_trees)
          }
        _ => ()
      }
    }
  }

  // Surface any ev-flow or ev-tree blocks not already inside inline Lens 1 sections.
  let extra_flows : Array[@ir.FlowBlock] = []
  for flow in doc.flows {
    if !span_bucket_contains(inline_flows, flow.span, flow) {
      extra_flows.push(flow)
    }
  }
  let extra_trees : Array[@ir.TreeBlock] = []
  for tree in doc.trees {
    if !span_bucket_contains(inline_trees, tree.span, tree) {
      extra_trees.push(tree)
    }
  }
  if !extra_flows.is_empty() || !extra_trees.is_empty() {
    buf.write_string(
      "<div class=\"ev-spotlight-diagrams\" aria-label=\"Spotlight diagrams\">",
    )
    for flow in extra_flows {
      render_flow_block(buf, flow, state)
    }
    for tree in extra_trees {
      render_tree_block(buf, tree, state)
    }
    buf.write_string("</div>")
  }

  let mut rendered_any_decision = false
  for idx, sec in doc.sections {
    let sec_num = idx + 1
    match sec.kind {
      @ir.SectionKind::Status =>
        if !sec.blocks.is_empty() {
          push_rail_section(rail, sec, sec_num)
          render_inline_section_anchored(
            buf, sec, sec_num, state, "ev-status-strip",
          )
        }
      @ir.SectionKind::Decision => {
        rendered_any_decision = true
        push_rail_section(rail, sec, sec_num)
        render_inline_section_anchored(buf, sec, sec_num, state, "")
      }
      _ => ()
    }
  }
  if !rendered_any_decision {
    let mut rendered_other = false
    for idx, sec in doc.sections {
      if is_other_section(sec) {
        let sec_num = idx + 1
        rendered_other = true
        push_rail_section(rail, sec, sec_num)
        render_inline_section_anchored(buf, sec, sec_num, state, "")
      }
    }
    if !rendered_other && !doc.sections.is_empty() {
      buf.write_string(
        "<p class=\"ev-empty-notice\">Select another review lens above or open Graph &amp; Full Text to read all sections.</p>",
      )
    }
  }
  buf.write_string("</div>")
  render_rail(buf, rail)
  buf.write_string("</div></section>")
}

///|
fn render_lens_alternatives(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  let rail : Array[RailSection] = []
  buf.write_string(
    "<section class=\"ev-panel ev-panel-2\" id=\"ev-panel-2\" aria-labelledby=\"ev-tab-2\"><h2 class=\"ev-panel-heading\">Alternatives</h2><div class=\"ev-lens-layout\"><div class=\"ev-lens-main\">",
  )
  if !doc.compares.is_empty() {
    buf.write_string("<div class=\"ev-compare-stack\">")
    for compare_idx, cmp in doc.compares {
      render_compare_block(buf, cmp, compare_idx, state)
    }
    buf.write_string("</div>")
  }
  for idx, sec in doc.sections {
    if sec.kind == @ir.SectionKind::Alternatives {
      let sec_num = idx + 1
      push_rail_section(rail, sec, sec_num)
      render_alternatives_section(buf, sec, sec_num, state)
    }
  }
  buf.write_string("</div>")
  render_rail(buf, rail)
  buf.write_string("</div></section>")
}

///|
fn render_quad_blocks(
  buf : StringBuilder,
  blocks : Array[@ir.Block],
  state : RenderState,
) -> Unit {
  if blocks.is_empty() {
    buf.write_string("<p class=\"ev-empty-notice\">None recorded.</p>")
  } else {
    for block in blocks {
      render_block(buf, block, state, false, false)
    }
  }
}

///|
fn render_lens_tradeoffs(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  options : @ir.RenderOptions,
  state : RenderState,
) -> Unit {
  let rail : Array[RailSection] = []
  let has_structured = !doc.pros.is_empty() ||
    !doc.cons_tradeoffs.is_empty() ||
    !doc.risks.is_empty() ||
    !doc.unknowns.is_empty() ||
    !doc.unknown_items.is_empty() ||
    !doc.revisit_thresholds.is_empty()

  buf.write_string(
    "<section class=\"ev-panel ev-panel-3\" id=\"ev-panel-3\" aria-labelledby=\"ev-tab-3\"><h2 class=\"ev-panel-heading\">Tradeoffs &amp; Unknowns</h2><div class=\"ev-lens-layout\"><div class=\"ev-lens-main\">",
  )
  if has_structured {
    // Keep the checkbox as a direct preceding sibling of toolbar and quad-grid
    // so pure-CSS general-sibling selectors drive the spotlight toggle.
    buf.write_string(
      "<input type=\"checkbox\" id=\"ev-spotlight-unknowns\" class=\"ev-spotlight-input\">",
    )
    buf.write_string(
      "<div class=\"ev-panel-toolbar\"><p class=\"ev-panel-note\">Compare gains, losses, accepted risks, and open verification gates.</p><label for=\"ev-spotlight-unknowns\" class=\"ev-spotlight-toggle\"><span class=\"ev-switch-track\" aria-hidden=\"true\"><span class=\"ev-switch-thumb\"></span></span><span>Spotlight unknowns &amp; gates</span></label></div>",
    )
    buf.write_string("<div class=\"ev-quad-grid\">")

    // Q1: Gains / Pros
    buf.write_string(
      "<div class=\"ev-quad ev-quad-gains ev-quad-dim\"><h3 class=\"ev-quad-title\">Gains / Pros</h3><div class=\"ev-quad-body\">",
    )
    render_quad_blocks(buf, doc.pros, state)
    buf.write_string("</div></div>")

    // Q2: Losses / Cons & Tradeoffs
    buf.write_string(
      "<div class=\"ev-quad ev-quad-losses ev-quad-dim\"><h3 class=\"ev-quad-title\">Losses / Cons &amp; Tradeoffs</h3><div class=\"ev-quad-body\">",
    )
    render_quad_blocks(buf, doc.cons_tradeoffs, state)
    buf.write_string("</div></div>")

    // Q3: Accepted Risks
    buf.write_string(
      "<div class=\"ev-quad ev-quad-risks ev-quad-focus\"><h3 class=\"ev-quad-title\">Accepted Risks</h3><div class=\"ev-quad-body\">",
    )
    render_quad_blocks(buf, doc.risks, state)
    buf.write_string("</div></div>")

    // Q4: Unknowns & Verification Gates
    buf.write_string(
      "<div class=\"ev-quad ev-quad-unknowns ev-quad-focus\"><h3 class=\"ev-quad-title\">Unknowns &amp; Verification Gates</h3><div class=\"ev-quad-body\">",
    )
    let has_q4_unknowns = !doc.unknowns.is_empty() ||
      !doc.unknown_items.is_empty() ||
      doc.audit.unknown_cell_count > 0
    if !doc.unknowns.is_empty() {
      for block in doc.unknowns {
        render_block(buf, block, state, false, false)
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
    }
    if !doc.revisit_thresholds.is_empty() {
      buf.write_string(
        "<div class=\"ev-quad-gates\"><h4 class=\"ev-quad-subtitle\">Revisit Threshold &amp; Gates</h4>",
      )
      for block in doc.revisit_thresholds {
        render_block(buf, block, state, false, false)
      }
      buf.write_string("</div>")
    }
    if !has_q4_unknowns && doc.revisit_thresholds.is_empty() {
      buf.write_string("<p class=\"ev-empty-notice\">None recorded.</p>")
    }
    buf.write_string("</div></div></div>")

    for idx, sec in doc.sections {
      if sec.kind == @ir.SectionKind::Consequences && !sec.blocks.is_empty() {
        let sec_num = idx + 1
        push_rail_section(rail, sec, sec_num)
        if options.expand_all {
          buf.write_string("<details class=\"ev-conseq-full\" open>")
        } else {
          buf.write_string("<details class=\"ev-conseq-full\">")
        }
        buf.write_string("<summary class=\"ev-conseq-summary\" id=\"")
        buf.write_string(section_anchor_id(sec_num))
        buf.write_string("\">Full prose: ")
        write_escaped_text(buf, sec.heading)
        buf.write_string("</summary><div class=\"ev-section-body\">")
        render_section_blocks_with_anchors(
          buf,
          sec.blocks,
          sec_num,
          state,
          true,
          false,
        )
        buf.write_string("</div></details>")
      }
    }
  } else {
    for idx, sec in doc.sections {
      if sec.kind == @ir.SectionKind::Consequences {
        let sec_num = idx + 1
        push_rail_section(rail, sec, sec_num)
        render_inline_section_anchored(buf, sec, sec_num, state, "")
      }
    }
  }
  buf.write_string("</div>")
  render_rail(buf, rail)
  buf.write_string("</div></section>")
}

///|
fn render_lens_evidence(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  let rail : Array[RailSection] = []
  buf.write_string(
    "<section class=\"ev-panel ev-panel-4\" id=\"ev-panel-4\" aria-labelledby=\"ev-tab-4\"><h2 class=\"ev-panel-heading\">Evidence &amp; Context</h2><div class=\"ev-lens-layout\"><div class=\"ev-lens-main\">",
  )
  let inline_metrics : Map[String, Array[@ir.MetricsBlock]] = Map([])
  if !doc.metrics.is_empty() {
    for sec in doc.sections {
      match sec.kind {
        @ir.SectionKind::Evidence | @ir.SectionKind::Context =>
          index_metrics_blocks(sec.blocks, inline_metrics)
        _ => ()
      }
    }
  }
  let extra_metrics : Array[@ir.MetricsBlock] = []
  for mb in doc.metrics {
    if !span_bucket_contains(inline_metrics, mb.span, mb) {
      extra_metrics.push(mb)
    }
  }
  if !extra_metrics.is_empty() {
    buf.write_string("<div class=\"ev-metrics-spotlight\">")
    for mb in extra_metrics {
      render_metrics_block(buf, mb, state)
    }
    buf.write_string("</div>")
  }
  for idx, sec in doc.sections {
    if sec.kind == @ir.SectionKind::Evidence {
      let sec_num = idx + 1
      push_rail_section(rail, sec, sec_num)
      render_evidence_section(buf, sec, sec_num, state)
    }
  }
  for idx, sec in doc.sections {
    if sec.kind == @ir.SectionKind::Context {
      let sec_num = idx + 1
      push_rail_section(rail, sec, sec_num)
      render_inline_section_anchored(buf, sec, sec_num, state, "")
    }
  }
  buf.write_string("</div>")
  render_rail(buf, rail)
  buf.write_string("</div></section>")
}

///|
fn render_sections_archive(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  options : @ir.RenderOptions,
  state : RenderState,
) -> Unit {
  if doc.sections.is_empty() {
    return
  }
  buf.write_string(
    "<section class=\"ev-sections\" aria-label=\"ADR Details\"><h3 class=\"ev-archive-heading\">Source Archive</h3>",
  )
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
        render_block(buf, block, state, false, false)
      }
    }
    buf.write_string("</div></details>")
  }
  buf.write_string("</section>")
}

///|
fn render_lens_graph_and_archive(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  refs : Array[@layout.DepNodeInput],
  options : @ir.RenderOptions,
  state : RenderState,
) -> Unit {
  let rail : Array[RailSection] = []
  buf.write_string(
    "<section class=\"ev-panel ev-panel-5\" id=\"ev-panel-5\" aria-labelledby=\"ev-tab-5\"><h2 class=\"ev-panel-heading\">Graph &amp; Full Text</h2><div class=\"ev-lens-layout\"><div class=\"ev-lens-main\">",
  )
  render_dep_graph(buf, doc, refs, state)
  let edge_roles = build_frontmatter_edge_roles(doc)
  for idx, sec in doc.sections {
    if sec.kind == @ir.SectionKind::Related {
      let sec_num = idx + 1
      push_rail_section(rail, sec, sec_num)
      render_related_section(buf, sec, sec_num, edge_roles, state)
    }
  }
  render_sections_archive(buf, doc, options, state)
  if refs.is_empty() && doc.sections.is_empty() {
    buf.write_string(
      "<p class=\"ev-empty-notice\">No related ADR references or sections recorded.</p>",
    )
  }
  buf.write_string("</div>")
  render_rail(buf, rail)
  buf.write_string("</div></section>")
}

///|
fn write_lens_radio(
  buf : StringBuilder,
  id : String,
  is_checked : Bool,
) -> Unit {
  buf.write_string("<input type=\"radio\" id=\"")
  buf.write_string(id)
  buf.write_string("\" name=\"ev-lens\" class=\"ev-lens-input\"")
  if is_checked {
    buf.write_string(" checked")
  }
  buf.write_char('>')
}

///|
fn write_lens_tab(
  buf : StringBuilder,
  for_id : String,
  tab_id : String,
  label : String,
) -> Unit {
  buf.write_string("<label class=\"ev-lens-tab\" for=\"")
  buf.write_string(for_id)
  buf.write_string("\" id=\"")
  buf.write_string(tab_id)
  buf.write_string("\">")
  write_escaped_text(buf, label)
  buf.write_string("</label>")
}

///|
/// Renders a validated `DocumentIR` into a single self-contained Zero-JS HTML5
/// document with strict `<meta>` CSP hash enforcement and a pure-CSS 5-lens
/// review console.
pub fn render_html(doc : @ir.DocumentIR, options : @ir.RenderOptions) -> String {
  let css = builtin_stylesheet()
  let css_hash = @crypto.sha256_utf8_base64(css)
  let lang = detect_document_lang(doc)
  let dep_refs = collect_dep_nodes(doc)
  let state = RenderState::new(doc)

  let has_lens_2 = !doc.compares.is_empty() ||
    has_section_kind(doc, @ir.SectionKind::Alternatives)
  let has_lens_3 = has_section_kind(doc, @ir.SectionKind::Consequences) ||
    !doc.pros.is_empty() ||
    !doc.cons_tradeoffs.is_empty() ||
    !doc.risks.is_empty() ||
    !doc.unknowns.is_empty() ||
    !doc.unknown_items.is_empty() ||
    !doc.revisit_thresholds.is_empty()
  let has_lens_4 = !doc.metrics.is_empty() ||
    has_section_kind(doc, @ir.SectionKind::Evidence) ||
    has_section_kind(doc, @ir.SectionKind::Context)

  let buf = StringBuilder(capacity=css.length() + 8192)
  render_head(buf, lang, doc.frontmatter.title, css, css_hash)
  if options.expand_all {
    buf.write_string("<body><div class=\"ev-console ev-console-expanded\">")
  } else {
    buf.write_string("<body><div class=\"ev-console\">")
  }

  // Native radio inputs placed directly inside .ev-console before both the tab
  // bar wrapper and the lens panels for pure-CSS general-sibling switching.
  write_lens_radio(buf, "ev-lens-1", true)
  if has_lens_2 {
    write_lens_radio(buf, "ev-lens-2", false)
  }
  if has_lens_3 {
    write_lens_radio(buf, "ev-lens-3", false)
  }
  if has_lens_4 {
    write_lens_radio(buf, "ev-lens-4", false)
  }
  write_lens_radio(buf, "ev-lens-5", false)

  render_header_with_options(buf, doc, dep_refs.length(), options.expand_all)

  buf.write_string(
    "<div class=\"ev-lens-bar-wrap\"><nav class=\"ev-lens-bar\" aria-label=\"Review lenses\">",
  )
  write_lens_tab(buf, "ev-lens-1", "ev-tab-1", "Overview & Flow")
  if has_lens_2 {
    write_lens_tab(buf, "ev-lens-2", "ev-tab-2", "Alternatives")
  }
  if has_lens_3 {
    write_lens_tab(buf, "ev-lens-3", "ev-tab-3", "Tradeoffs & Unknowns")
  }
  if has_lens_4 {
    write_lens_tab(buf, "ev-lens-4", "ev-tab-4", "Evidence & Context")
  }
  write_lens_tab(buf, "ev-lens-5", "ev-tab-5", "Graph & Full Text")
  buf.write_string("</nav></div>")

  buf.write_string(
    "<main class=\"ev-main ev-lens-panels\"><div class=\"ev-workpane\">",
  )
  render_lens_overview(
    buf,
    doc,
    dep_refs.length(),
    has_lens_2,
    has_lens_3,
    has_lens_4,
    state,
  )
  if has_lens_2 {
    render_lens_alternatives(buf, doc, state)
  }
  if has_lens_3 {
    render_lens_tradeoffs(buf, doc, options, state)
  }
  if has_lens_4 {
    render_lens_evidence(buf, doc, state)
  }
  render_lens_graph_and_archive(buf, doc, dep_refs, options, state)
  buf.write_string("</div></main></div></body></html>")
  buf.to_string()
}
