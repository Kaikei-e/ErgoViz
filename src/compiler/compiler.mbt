///|
/// Layer 1: Parses and validates a single DocDag Profile A ADR document under
/// the Two-Plane Contract (Plane 1 fail-closed, Plane 2 fail-open).
pub fn parse_and_validate(
  source : String,
) -> Result[@ir.DocumentIR, Array[@ir.Diagnostic]] {
  @validate.parse_and_validate(source)
}

///|
/// Layer 2: Renders a validated `DocumentIR` into a single self-contained
/// Zero-JS HTML5 document with strict `<meta>` CSP hash enforcement.
pub fn render_html(doc : @ir.DocumentIR, options : @ir.RenderOptions) -> String {
  @render.render_html(doc, options)
}

///|
/// Compiles a single DocDag Profile A ADR document into deterministic Zero-JS
/// HTML5.
///
/// Runs Layer 1 validation first; if any Plane 1 structural error is detected,
/// returns `Err(diagnostics)` without generating any HTML.
pub fn compile(
  source : String,
  options : @ir.RenderOptions,
) -> Result[String, Array[@ir.Diagnostic]] {
  match parse_and_validate(source) {
    Ok(doc) => Ok(render_html(doc, options))
    Err(diags) => Err(diags)
  }
}
