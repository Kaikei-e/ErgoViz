# ErgoViz

## WHAT

ErgoViz は **MoonBit（`moon` ツールチェーン、`--target wasm`）で実装された決定論的 Zero-JS 単一 ADR コンパイラ**（DocDag 向け、`moon.mod` / `src/` / `hosts/`）。

- 仕様・設計判断は `docs/ADR/` 配下に DocDag 管理の ADR として記録する（現行契約は `docdag query --binding` で確認）。
- `docs/internal/` は gitignore 済みの非公開ドラフト置き場（内容を追跡ファイル・コミット・PR に転記しない）。
- 現在の構成: `moon.mod`・`src/`（MoonBit コンパイラ各パッケージ）・`hosts/`（JS / Wasmtime ホスト）・`docs/ADR/`・`docdag.yaml`・`scripts/harness/`（標準ライブラリのみの Python 3 ハーネス）・`scripts/lint/`・`tests/`・`.claude/`・`.agents/`・`.codex/`・`.github/workflows/`。

## WHY

- **ADR First** — 設計判断を実装に先立って `docs/ADR/` に記録し、DocDag グラフで意思決定と変更の追跡性を保つ（`[[000001]]`）。
- **TDD First** — 失敗するテストから着手し（RED → GREEN → REFACTOR）、検証可能な最小差分で進める。
- **agy-first 委譲と 3 環境共通ハーネス** — ホストは設計分解とレビューに集中し、調査・編集・テストは Antigravity ワーカーへ積極的に委譲する。Claude Code・Antigravity・Codex の 3 環境すべてに同一の機械強制ガードレールを適用する。

## HOW

すべてのコマンドはリポジトリルートから **1 コール 1 単純コマンド** で実行する（`cd ... &&` 連結を避ける）。

```bash
docdag prime
docdag query --binding --fields id,title,status,path
docdag context <id> --depth 2 --budget 1500
./scripts/harness/ergoviz-harness preflight <paths>
./scripts/harness/ergoviz-harness selfcheck
./scripts/lint/run.sh <target>     # adr | harness | workflow-safety | moonbit | repo | all（--list も可）
python3 -m pytest -q tests
```

- **MoonBit コマンド**（ルートに `moon.mod` または `moon.mod.json` が存在する場合）: `moon fmt` → `moon check` → `moon test` の順に通す（`./scripts/lint/run.sh moonbit` は `moon.mod` / `moon.mod.json` 不在時のみ no-op）。`repo` は `adr` + `harness` + `workflow-safety` + `moonbit` + `hygiene`（0 バイト破壊・野良ネイティブ/WASM（`\x00asm`）バイナリ・`docs/internal/` 検査）を一括実行する。
- **2 段階 ADR ライフサイクル（`ergoviz-adr-writer`）**: 本番編集前に `docdag new "<title>" --dry-run --format json` で 6 桁 ID を採番し、`docs/ADR/template.md` から `docs/ADR/NNNNNN.md`（`status: proposed`、`affected_components` は `compiler` / `harness` / `docs` / `ci` / `tooling` / `repo-wide`）を起票して `docdag validate --touching <path>` を通す。テスト通過後に `status: accepted` へ昇格する（置換時は新 ADR の `supersedes:` と旧 ADR `status: superseded` を同時に更新）。
- **Preflight 免除と緊急解除**: `docs/**`・`docdag.yaml`・`*.md`・`LICENSE`・`.gitignore`・`.worktreeinclude`・テスト（`tests/**`・`testdata/**`・`fixtures/**`・`**/*_test.mbt`・`**/*_wbtest.mbt`・`**/__snapshot__/**`）は ADR 不要。`moon.mod` / `moon.mod.json` / `moon.pkg` / `moon.pkg.json` / `*.mbt` / `src/**` / `hosts/**` は `compiler` コンポーネントとして本番扱いとなる。緊急時のみ環境変数 `ERGOVIZ_ADR_PREFLIGHT=disabled` で解除できる。

## Critical Rules

<!-- shared:critical-rules:start -->
1. **IMPORTANT: ADR First** — 本番コード編集前に `docdag query --binding` で binding ADR を確認し、`docdag new "<title>" --dry-run --format json` で採番した `docs/ADR/NNNNNN.md`（`status: proposed`）を `docs/ADR/template.md` から起票して `docdag validate --touching` で検証してから編集し、テスト通過後に `accepted` へ昇格する（`docs/**`・`docdag.yaml`・`*.md`・テストは免除、`ergoviz-harness preflight` が強制、[[000001]]）。
2. **IMPORTANT: TDD First** — 失敗するテストを先に書く（RED → GREEN → REFACTOR）。RED と GREEN は別コミットにし、それ以外はステップごとにコミットせず全ステップ完了後にまとめる。
3. **IMPORTANT: 完了前に検証** — `moon.mod` または `moon.mod.json` がある場合は `moon fmt` → `moon check` → `moon test` を通す。常に `./scripts/lint/run.sh repo` を通し、ADR・`docdag.yaml` を触れたら `docdag validate --immutable-since origin/main` と `docdag lint --strict` も通す。
4. **IMPORTANT: ADR は docdag で読む・確定 ADR は追記専用** — `docs/ADR/` を cat / grep / sed で読まず `docdag prime`・`docdag context <id>`・`docdag query` を使う（`ergoviz-harness guard-adr-read`）。確定済み ADR の本文は書き換えず、置換は新しい ADR の `supersedes:` で行う（`ergoviz-harness adr-gate`）。
5. **IMPORTANT: `docs/internal/` は非公開** — gitignore 済みの非公開ドラフト置き場。文脈として読むのはよいが、内容を追跡ファイル・コミットメッセージ・PR に写さない。根拠として引用が必要なら先に ADR へ昇格させる（`ergoviz-harness hygiene`）。
6. **No push / リモート変更禁止** — `git push`・`gh pr create`・`gh pr merge`・`gh workflow run`・`gh run rerun|cancel` などのリモート変更と `--no-verify` は実行せず、ユーザに委ねる（`ergoviz-harness guard-exec`）。
7. **Protect secrets** — `.git/**`・`.env*`・`*.key`・`*.pem`・`secrets/` は直接編集しない（`ergoviz-harness guard-protected`）。
8. **依存追加は承認制** — MoonBit パッケージ（mooncakes）やハーネスへの外部依存の追加は先にユーザ承認を得る。ハーネスは Python 3 標準ライブラリだけで書く。
9. **English in code** — コードコメント・docstring・コミットメッセージ・UI テキストは英語。Issue 番号や "Phase N" をコード・コメントに書かない。
<!-- shared:critical-rules:end -->

## Skills

ユーザスコープのスキル割当と衝突する場合はこの表を優先する（`.claude/skills/` と `.agents/skills/` でバイト一致同期、`selfcheck` で検証）。

| フレーズ / 状況 | 呼ぶスキル |
|---|---|
| 本番編集前の ADR 確認・`ADR PREFLIGHT BLOCKED` 解除 | `adr-preflight` |
| 「ADR書いて」「ADR起票して」「ADR確定して」「設計判断を記録して」 | `ergoviz-adr-writer` |
| 「過去の ADR 確認して」「設計前の文脈集めて」 | `plan-context-loader` |
| 「この設計を詰めて」「ADR と矛盾してないか見て」「要件を詰めて」 | `grill-with-docs` |
| 「TDDで」「失敗テストから」「テスト駆動で」 | `tdd-workflow` |
| 「公式ドキュメント確認して」「調べて」「リサーチして」 | `web-researcher` |
| 「セキュリティレビュー」「脆弱性チェック」「OWASP」 | `security-auditor` |
| 「ポストモーテム書いて」 | `postmortem-writer`（ユーザスコープ） |
| 長いセッションで前提がずれた・ルールを再読み込みしたい | `reload`（`/reload`） |

## Antigravity MCP delegation

`.mcp.json`（gitignore 済み）が `antigravity`（`agy-orch-mcp`）を登録する。**ホスト（Claude Code）は分解・設計判断・最終レビューに集中し、調査・編集・テストは原則すべて Antigravity ワーカーへ積極的に委譲する**。ワーカー規約は `AGENTS.md`。

- **調査・Web リサーチ**: `antigravity_run`（`mode: "plan"`, `autonomy: "safe"`）を **1 メッセージで複数並列** 呼び出して同時に進める。
- **互いに素なファイルへのコード変更**: clean tree 上で `antigravity_batch` を実行する。タスクごとに `owns` を重複なく分離し、argv 配列の検証ゲートを指定する:
  - 例: `["docdag", "validate"]`、`["docdag", "lint", "--strict"]`、`["moon", "test"]`、`["python3", "-m", "pytest", "-q", "tests"]`、`["python3", "scripts/harness/ergoviz-harness", "selfcheck"]`
  - 完了後は `antigravity_fetch` でパッチとログを取得し、ホスト側で `final.patch` を `git apply` して統合する。
- **小規模な単一スコープ編集**: `antigravity_run`（`mode: "accept-edits"`）を使う。
- **タスクパケット規約**: `.agents/rules/task-packet.md` に従う（`GOAL` / `SCOPE` / `CONSTRAINTS` / `ACCEPTANCE` / `HANDOFF` を明記、1 行目に根拠となる governing ADR を記載、ワーカーには 1 コール 1 単純コマンド、1 ターン最大 15 分以内で切る）。
- **リトライ・待機・引数制限**: `TIMEOUT`（`resumable: true`）時は `antigravity_continue` で再開、`BUSY` 時は `queue_timeout_seconds` を指定して待つ。`antigravity_run` / `antigravity_continue` に `model` や `effort` は渡さず、ティア指定は `antigravity_batch` の `worker.tier` のみ使う。ワーカーの再帰委譲は禁止。
- **検証の責任**: ワーカーの散文報告をそのまま信用せず、`verified_outputs` と `git diff` を確認したうえでホスト側でも検証コマンドを再実行する。
- **権限とフック連動**: agy の権限 allow list に `command(docdag)`・`command(moon)`・`command(python3)` を入れておく。`agy acp` ワーカーはこのリポジトリの `.agents/` 配下のフック・ルール・スキルをそのまま読み込むため、ADR preflight（`ergoviz-harness preflight`）もワーカーの編集を同様にゲートする。

## References

- `AGENTS.md` — 委譲先ワーカー（Antigravity / Codex）向けプレイブック
- `.agents/rules/rule-ledger.md` — 機械強制ルール台帳（`selfcheck` が検証）
- `.agents/rules/task-packet.md` — 委譲タスクパケット規約
- `docs/ADR/` — 設計判断ログ（`docdag` 経由で参照、`[[000001]]` がハーネスと DocDag 導入の起点 ADR）
