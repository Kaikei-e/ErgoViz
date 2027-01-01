///|
/// Lifecycle status vocabulary for DocDag ADRs, supporting both the four
/// canonical Profile A states and custom corpus-defined states.
#derive(Eq, Debug)
pub(all) enum AdrStatus {
  Proposed
  Accepted
  Superseded
  Withdrawn
  Custom(String)
}

///|
/// Returns the canonical status string.
pub fn AdrStatus::as_str(self : AdrStatus) -> String {
  match self {
    Proposed => "proposed"
    Accepted => "accepted"
    Superseded => "superseded"
    Withdrawn => "withdrawn"
    Custom(s) => s
  }
}

///|
/// Parses a strict lowercase Profile A ADR status token.
pub fn AdrStatus::parse(raw : String) -> AdrStatus? {
  match raw {
    "proposed" => Some(Proposed)
    "accepted" => Some(Accepted)
    "superseded" => Some(Superseded)
    "withdrawn" => Some(Withdrawn)
    _ => None
  }
}

///|
/// Parses a status token against an explicit corpus-level allowlist, returning
/// standard variants for canonical states or `Custom(raw)` for custom states.
pub fn AdrStatus::parse_with_allowed(
  raw : String,
  allowed : Array[String],
) -> AdrStatus? {
  let mut found = false
  for item in allowed {
    if item == raw {
      found = true
      break
    }
  }
  if !found {
    return None
  }
  match AdrStatus::parse(raw) {
    Some(standard) => Some(standard)
    None => Some(Custom(raw))
  }
}

///|
/// Schema declaration for a single frontmatter field in `docdag.yaml`.
#derive(Eq, Debug)
pub(all) struct FieldSpec {
  name : String
  required : Bool
  is_list : Bool
  min_items : Int32
}

///|
/// Corpus-level ADR validation schema parsed from `docdag.yaml` or defaulted
/// to ErgoViz Profile A.
#derive(Eq, Debug)
pub(all) struct CorpusSchema {
  id_width : Int32
  status_values : Array[String]
  field_specs : Array[FieldSpec]
  edge_keys : Array[String]
  section_level : Int32
  sections_ordered : Bool
  required_sections : Array[Array[String]]
  /// True when parsed from a supplied docdag.yaml; relaxes input checks.
  from_config : Bool
}

///|
/// Returns the canonical ErgoViz Profile A corpus schema defaults.
pub fn CorpusSchema::default_profile_a() -> CorpusSchema {
  {
    id_width: 6,
    status_values: ["proposed", "accepted", "superseded", "withdrawn"],
    field_specs: [
      { name: "title", required: true, is_list: false, min_items: 0, },
      { name: "date", required: true, is_list: false, min_items: 0, },
      {
        name: "affected_components",
        required: true,
        is_list: true,
        min_items: 1,
      },
      { name: "tags", required: false, is_list: true, min_items: 0, },
    ],
    edge_keys: ["depends-on", "supersedes"],
    section_level: 2,
    sections_ordered: true,
    required_sections: [["Status"], ["Context"], ["Decision"], ["Consequences"]],
    from_config: false,
  }
}

///|
/// Frontmatter value kept as written because the compiler does not interpret it; `Raw` holds source lines of a nested value.
#derive(Eq, Debug)
pub(all) enum ExtraValue {
  Scalar(String)
  Items(Array[String])
  Raw(String)
}

///|
/// Uninterpreted frontmatter key-value entry kept as written.
#derive(Eq, Debug)
pub(all) struct ExtraField {
  key : String
  value : ExtraValue
}

///|
/// Validated DocDag ADR YAML frontmatter metadata.
#derive(Eq, Debug)
pub(all) struct Frontmatter {
  title : String
  date : String
  status : AdrStatus
  affected_components : Array[String]
  tags : Array[String]
  depends_on : Array[String]
  supersedes : Array[String]
  extra_fields : Array[ExtraField]
}

///|
/// Ordinal rating cell inside an `ev-compare` matrix, preserving source token.
#derive(Eq, Debug)
pub(all) enum CompareRating {
  Low(String)
  Mid(String)
  High(String)
  Unknown
}

///|
/// Returns the ordinal rank (`1..3`) for known ratings or `None` for `?`.
pub fn CompareRating::rank(self : CompareRating) -> Int32? {
  match self {
    Low(_) => Some(1)
    Mid(_) => Some(2)
    High(_) => Some(3)
    Unknown => None
  }
}

///|
/// Returns the original surface token (or `"?"` for `Unknown`).
pub fn CompareRating::raw_label(self : CompareRating) -> String {
  match self {
    Low(label) | Mid(label) | High(label) => label
    Unknown => "?"
  }
}

///|
/// Parses a strict `ev-compare` rating token preserving its exact spelling.
pub fn CompareRating::parse(raw : String) -> CompareRating? {
  match raw {
    "低" | "low" => Some(Low(raw))
    "中" | "mid" => Some(Mid(raw))
    "高" | "high" => Some(High(raw))
    "?" => Some(Unknown)
    _ => None
  }
}

///|
/// Named option entry in an `ev-compare` block.
#derive(Eq, Debug)
pub(all) struct CompareOption {
  key : String
  label : String
}

///|
/// Single evaluation criterion row in an `ev-compare` block.
#derive(Eq, Debug)
pub(all) struct CompareCriterion {
  name : String
  ratings : Array[CompareRating]
}

///|
/// Validated `ev-compare` decision matrix block.
#derive(Eq, Debug)
pub(all) struct CompareBlock {
  options : Array[CompareOption]
  criteria : Array[CompareCriterion]
  verdict : String
  verdict_index : Int32
  span : Span
}

///|
/// Recursive tree node inside an `ev-tree` block.
#derive(Eq, Debug)
pub(all) struct TreeNode {
  label : String
  note : String?
  children : Array[TreeNode]
}

///|
/// Validated `ev-tree` hierarchy block.
#derive(Eq, Debug)
pub(all) struct TreeBlock {
  title : String
  children : Array[TreeNode]
  span : Span
}

///|
/// Returns true iff every top-level child node has no nested children.
pub fn TreeBlock::is_flat_list(self : TreeBlock) -> Bool {
  for child in self.children {
    if !child.children.is_empty() {
      return false
    }
  }
  true
}

///|
/// Semantic node role for a step inside an `ev-flow` diagram.
#derive(Eq, Debug)
pub(all) enum FlowStepKind {
  Step
  Gate
  Start
  End
}

///|
/// Returns the canonical lowercase token for a `FlowStepKind`.
pub fn FlowStepKind::as_str(self : FlowStepKind) -> String {
  match self {
    Step => "step"
    Gate => "gate"
    Start => "start"
    End => "end"
  }
}

///|
/// Parses a strict lowercase `ev-flow` step kind token.
pub fn FlowStepKind::parse(raw : String) -> FlowStepKind? {
  match raw {
    "step" => Some(Step)
    "gate" => Some(Gate)
    "start" => Some(Start)
    "end" => Some(End)
    _ => None
  }
}

///|
/// Reversibility or control zone classification for an `ev-flow` step.
#derive(Eq, Debug)
pub(all) enum FlowZone {
  Reversible
  Gate
  Irreversible
  Neutral
}

///|
/// Returns the canonical lowercase token for a `FlowZone`.
pub fn FlowZone::as_str(self : FlowZone) -> String {
  match self {
    Reversible => "reversible"
    Gate => "gate"
    Irreversible => "irreversible"
    Neutral => "neutral"
  }
}

///|
/// Parses a strict lowercase `ev-flow` zone token.
pub fn FlowZone::parse(raw : String) -> FlowZone? {
  match raw {
    "reversible" => Some(Reversible)
    "gate" => Some(Gate)
    "irreversible" => Some(Irreversible)
    "neutral" => Some(Neutral)
    _ => None
  }
}

///|
/// Named swimlane definition inside an `ev-flow` block.
#derive(Eq, Debug)
pub(all) struct FlowLane {
  id : String
  label : String
}

///|
/// Single stage or decision gate node inside an `ev-flow` block.
#derive(Eq, Debug)
pub(all) struct FlowStep {
  id : String
  label : String
  lane : String?
  note : String?
  kind : FlowStepKind
  zone : FlowZone
}

///|
/// Directed transition edge between two declared steps in an `ev-flow` block.
#derive(Eq, Debug)
pub(all) struct FlowEdge {
  from : String
  to : String
  label : String?
}

///|
/// Validated `ev-flow` staged transition and swimlane diagram block.
#derive(Eq, Debug)
pub(all) struct FlowBlock {
  title : String
  lanes : Array[FlowLane]
  steps : Array[FlowStep]
  edges : Array[FlowEdge]
  span : Span
}

///|
/// Semantic visual tone for `ev-metrics` breakdown segments and bars.
#derive(Eq, Debug)
pub(all) enum MetricTone {
  Ok
  Warn
  Danger
  Accent
  Neutral
}

///|
/// Returns the canonical lowercase token for a `MetricTone`.
pub fn MetricTone::as_str(self : MetricTone) -> String {
  match self {
    Ok => "ok"
    Warn => "warn"
    Danger => "danger"
    Accent => "accent"
    Neutral => "neutral"
  }
}

///|
/// Parses a strict lowercase `ev-metrics` tone token.
pub fn MetricTone::parse(raw : String) -> MetricTone? {
  match raw {
    "ok" => Some(Ok)
    "warn" => Some(Warn)
    "danger" => Some(Danger)
    "accent" => Some(Accent)
    "neutral" => Some(Neutral)
    _ => None
  }
}

///|
/// Single segment in an `ev-metrics` stacked breakdown bar stored in fixed-point
/// milli-units (`value * 1000`) while preserving its raw decimal text.
#derive(Eq, Debug)
pub(all) struct BreakdownItem {
  label : String
  value_milli : Int64
  raw_value : String
  tone : MetricTone
}

///|
/// Point or interval measurement for an `ev-metrics` bar in fixed-point
/// milli-units (`Int64`) alongside original source decimal strings.
#derive(Eq, Debug)
pub(all) enum MetricBarValue {
  Single(value_milli~ : Int64, raw~ : String)
  Range(
    min_milli~ : Int64,
    max_milli~ : Int64,
    raw_min~ : String,
    raw_max~ : String,
  )
}

///|
/// Single labeled bar entry in an `ev-metrics` chart.
#derive(Eq, Debug)
pub(all) struct MetricBarItem {
  label : String
  value : MetricBarValue
  note : String?
  tone : MetricTone
}

///|
/// Optional threshold reference line marker for an `ev-metrics` chart.
#derive(Eq, Debug)
pub(all) struct MetricThreshold {
  value_milli : Int64
  raw_value : String
  label : String?
}

///|
/// Validated `ev-metrics` stacked breakdown and bar chart block.
#derive(Eq, Debug)
pub(all) struct MetricsBlock {
  title : String
  unit : String?
  breakdown : Array[BreakdownItem]
  bars : Array[MetricBarItem]
  threshold : MetricThreshold?
  span : Span
}

///|
/// Inline Markdown and DocDag reference elements.
#derive(Eq, Debug)
pub(all) enum Inline {
  Text(String)
  Code(String)
  Strong(Array[Inline])
  Emphasis(Array[Inline])
  Link(text~ : Array[Inline], url~ : String)
  AdrRef(String)
  LabeledAdrRef(id~ : String, label~ : String)
}

///|
/// Single item inside a bullet or ordered list, holding inline content and any
/// nested child blocks (sub-lists, tables, code fences, `ev-*` blocks, or
/// continuation paragraphs).
#derive(Eq, Debug)
pub(all) struct ListItem {
  inlines : Array[Inline]
  children : Array[Block]
}

///|
/// Constructs a leaf list item with no nested child blocks.
pub fn ListItem::simple(inlines : Array[Inline]) -> ListItem {
  { inlines, children: [], }
}

///|
/// Structured Markdown and typed `ev-*` block elements.
#derive(Eq, Debug)
pub(all) enum Block {
  Heading(level~ : Int32, text~ : Array[Inline], raw_text~ : String)
  Paragraph(Array[Inline])
  BulletList(Array[ListItem])
  OrderedList(Array[ListItem])
  CodeBlock(lang~ : String, code~ : String)
  Table(headers~ : Array[Array[Inline]], rows~ : Array[Array[Array[Inline]]])
  Compare(CompareBlock)
  Tree(TreeBlock)
  Flow(FlowBlock)
  Metrics(MetricsBlock)
}

///|
/// Canonical ADR H2 section classification.
#derive(Eq, Debug)
pub(all) enum SectionKind {
  Status
  Context
  Decision
  Consequences
  Evidence
  Alternatives
  Related
  Other(String)
}

///|
/// Top-level H2 section containing ordered document blocks.
#derive(Eq, Debug)
pub(all) struct Section {
  kind : SectionKind
  heading : String
  blocks : Array[Block]
}

///|
/// Non-blocking Plane 2 audit signal for a weak, low, or unknown verdict cell.
#derive(Eq, Debug)
pub(all) struct WeakCellSignal {
  compare_index : Int32
  criterion_index : Int32
  criterion_name : String
  verdict_rating : CompareRating
  reason : String
}

///|
/// Non-blocking Plane 2 audit signal when a verdict scores highest on every
/// criterion while `Cons / Tradeoffs` is empty.
#derive(Eq, Debug)
pub(all) struct UncriticalVerdictSignal {
  compare_index : Int32
  verdict_key : String
  verdict_label : String
}

///|
/// Deterministic Plane 2 audit summary derived purely from document structure.
#derive(Eq, Debug)
pub(all) struct AuditSummary {
  weak_cells : Array[WeakCellSignal]
  uncritical_verdicts : Array[UncriticalVerdictSignal]
  unknown_cell_count : Int32
  has_cons_tradeoffs : Bool
}

///|
/// Canonical immutable intermediate representation of a validated ADR document.
#derive(Eq, Debug)
pub(all) struct DocumentIR {
  frontmatter : Frontmatter
  doc_title_h1 : String?
  sections : Array[Section]
  compares : Array[CompareBlock]
  trees : Array[TreeBlock]
  flows : Array[FlowBlock]
  metrics : Array[MetricsBlock]
  unknowns : Array[Block]
  unknown_items : Array[String]
  revisit_thresholds : Array[Block]
  pros : Array[Block]
  cons_tradeoffs : Array[Block]
  risks : Array[Block]
  adr_refs : Array[String]
  /// Bracketed tokens such as `[[PM-2026-009]]` kept as literal text because they are not ADR IDs (deduplicated, sorted).
  literal_refs : Array[String]
  audit : AuditSummary
}
