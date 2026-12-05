---
name: plan-context-loader
description: 設計・計画の前に `CLAUDE.md`、`AGENTS.md`、`docs/ADR/`（DocDag グラフ経由）から必要最小限の現行契約を集め、適用される不変条件と潜在的な衝突を 1 画面のブリーフにまとめる。ユーザが「計画を立てて」「設計して」「プランを作って」「過去の ADR 確認して」と言ったときに使う。作成済みのプランを対話的に詰めるには `grill-with-docs` を使う。
allowed-tools: Bash, Read, Glob, Grep
argument-hint: "<計画・設計の対象>"
---

# Plan Context Loader — ErgoViz

目的は「たくさん読む」ことではなく、**正しい上位権威と現行契約を少数読む**こと。

## ワークフロー

1. **タスク特定**: 影響するコンポーネント（`compiler` / `harness` / `docs` / `ci` / `tooling` / `repo-wide`、または実装パッケージ）、対象領域、調べるべき論点を 1 行で整理する。
2. **運用規約・環境前提を当てる**:
   - `./CLAUDE.md` および `./AGENTS.md`（コマンド、Critical Rules、保護パス、共有ルール）
   - `docdag.yaml`（ADR スキーマ、必須セクション、許可語彙）
   - MoonBit コードが存在する場合は `moon.mod` / `moon.mod.json` および該当パッケージの `moon.pkg` / `moon.pkg.json`
   - **私的ドラフトの取り扱い**: `docs/internal/` は `.gitignore` された私的ドラフト置き場である。背景理解のために参照すること自体は可能だが、**追跡対象ファイル・コミットメッセージ・PR 本文へ一切コピー・引用・要約してはならない**。
3. **ADR グラフを問い合わせる**（`docs/ADR/` を生走査せず `docdag` を使う）:
   ```bash
   docdag prime
   docdag query --binding --fields id,title,status,path
   docdag context <id> --depth 2 --budget 1500
   docdag query <id> --ancestors --fields id,title,status
   ```
   - 表や箇条書きを含む節を省略なく読むときは `docdag context <id> --section <heading>` を使う。
4. **衝突検証**: 収集した binding ADR と `CLAUDE.md` / `AGENTS.md` の規則に照らし、以下と矛盾しないか確認する:
   - 既存 binding ADR（`status: accepted` かつ未置換）の決定内容（置換・衝突する場合はユーザ承認が必須）
   - `ergoviz-harness preflight` の免除境界（本番ファイル編集前に `status: proposed` の ADR 起票が必要）
   - 実装予定または既存の MoonBit / ハーネスモジュール境界
5. **ブリーフ出力**: 1 画面で読める長さの「計画コンテキストブリーフ」（対象・関連 ADR・適用される規約/不変条件・潜在的な衝突）を返す。
