---
title: {{ printf "%q" .Title }}
date: {{ .Date }}
status: {{ .Status }}
tags:
  -
affected_components:
  -
{{ if .EdgeBlock }}{{ .EdgeBlock }}{{ else }}# supersedes:  # 既存 ADR の決定を完全置換するときだけキーを追加（例: - "000001"）
#   - "000NNN"  # 空の `-` stub は禁止。置き換えないならキーごと省略。リンク前に `docdag context <id>` で対象を必読
# depends-on:  # 既存 ADR の決定を前提にする・拡張する・部分的に修正するときだけキーを追加（例: - "000001"）
#   - "000NNN"  # 空の `-` stub は禁止。前提にしないならキーごと省略。リンク前に `docdag context <id>` で対象を必読
{{ end }}---
# ADR-{{ .ID }}: {{ .Title }}

<!-- 新規 ADR の ID は手動採番せず、`docdag new "<title>" --dry-run --format json` で採番すること。 -->
<!-- 例: ADR-000001: DocDag による ADR グラフ検証と 3 エージェント共通のハーネスを導入する -->

<!-- 以下の 4 つの H2 見出し（Status / Context / Decision / Consequences）は
     docdag.yaml の `sections:` で必須・この順序を強制されている。
     改名・翻訳・順序変更をしないこと（missing_section / section_order エラー）。 -->

## Status

<!-- Proposed | Accepted | Superseded by ADR-000NNN | Withdrawn -->
<!-- 本 ADR が既存 ADR を置き換える場合は、事前に `docdag context <id>` で対象 ADR を読んだうえで
     frontmatter の supersedes に旧 ADR 番号（引用符付き 6 桁）を追記する。
     逆辺は DocDag（docdag validate）が算出する。旧 ADR の status はグラフ投影（accepted / superseded な
     後継からの inbound supersedes があれば superseded）。旧 ADR 本文の Decision は改変しない。 -->

Proposed

## Date

<!-- YYYY-MM-DD -->

## Affected Components

<!-- この決定の影響を受けるコンポーネントを列挙する（frontmatter の affected_components と整合させること） -->
<!-- 許可値: compiler, harness, docs, ci, tooling, repo-wide -->
<!-- 例: compiler (src/), harness (scripts/harness/), docs (docs/ADR/), ci (.github/workflows/) -->

-

## Context

<!-- なぜこの決定が必要になったのか。課題・背景・制約を記述する -->
<!-- 計測データがあれば含める（レイテンシ、メモリ使用量、エラー率など） -->

## Decision

<!-- 何を決めたか。選択肢がある場合は検討した代替案とその却下理由も記述する -->
<!-- 「〜を採用する」という明確な一文で決定を宣言すること -->
<!-- depends-on / supersedes で既存 ADR を参照する場合は、必ず事前に `docdag context <id>` で
     対象の Decision と制約を確認し、本文中でも各リンク先との具体的な関係を明記すること。 -->

## Consequences

### Pros

<!-- この決定がもたらす良い影響 -->

### Cons / Tradeoffs

<!-- この決定がもたらすリスク・制約・技術的負債・決定を覆す条件（threshold） -->

## Related ADRs

<!-- wikilink 形式で記載（例: - [[000001]] DocDag による ADR グラフ検証と 3 エージェント共通のハーネスを導入する） -->
<!-- 型付き辺（depends-on / supersedes）のリンク先は必ず事前に `docdag context <id>` で読むこと -->

- なし
