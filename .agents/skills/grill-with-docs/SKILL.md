---
name: grill-with-docs
description: >-
  計画を ErgoViz の文書化済みの決定（DocDag 管理の `docs/ADR/`、`CLAUDE.md`、`AGENTS.md`、`docdag.yaml`）と
  実装コードに突き合わせて詰問するスキル。曖昧な用語を潰し、コードと照合し、
  既存の binding ADR や運用ルールと矛盾する箇所を洗い出す。
  「この設計を詰めて」「計画を叩いて」「ADR と矛盾してないか見て」「この案の穴を突いて」
  ("grill me", "poke holes in this design") などのフレーズで使うこと。
  設計前の横断的な文脈収集だけなら `plan-context-loader` を使う。
  文書に照らす必要がなく抽象的に設計を議論したいだけなら、このスキルは使わない。
allowed-tools: Read, Grep, Glob, Bash, Agent
---

<what-to-do>

この計画のあらゆる側面について、共通理解に到達するまで容赦なく問い詰めること。設計ツリーの各枝を降りていき、決定間の依存関係を一つずつ解消する。各質問には必ず自分の推奨回答を添える。

質問は一度に一つだけ。各質問への回答を待ってから次に進むこと。

コードベースを調べれば答えが出る質問は、ユーザーに聞かずに自分で調べること。

</what-to-do>

<supporting-info>

## ドメインの土台

このリポジトリの文書化された決定は `docs/ADR/`、`CLAUDE.md`、`AGENTS.md`、`docdag.yaml` にある。ADR（`docs/ADR/`）は `docdag.yaml` で有向グラフ管理されている。何かを叩く前に、まず該当する権威を読むこと。

| 権威 | 場所 |
|---|---|
| 設計判断の記録（現行契約 = binding ADR） | `docs/ADR/`（`docdag query --binding`, `docdag context <id>`） |
| 運用ルール（コマンド、禁止事項、共有ルール） | `CLAUDE.md`, `AGENTS.md` |
| ADR スキーマ・必須セクション・語彙 | `docdag.yaml`, `docs/ADR/template.md` |
| ハーネス・リント契約 | `scripts/harness/`, `scripts/lint/run.sh` |
| 実装コード・パッケージ構成（存在時） | `moon.mod` / `moon.mod.json`, `moon.pkg` / `moon.pkg.json`, `**/*.mbt`, `hosts/`, `tests/` |

判断の優先順位は **コード > binding ADR > `CLAUDE.md` / `AGENTS.md` > その他の文書**。

### ADR グラフは `docdag` で辿る

`docs/ADR/` を Glob / Grep やシェル読み取りで総当たりせず、`docdag` コマンドで現行契約（`status: accepted` かつ未置換）と依存関係を引く（`guard-adr-read` も生読み取りを禁止している）:

- `docdag prime` — コーパス概要と検証状態の確認
- `docdag query --binding --fields id,title,status,path` — 現行契約の一覧
- `docdag context <id> --depth 2 --budget 1500` — 決定本文・置換先・近傍エッジを一括取得（表等の全文取得は `--section <heading>`）
- `docdag resolve <id> --fields id,title,status` — `supersedes` を辿って最新の有効後継を確認
- `docdag query <id> --ancestors --fields id,title,status` — その決定に依存している波及範囲（blast radius）を確認
- `./scripts/harness/ergoviz-harness preflight <path>...` — 変更対象に効く binding ADR の事前確認

### `docs/internal/` は契約ではない

`docs/internal/` は `.gitignore` されている私的ドラフト置き場であり、リポジトリが保証する追跡契約ではない。その内容を現行契約として扱ったり、追跡対象ファイル・コミット・PR にコピー・引用・要約したりしてはならない。

### 文書と実装のズレを機械的に見る

- `./scripts/lint/run.sh adr` — ADR グラフの整合性・追記専用不変条件（`--immutable-since origin/main`）・`adr-gate` を検査する。
- `./scripts/lint/run.sh repo` — ADR・ハーネス・workflow-safety・MoonBit（`moon.mod` / `moon.mod.json` 存在時）・hygiene を一括検査する。
- `./scripts/harness/ergoviz-harness selfcheck` — `CLAUDE.md`/`AGENTS.md` の共有ブロック一致や `.claude/skills` と `.agents/skills` の一致、フック配線整合性を検査する。

## セッション中の振る舞い

### 文書化された語彙で殴る

ユーザーの使う用語が binding ADR や `CLAUDE.md` / `AGENTS.md` の定義と食い違っていたら、その場で指摘する。

### 実装の有無を推測で断じない

「まだ無い」「もうある」と主張する前に、必ずリポジトリの実ファイル（`moon.mod` / `moon.mod.json` の有無、`*.mbt`、`hosts/`、テストファイル、`scripts/harness/`）やテスト実行で確認する。

### 曖昧な言葉を尖らせる

ユーザーが曖昧語・多義語を使ったら、正確な定義・境界を問う。ErgoViz で特に潰す価値があるのは以下:

- **「テスト」** — MoonBit の blackbox テスト（`*_test.mbt`）か whitebox テスト（`*_wbtest.mbt`）か、`inspect` スナップショットか、ハーネス pytest（`tests/`）か
- **「ADR の状態」** — 実装前ドラフト（`proposed`）か、確定済み現行契約（`accepted`）か、置換済み（`superseded`）か、撤回（`withdrawn`）か
- **「免除」** — `preflight` 免除対象（`docs/**`・`*.md`・テスト等）か、ADR 起票必須の本番ファイル（`scripts/**`・`.claude/**`・`*.mbt` 等）か
- **「Phase / 番号」** — コード・コメント・docstring への Issue 番号や `Phase N` 記載は禁止されているため、設計説明に混ざっていないか

### 具体的なシナリオで詰める

概念間の関係が話題になったら、具体例で殴る。境界の曖昧さを露呈させるシナリオ・エラーケース・失敗時の振る舞いを自分で作ること。「その設計だと入力が不正なとき・既存 ADR と衝突したとき何が起きますか？」

### コードと照合する

ユーザーが「これはこう動く」と言ったら、コードがそれに同意しているか確認する。矛盾を見つけたら表に出す。

証拠として使えるもの:

- `moon test`（`moon.mod` または `moon.mod.json` が存在するとき。単一パッケージは `moon test -p <package>`）
- `python3 -m pytest -q tests` — ハーネス・CLI の振る舞い
- `./scripts/lint/run.sh repo` / `./scripts/harness/ergoviz-harness selfcheck` — 文書・設定・ハーネスの一致

### 確定した用語はその場で記録する

用語が固まったら、最後にまとめてではなく、走っている要約にその場で書き込む。精度こそがこのセッションの目的であり、後回しにすると蒸発する。

`docs/` への書き込みは別行為で、ユーザーの承認が要る。先に聞くこと。頼まれていない新規ドキュメントや勝手な用語集ファイルを作らない。

### 実装へ進む前の ADR-first ハンドオフ

ErgoViz は **ADR-first ゲート**（[[000001]]）を運用しており、本番ファイル変更には着手前に `docs/ADR/NNNNNN.md`（`status: proposed`）の起票が必須である（`docs/**`・`docdag.yaml`・`*.md`・`LICENSE`・`.gitignore`・`.worktreeinclude`・テストは免除）。

設計が固まって実装へ進む際は、ここで形式を発明せず **`ergoviz-adr-writer`**（`--draft`）へ引き継ぐ（6 桁連番、`docs/ADR/template.md` の必須 4 見出し `Status`/`Context`/`Decision`/`Consequences`、YAML frontmatter）。既存 binding ADR を置換する場合は必ず事前にユーザ承認を取る。

</supporting-info>
