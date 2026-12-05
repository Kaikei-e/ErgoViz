---
name: tdd-workflow
description: >-
  ErgoViz の変更をテストファーストで進める。外側から順に
  受け入れ（結合テスト・`inspect` スナップショット・CLI/ハーネス検証）→ 境界契約（パッケージ公開 API・
  ADR/ハーネス規則）→ パッケージ単体（blackbox `*_test.mbt` / whitebox `*_wbtest.mbt`、RED-GREEN-REFACTOR）
  と書き、最後にローカルのテスト・リントゲートを通す。
  機能追加・バグ修正・リファクタの着手時、「最初にどのテストを書くか」を決めるとき、
  ユーザが「TDDで」「TDD で実装」「失敗テストから」と言ったときに使う。
  「テストが通った」は「CI が通る」ではないので、完了を宣言する前にも使う。
allowed-tools: Bash, Read, Glob, Grep, Edit, Write
argument-hint: "<feature-description> [--pkg=<package>]"
---

# TDD Workflow (ErgoViz)

テストは外側から書く: **受け入れ → 境界契約 → 単体**。これは*書く順序*であり、数はピラミッドに従う（受け入れは少なく、単体は多く）。`$ARGUMENTS` は機能説明。`--pkg=` で対象パッケージを固定する。

リポジトリルートに `moon.mod` または `moon.mod.json` が存在する場合に `moon` ツールチェーンで MoonBit テストを実行する（ルートマニフェストが無い間のハーネス・スクリプト変更は `python3 -m pytest -q tests` と `./scripts/lint/run.sh repo` で検証する）。

**コミット粒度:** 実装中はステップ単位で commit しない。TDD の例外として
**RED と GREEN だけは別 commit** にする。RED commit は失敗するテスト一式（Phase 0〜2）、
GREEN commit は実装とリファクタで、Phase 5 のゲートが全部通ってから打つ。

## Phase 0: 受け入れテストを先に書く

変更が外から観測できる形を、最も外側のテストで固定する。既存のテストや隣のケースを真似て書く。

| 変更の種類 | 書く場所 | 何が固定されるか |
|---|---|---|
| MoonBit パッケージの公開 API・出力・結合振る舞い | `<pkg>/*_test.mbt`（blackbox テスト） | 公開インタフェース経由の入出力と `inspect` スナップショット |
| テストデータ・フィクスチャ・スナップショット | `tests/**`, `testdata/**`, `fixtures/**`, `**/__snapshot__/**` | 入出力フィクスチャと回帰検知 |
| ハーネス・CLI・リンタ・フック | `tests/test_*.py` | `python3 -m pytest -q tests` による CLI / hook 挙動 |

1 つのパッケージ内部で完結し、外から見える振る舞いが変わらないリファクタは Phase 2 から始める。

実行して **正しい理由で RED** になっていることを確認する。期待した機能が無いから落ちているのであって、構文エラーやパス間違いで落ちているのではないこと。

### snapshot テストの RED（MoonBit `inspect`）

MoonBit では `inspect(expr, content="...")` によるスナップショットアサーションを使う。新規・変更時は期待値と実出力の不一致により `moon test` が失敗する。これが snapshot の RED である。ただし「空の `inspect` が落ちる」だけは弱い RED なので、振る舞いの核には `assert_eq` や `assert_true` などの明示的なアサーションも 1 つ添える。snapshot は形の回帰検知、アサーションは意図の表明。

```bash
moon test                      # 全パッケージ実行
moon test -p <package>         # 単一パッケージのみ実行
```

`moon test --update`（または `moon test -p <package> --update`）は**必ず `moon test` の diff 出力を読んで意図した出力であると確認してから**実行する。読まずに `--update` すると、バグった出力がそのまま「正」になる。

## Phase 1: 境界契約の確認

ErgoViz で「契約」と呼べるのは、パッケージ外やリポジトリ基盤に約束しているものである。変更が次のどれかに触れるなら、実装より先にその契約側のテスト・文書を更新して RED にする。どれにも触れないなら Phase 2 へ。

| 触れるもの | 契約の置き場所 | 確認コマンド |
|---|---|---|
| 公開 API シグネチャ・データ形式 | `<pkg>/*_test.mbt`, `moon.pkg` / `moon.pkg.json` | `moon check && moon test -p <package>` |
| ハーネス・ガード・フック仕様 | `scripts/harness/`, `tests/test_*.py` | `python3 -m pytest -q tests` |
| CI ワークフロー・ルール | `.github/workflows/`, `.claude/rules/` | `./scripts/lint/run.sh workflow-safety` |
| 設計決定・ADR グラフ | `docs/ADR/`, `docdag.yaml` | 実装を止めて `grill-with-docs` で照合。変更するなら `ergoviz-adr-writer` |

## Phase 2: RED（単体）

1. 触るパッケージまたはモジュールを特定する。複数パッケージにまたがる変更は上流の境界から順に書く。
2. MoonBit のテストは目的に応じて配置し分ける:
   - **blackbox テスト（`*_test.mbt`）**: 公開 API のみを呼び出して振る舞いを検証する。
   - **whitebox テスト（`*_wbtest.mbt`）**: パッケージ内部の非公開関数や内部不変条件を検証する。
   ハーネス変更は `tests/test_*.py` に `pytest` テストを書く。
3. テストするのは振る舞い: 正常系・エラー系・境界値。
4. 実装側は先にシグネチャや最小スタブだけを置き、テストを走らせて失敗することを確認する。
5. テストが実装なしで通ってしまったら、そのテストは何も検証していない。書き直す。
6. Phase 0〜2 のテストをまとめて RED commit（commit はユーザの指示時・手順に従って実施し、push はしない）:

   ```bash
   git commit -m "test(<scope>): add failing tests for <feature>"
   ```

## Phase 3: GREEN

テストを通すのに必要なコードだけを書く。

- テストを書き換えて通さない。テストが無い振る舞いを足さない。
- `inspect` スナップショットの更新が必要な場合は、必ず diff を読んだうえで `moon test --update` を使う。

## Phase 4: REFACTOR

命名を直し、重複を消し、単純にする。変更のたびに `moon test`（単一パッケージは `moon test -p <package>`）や `python3 -m pytest -q tests` を回す。出力が変わるリファクタは `inspect` diff を必ず読む（意図しない出力変化はここで見つかる）。実装 commit は Phase 5 まで保留。

## Phase 5: ローカル CI パリティと GREEN commit

CI と同じゲートを、完了報告の前にローカルで通す。

```bash
# MoonBit コードが存在する場合（moon.mod / moon.mod.json が無い間は ./scripts/lint/run.sh moonbit が no-op 通過）
moon fmt --check
moon check
moon test

# ハーネス・Python テスト
python3 -m pytest -q tests

# リポジトリ総合ゲート（adr + harness + workflow-safety + moonbit + hygiene）
./scripts/lint/run.sh repo
```

- 落ちたゲートを黙らせない（テストのスキップ、diff 未確認の `moon test --update`、`|| true` の追加禁止）。
- 未確認の snapshot 変更を残したまま commit しない。
- 全部通ったら GREEN commit:

  ```bash
  git commit -m "feat(<scope>): implement <feature>"
  ```

commit はここまで。`git push` と PR 作成はユーザの明示指示があるまで行わない。
