///|
fn validate_tree_children(
  val : @yaml.YamlValue,
  val_span : @yaml.YamlSpan,
  diags : Array[@ir.Diagnostic],
) -> Array[@ir.TreeNode] {
  let out : Array[@ir.TreeNode] = []
  match val {
    @yaml.YamlValue::Sequence(items) =>
      if items.is_empty() {
        push_plane1(
          diags,
          "E_TREE_EMPTY_CHILDREN",
          val_span.line,
          val_span.col,
          "ev-tree 'children' must be a non-empty sequence of nodes",
        )
      } else {
        for item in items {
          match validate_tree_node(item, diags) {
            Some(child) => out.push(child)
            None => ()
          }
        }
      }
    @yaml.YamlValue::Scalar(s) if trim_ws(s).is_empty() =>
      push_plane1(
        diags,
        "E_TREE_EMPTY_CHILDREN",
        val_span.line,
        val_span.col,
        "ev-tree 'children' must be a non-empty sequence of nodes",
      )
    _ =>
      push_plane1(
        diags,
        "E_TREE_INVALID_NODE",
        val_span.line,
        val_span.col,
        "ev-tree 'children' must be a sequence of tree nodes",
      )
  }
  out
}

///|
fn validate_tree_node(
  node : @yaml.YamlNode,
  diags : Array[@ir.Diagnostic],
) -> @ir.TreeNode? {
  match node.value {
    @yaml.YamlValue::Scalar(raw) => {
      let label = trim_ws(raw)
      if label.is_empty() {
        push_plane1(
          diags,
          "E_TREE_EMPTY_LABEL",
          node.span.line,
          node.span.col,
          "ev-tree leaf node label must be non-empty",
        )
        None
      } else {
        Some({ label, note: None, children: [], })
      }
    }
    @yaml.YamlValue::Mapping(kvs) => {
      let before_errs = diags.length()
      let mut has_label = false
      let mut label_str = ""
      let mut note_opt : String? = None
      let mut children : Array[@ir.TreeNode] = []

      for kv in kvs {
        match kv.key {
          "label" => {
            has_label = true
            match kv.value {
              @yaml.YamlValue::Scalar(raw) => {
                let trimmed = trim_ws(raw)
                if trimmed.is_empty() {
                  push_plane1(
                    diags,
                    "E_TREE_EMPTY_LABEL",
                    kv.value_span.line,
                    kv.value_span.col,
                    "ev-tree node 'label' must be a non-empty string",
                  )
                } else {
                  label_str = trimmed
                }
              }
              _ =>
                push_plane1(
                  diags,
                  "E_TREE_EMPTY_LABEL",
                  kv.value_span.line,
                  kv.value_span.col,
                  "ev-tree node 'label' must be a scalar string",
                )
            }
          }
          "note" =>
            match kv.value {
              @yaml.YamlValue::Scalar(raw) => {
                let trimmed = trim_ws(raw)
                if trimmed.is_empty() {
                  push_plane1(
                    diags,
                    "E_TREE_INVALID_NOTE",
                    kv.value_span.line,
                    kv.value_span.col,
                    "ev-tree node 'note' must be a non-empty string",
                  )
                } else {
                  note_opt = Some(trimmed)
                }
              }
              _ =>
                push_plane1(
                  diags,
                  "E_TREE_INVALID_NOTE",
                  kv.value_span.line,
                  kv.value_span.col,
                  "ev-tree node 'note' must be a scalar string",
                )
            }
          "children" =>
            children = validate_tree_children(kv.value, kv.value_span, diags)
          _ =>
            push_plane1(
              diags,
              "E_TREE_UNKNOWN_KEY",
              kv.key_span.line,
              kv.key_span.col,
              "Unknown key '\{kv.key}' in ev-tree node (allowed: label, note, children)",
            )
        }
      }

      if !has_label {
        push_plane1(
          diags,
          "E_TREE_MISSING_LABEL",
          node.span.line,
          node.span.col,
          "Missing required key 'label' in ev-tree node",
        )
      }
      if diags.length() > before_errs {
        None
      } else {
        Some({ label: label_str, note: note_opt, children, })
      }
    }
    @yaml.YamlValue::Sequence(_) => {
      push_plane1(
        diags,
        "E_TREE_INVALID_NODE",
        node.span.line,
        node.span.col,
        "ev-tree node must be a scalar label or mapping with 'label'",
      )
      None
    }
  }
}

///|
fn validate_tree(
  body : String,
  content_span : @ir.Span,
  fence_span : @ir.Span,
  diags : Array[@ir.Diagnostic],
) -> @ir.TreeBlock? {
  let root = match
    @yaml.parse_yaml(
      body,
      base_line=content_span.line,
      base_col=content_span.col,
    ) {
    Err(errs) => {
      push_yaml_errors(diags, errs)
      return None
    }
    Ok(node) => node
  }
  let kvs = match root.value {
    @yaml.YamlValue::Mapping(entries) => entries
    _ => {
      push_plane1(
        diags,
        "E_TREE_NOT_MAPPING",
        root.span.line,
        root.span.col,
        "ev-tree block must be a top-level YAML mapping",
      )
      return None
    }
  }

  let before_errs = diags.length()
  let mut has_title = false
  let mut title_str = ""
  let mut has_children = false
  let mut children : Array[@ir.TreeNode] = []

  for kv in kvs {
    match kv.key {
      "title" => {
        has_title = true
        match kv.value {
          @yaml.YamlValue::Scalar(raw) => {
            let trimmed = trim_ws(raw)
            if trimmed.is_empty() {
              push_plane1(
                diags,
                "E_TREE_EMPTY_TITLE",
                kv.value_span.line,
                kv.value_span.col,
                "ev-tree 'title' must be a non-empty string",
              )
            } else {
              title_str = trimmed
            }
          }
          _ =>
            push_plane1(
              diags,
              "E_TREE_EMPTY_TITLE",
              kv.value_span.line,
              kv.value_span.col,
              "ev-tree 'title' must be a scalar string",
            )
        }
      }
      "children" => {
        has_children = true
        children = validate_tree_children(kv.value, kv.value_span, diags)
      }
      _ =>
        push_plane1(
          diags,
          "E_TREE_UNKNOWN_KEY",
          kv.key_span.line,
          kv.key_span.col,
          "Unknown key '\{kv.key}' in ev-tree block (allowed: title, children)",
        )
    }
  }

  if !has_title {
    push_plane1(
      diags,
      "E_TREE_MISSING_KEY",
      root.span.line,
      root.span.col,
      "Missing required key 'title' in ev-tree block",
    )
  }
  if !has_children {
    push_plane1(
      diags,
      "E_TREE_MISSING_KEY",
      root.span.line,
      root.span.col,
      "Missing required key 'children' in ev-tree block",
    )
  }

  if diags.length() > before_errs {
    None
  } else {
    Some({ title: title_str, children, span: fence_span, })
  }
}
