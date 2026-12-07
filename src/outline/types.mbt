///|
/// Section-local target anchor for a heading or list item.
/// `Heading(h)` uses the 1-based ordinal of level-3 headings within a section.
/// `ListItem(b, j)` uses the 1-based index `b` of the list block within the
/// section's blocks and the 1-based item index `j` within that list.
#derive(Eq, Debug)
pub(all) enum AnchorRef {
  Heading(Int32)
  ListItem(Int32, Int32)
}

///|
pub impl Show for AnchorRef with fn output(self, logger) {
  match self {
    Heading(h) => logger.write_string("Heading(\{h})")
    ListItem(b, j) => logger.write_string("ListItem(\{b}, \{j})")
  }
}

///|
/// Explicit adoption or rejection marker extracted from an option lead.
#derive(Eq, Debug)
pub(all) enum Verdict {
  Rejected
  Adopted
  Unmarked
}

///|
pub impl Show for Verdict with fn output(self, logger) {
  match self {
    Rejected => logger.write_string("Rejected")
    Adopted => logger.write_string("Adopted")
    Unmarked => logger.write_string("Unmarked")
  }
}

///|
/// Result of splitting a list item whose leading inline is a bold lead key.
#derive(Eq, Debug)
pub(all) struct LeadSplit {
  key : String
  lead : Array[@ir.Inline]
  rest : Array[@ir.Inline]
}

///|
/// Summary entry for a single decision item (H3 or bold-lead list item) used to
/// build the decision map.
#derive(Eq, Debug)
pub(all) struct DecisionItem {
  anchor : AnchorRef
  title : String
  item_count : Int32
  refs : Array[String]
  code_count : Int32
}

///|
/// Structured option card extracted from a bold-lead list item, including an
/// optional single level of nested sub-options.
#derive(Eq, Debug)
pub(all) struct OptionItem {
  index : Int32
  title : Array[@ir.Inline]
  verdict : Verdict
  rest : Array[@ir.Inline]
  children : Array[@ir.Block]
  sub_options : Array[OptionItem]
}

///|
/// Top-level list block (0-based `block_index` in the section's blocks) promoted
/// into structured option cards.
#derive(Eq, Debug)
pub(all) struct OptionList {
  block_index : Int32
  ordered : Bool
  items : Array[OptionItem]
}

///|
/// Summary row for a single evidence group (H3 or bold-lead list item) used to
/// build the evidence index table.
#derive(Eq, Debug)
pub(all) struct EvidenceGroup {
  anchor : AnchorRef
  title : String
  item_count : Int32
  code_refs : Int32
  links : Int32
  adr_refs : Int32
}

///|
/// Single parsed related-ADR row extracted from a list item starting with one or
/// more `[[NNNN]]` tokens.
#derive(Eq, Debug)
pub(all) struct RefRow {
  anchor : AnchorRef
  ids : Array[String]
  qualifier : String
  description : Array[@ir.Inline]
}

///|
/// Top-level list block (0-based `block_index` in the section's blocks) promoted
/// into a related-ADR table, keeping 1-based indexes of non-matching items in
/// `leftovers`.
#derive(Eq, Debug)
pub(all) struct RefTable {
  block_index : Int32
  rows : Array[RefRow]
  leftovers : Array[Int32]
}
