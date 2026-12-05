---
trigger: model_decision
description: ルール・フック・ハーネスを変更するとき、または新規ルールの機械強制手段と判断ルール上限を確認・更新するときに参照する。
max_judgment_rules: 3
---

# Rule Ledger

この台帳は `CLAUDE.md`・`AGENTS.md`・`.claude/rules/` に記載された運用・開発ルールを、それぞれ具体的な機械強制手段と対応付ける（人手またはエージェントの判断が必要なもののみ `判断（...）` と明記する）。

`./scripts/harness/ergoviz-harness selfcheck` はこの台帳について以下を検証する:
- 非 `判断` 行の `強制手段` が、`scripts/harness/ergoviz-harness <subcommand>`・`scripts/lint/run.sh`・または許可されたツールチェーンコマンド（`docdag` / `moon` / `python3` / `zizmor` / `actionlint`）のいずれかを参照していること。
- `由来` 列に含まれる `[[NNNNNN]]` / `ADR-NNNNNN` 参照がすべて `docs/ADR/` に実在すること。
- `判断` 行の件数が frontmatter の `max_judgment_rules` と一致すること（新規の `判断` ルール追加をブロックし、ルールを機械化した際は同一コミットで `max_judgment_rules` を引き下げる単調減少ラチェット）。

| ID | 規則 | 強制手段 | 由来 |
|---|---|---|---|
| R-01 | `.git/**`・`.env*`・`*.key`・`*.pem`・`secrets/` を直接編集しない | `scripts/harness/ergoviz-harness guard-protected` | CLAUDE.md / AGENTS.md / [[000001]] |
| R-02 | `git push`・`gh pr create` 等のリモート変更および `--no-verify` を実行しない | `scripts/harness/ergoviz-harness guard-exec` | CLAUDE.md / AGENTS.md / [[000001]] |
| R-03 | 本番コード編集前に binding ADR を確認し検証済み `docs/ADR/NNNNNN.md`（`proposed` → テスト通過後 `accepted`）を起票する（`docs/**`・`docdag.yaml`・`*.md`・テスト等は免除）。確定済み ADR は追記専用とし、置換は新 ADR の `supersedes:` で行う | `scripts/harness/ergoviz-harness preflight`, `scripts/harness/ergoviz-harness adr-gate`, `docdag` | CLAUDE.md / AGENTS.md / [[000001]] |
| R-04 | `docs/ADR/` を `cat` / `grep` / `sed` 等で直接読まず、`docdag` 経由で参照する | `scripts/harness/ergoviz-harness guard-adr-read` | CLAUDE.md / AGENTS.md / [[000001]] |
| R-05 | 非公開ドラフト置き場 `docs/internal/` は gitignore かつ未追跡の状態を保ち、追跡ファイルへ転記しない | `scripts/harness/ergoviz-harness hygiene` | CLAUDE.md / AGENTS.md / [[000001]] |
| R-06 | 追跡ファイルの 0 バイト破壊、未許可の 0 バイト未追跡ファイル、および野良ネイティブ／WebAssembly（`\x00asm`）バイナリ成果物の残留を禁止する | `scripts/harness/ergoviz-harness hygiene` | AGENTS.md / [[000001]] / [[000002]] |
| R-07 | `CLAUDE.md` と `AGENTS.md` の共有ブロック整合・3 環境フック構成・スキルミラー同期・ルール台帳を維持する | `scripts/harness/ergoviz-harness selfcheck` | CLAUDE.md / AGENTS.md / [[000001]] |
| R-08 | CI ワークフローでの昇格トリガ（`pull_request_target` / `workflow_run`）および理由コメント無しの失敗握りつぶし（`continue-on-error: true` や `\|\| true` 等）を禁止し、安全性を維持する | `scripts/lint/run.sh` | .claude/rules/ci-workflows.md / AGENTS.md / [[000001]] |
| R-09 | 変更ファイルにリント違反を残したままエージェント作業を終了しない | `scripts/harness/ergoviz-harness lint-changed`, `scripts/harness/ergoviz-harness agy-hook` | AGENTS.md / [[000001]] |
| R-10 | `moon.mod` または `moon.mod.json` 存在下では MoonBit の書式（`moon fmt`）・検査（`moon check`）・テスト（`moon test`）を常に通過させる | `scripts/lint/run.sh`, `moon` | CLAUDE.md / AGENTS.md / [[000001]] / [[000002]] |
| R-11 | 失敗するテストを先に書く TDD（RED → GREEN → REFACTOR）で進め、RED と GREEN は別コミットにする | 判断（コミット履歴・レビューで確認） | CLAUDE.md / AGENTS.md |
| R-12 | 新規依存の追加は事前にユーザ承認を得て、ハーネスは Python 3 標準ライブラリのみで実装する | 判断（依存追加時のユーザ承認・コードレビューで確認） | CLAUDE.md / AGENTS.md / [[000001]] |
| R-13 | コード・コメント・docstring・コミットメッセージ・UI テキストは英語で記述し、Issue 番号をコードに書かない | 判断（コードレビューで確認） | CLAUDE.md / AGENTS.md |
