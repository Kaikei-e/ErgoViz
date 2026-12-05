///|
/// Parses a `docdag.yaml` configuration string into a validated `CorpusSchema`.
pub fn parse_docdag_schema(
  config_yaml : String,
) -> Result[@ir.CorpusSchema, Array[@ir.Diagnostic]] {
  @validate.parse_docdag_schema(config_yaml)
}

///|
/// Layer 1: Parses and validates a single DocDag Profile A ADR document under
/// the Two-Plane Contract (Plane 1 fail-closed, Plane 2 fail-open).
pub fn parse_and_validate(
  source : String,
) -> Result[@ir.DocumentIR, Array[@ir.Diagnostic]] {
  @validate.parse_and_validate(source)
}

///|
/// Layer 1: Parses and validates a single DocDag ADR document against an
/// explicit `CorpusSchema` under the Two-Plane Contract.
pub fn parse_and_validate_with_schema(
  source : String,
  schema : @ir.CorpusSchema,
) -> Result[@ir.DocumentIR, Array[@ir.Diagnostic]] {
  @validate.parse_and_validate_with_schema(source, schema)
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

///|
/// Compiles a single DocDag ADR document against an explicit `CorpusSchema`
/// into deterministic Zero-JS HTML5.
pub fn compile_with_schema(
  source : String,
  schema : @ir.CorpusSchema,
  options : @ir.RenderOptions,
) -> Result[String, Array[@ir.Diagnostic]] {
  match parse_and_validate_with_schema(source, schema) {
    Ok(doc) => Ok(render_html(doc, options))
    Err(diags) => Err(diags)
  }
}

///|
/// Compiles a single DocDag ADR document using an optional `docdag.yaml`
/// configuration string. When `config_yaml` is empty, defaults to ErgoViz
/// Profile A (`CorpusSchema::default_profile_a()`).
pub fn compile_with_config(
  source : String,
  config_yaml : String,
  options : @ir.RenderOptions,
) -> Result[String, Array[@ir.Diagnostic]] {
  let schema = if config_yaml.is_empty() {
    @ir.CorpusSchema::default_profile_a()
  } else {
    match parse_docdag_schema(config_yaml) {
      Ok(s) => s
      Err(diags) => return Err(diags)
    }
  }
  compile_with_schema(source, schema, options)
}
