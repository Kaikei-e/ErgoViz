---
name: ergoviz-adr-writer
description: >-
  ErgoViz の設計判断を docs/ADR/NNNNNN.md に日本語の ADR（Architecture Decision Record）
  として起票・確定するスキル（2 段階ライフサイクル: 実装前ドラフト `status: proposed` → 実装・テスト
  green 後の確定昇格 `status: accepted`）。6 桁連番採番、YAML frontmatter（title / date / status /
  tags / affected_components / depends-on / supersedes）、4 つの必須英語 H2 見出し
  （Status / Context / Decision / Consequences）、日本語本文、`[[000001]]` 形式の wikilink を扱う。
  本番ファイル編集着手前（`adr-preflight` ゲート通過時）、テスト通過後の確定昇格時、または以下のフレーズで起動する:
  「ADR書いて」「ADRにまとめて」「ADRに記録して」「ADR起票して」「ADR確定して」「設計判断を記録して」
  「ADR を書いて」「この決定をドキュメントに」「decision record」。
allowed-tools: Bash, Read, Glob, Grep, Edit, Write
argument-hint: "[決定の対象] [--draft | --finalize <NNNNNN> | --only-docs]"
---

# ErgoViz ADR Writer

ErgoViz の ADR は **2 段階ライフサイクル（Phase 1 実装前ドラフト `proposed` → Phase 2 テスト green 後の確定昇格 `accepted`）** で運用する（[[000001]]）。本番ファイル編集前の既定モードは **Phase 1（`--draft`）** である。

## ファイル規約

- 置き場所: `docs/ADR/NNNNNN.md`（6 桁ゼロ埋め ID、スラグなし。採番は `ls` ではなく `docdag new "<title>" --dry-run --format json` を使う）
- 言語: 見出し（H2）は英語、本文は日本語。コマンド・ファイルパス・コンポーネント名・コード識別子は英語のまま。
- 1 ADR = 1 決定。複数の決定が絡む場合は分割する。
- 必須 4 見出し（英語 H2、順序固定、`docdag.yaml` の `sections:` で強制）:
  `## Status` → `## Context` → `## Decision` → `## Consequences`
- Wikilink 形式: `[[000001]]`（6 桁ゼロ埋め ID）。
- frontmatter の詳細スキーマ・許可語彙・`status_drift` 回避手順は [references/frontmatter-and-validation.md](references/frontmatter-and-validation.md) を参照。

## ワークフロー

### Phase 1: `--draft`（実装前起票 — 本番ファイル編集前の既定）

1. **現行契約確認**: 変更スコープの binding ADR を `docdag query --binding --fields id,title,status,affected_components` および `docdag context <id> --depth 2 --budget 1500` で確認する（必要に応じ `./scripts/harness/ergoviz-harness preflight <path>...`）。既存 binding ADR と矛盾・置換する場合は**ここで作業を止め、ユーザ承認を得る**。
2. **採番**: `docdag new "<ADR タイトル>" --dry-run --format json` で次の 6 桁 ID とパスを取得する。
3. **ドラフト執筆**: `docs/ADR/template.md` を Read で開き、そのセクション見出し順に従って `status: proposed`・`## Status\n\nProposed` で `docs/ADR/NNNNNN.md` を作成する。
   - **`depends-on` または `supersedes` に記載する各 ID は、題名や要約だけで選ばず、辺を追加する前に必ず 1 本ずつ `docdag context <id>`（テーブル等の全文確認には `docdag context <id> --section <heading>`）で `Decision` / `Consequences` を読むこと**。緊張関係が見つかれば `## Context` または `## Decision` に明記する。
   - 既存 binding ADR を置換予定のときは、`proposed` 段階では本文に `[[000NNN]]` を明記し、**frontmatter から `supersedes:` を省略する**（Phase 2 の `accepted` 昇格時に旧 ADR の `status: superseded` と同一変更で追加する）。
   - `affected_components` は `compiler`, `harness`, `docs`, `ci`, `tooling`, `repo-wide` から 1 つ以上必須（`moon.mod` / `moon.mod.json` / `moon.pkg` / `moon.pkg.json` / `*.mbt` / `src/**` / `hosts/**` は `compiler` に対応）。`depends-on` / `supersedes` が不要ならキーごと省略する（空 stub は `empty_edge` エラー）。
4. **検証**: `docdag validate --touching docs/ADR/NNNNNN.md`（findings が 0 になるまで修正して再検証）。
5. **実装へ進む**: 検証済みの `docs/ADR/NNNNNN.md` が作業ツリー（staged・unstaged・untracked）に存在すれば `ergoviz-harness preflight` ゲートは自動通過する。

### Phase 2: `--finalize`（実装・テスト green 後の確定昇格）

1. **実装確認（Prove It Works）**: 対象領域のテスト・リントをすべて通す（落ちていたら `accepted` へ昇格しない）。
   - MoonBit（`moon.mod` または `moon.mod.json` がリポジトリルートに存在する場合。パッケージ設定は `moon.pkg` / `moon.pkg.json`）: `moon check && moon test && moon fmt --check`（単一パッケージは `moon test -p <package>`。ルートマニフェストが無い間は `./scripts/lint/run.sh moonbit` が no-op で通過する）
   - ハーネス / Python: `python3 -m pytest -q tests`
   - リポジトリ全体: `./scripts/lint/run.sh repo`
2. **本文・結果の更新**: 実装で確定した事実・計測値・Consequences（Pros / Cons / Tradeoffs）・再検討条件をドラフトに反映する。
3. **確定昇格**: frontmatter を `status: proposed` → `status: accepted`、本文 `## Status` を `Proposed` → `Accepted` へ更新する。承認済みの置換対象があれば**このタイミングで** frontmatter に `supersedes: ["000NNN"]` を追加し（本文にも `[[000NNN]]` を含める）、旧 ADR `docs/ADR/000NNN.md` の frontmatter のみ `status: superseded`（本文の Decision は改変しない）へ同時に更新する。
4. **検証**: `docdag validate --touching docs/ADR/NNNNNN.md`、`docdag validate --immutable-since origin/main`、および `./scripts/lint/run.sh adr` で findings 0 を確認する。確定済み ADR は追記専用（append-only）として保護される。
5. **完了報告**: ADR パス、タイトル、`status`、テスト結果、`docdag validate` / `./scripts/lint/run.sh adr` 結果を報告する（commit はユーザの指示後、`git push` はしない）。

> `--only-docs`、または「ADR だけ書いて」「docs だけ」と言われた場合は実装確認をスキップして Phase 1 の手順で作成し、確定済み決定なら `status: accepted`（提案段階なら `status: proposed`）で保存・検証する。

## 執筆時のルール

- **Write / Edit ツールで作成・更新する**（heredoc や `cat >` 禁止）。
- **忖度なしで書く**: 「〜かもしれない」でぼかさず、退けた代替案はなぜ退けたかを `## Decision` に明記する。
- **ユーザ承認済みの判断だけを決定に書く**: 未承認の提案を既成事実として書かない。
- **再検討条件（threshold）を残す**: 決定を覆す条件が議論に出たら `## Consequences` に残す。
- **根拠を正確に記す**: コード・コマンド・計測値に依拠する場合は実在するパス・シンボル・計測結果を明記し、外部の先行事例を引く場合は一次仕様 URL とクリーンルーム境界を正確に示す。
- **`docs/internal/` の私的ドラフトは追跡対象に持ち込まない**: `docs/internal/` は gitignored の私的置き場であり、その内容をコピー・引用・要約してはならない。
