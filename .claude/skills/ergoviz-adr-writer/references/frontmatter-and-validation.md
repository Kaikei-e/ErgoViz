# ErgoViz ADR Frontmatter Schema & DocDag Validation

`docs/ADR/NNNNNN.md` を起票（Phase 1 `--draft`）・確定昇格（Phase 2 `--finalize`）・検証（`docdag validate`）する際のリファレンス。ルートの `docdag.yaml` が正準定義である。

## 1. Frontmatter フィールド

| フィールド | 必須 | 規則 |
|---|---|---|
| `title` | 必須 | 決定内容を一文で記述（ADR 番号は含めない） |
| `date` | 必須 | `YYYY-MM-DD`（当日） |
| `status` | 必須 | `proposed`（Phase 1 ドラフト）、`accepted`（Phase 2 確定）、`superseded`（他 ADR に置換された旧 ADR）、`withdrawn`（後継なしで撤回）。誰も置換していない文書を `superseded` にすると `superseded_orphan` エラーになる |
| `affected_components` | 必須（1 件以上） | 次の許可語彙から 1 つ以上を選択: `compiler`, `harness`, `docs`, `ci`, `tooling`, `repo-wide`（`moon.mod` / `moon.mod.json` / `moon.pkg` / `moon.pkg.json` / `*.mbt` / `src/**` / `hosts/**` は `compiler` に対応） |
| `tags` | 任意 | 分類用タグのリスト |
| `depends-on` | 任意 | 前提・拡張・部分修正する 6 桁 ADR ID（クォート付き）のリスト（例: `["000001"]`）。辺を追加する前に必ず `docdag context <id>`（テーブル等の全文確認には `--section <heading>`）で対象を読む。不要ならキーごと省略（空リストや空 stub は `empty_edge` エラー） |
| `supersedes` | 任意 | 完全置換する 6 桁 ADR ID（クォート付き）のリスト。下の「2 段階ルール」に従い、`proposed` 段階では省略し、`accepted` 昇格時に旧 ADR の `status: superseded` と同時に追加する（本文にも `[[000NNN]]` を明記） |

### 既存 binding ADR を置換するときの 2 段階ルール（`status_drift` 回避）

`docdag.yaml` の `status_drift` 規則は「inbound `supersedes:` エッジを持つ ADR の `status` が `superseded` でない」場合にエラーを返す。新 ADR が `status: proposed` であっても `supersedes: ["000NNN"]` を付けると、まだ `accepted` の旧 ADR `000NNN` で `status_drift` が発火する。

1. **承認**: コードや ADR を書く前に停止し、衝突する `000NNN` と理由をユーザへ提示して合意を得る。
2. **Phase 1（`status: proposed` ドラフト）**: 新 ADR 本文（`Context` / `Decision`）で `[[000NNN]]` を明記し、**frontmatter から `supersedes:` キーを省略する**。旧 ADR `docs/ADR/000NNN.md` はまだ編集しない。
3. **Phase 2（`status: accepted` 昇格）**: 実装とテストがすべて green になった後、新 ADR に `status: accepted` と `supersedes: ["000NNN"]` を設定し、**同じ変更内で** `docs/ADR/000NNN.md` の frontmatter のみ `status: superseded` へ更新する（旧 ADR の `Decision` 本文は改変しない。また新 ADR 本文にも `[[000NNN]]` が出現している必要がある）。

## 2. 必須 H2 見出し（`docdag.yaml` で順序強制）

英語の見出し名・順序を厳守し、本文は日本語で記述する（改名・翻訳・順序変更・省略禁止）:

1. `## Status`
2. `## Context`
3. `## Decision`
4. `## Consequences`

## 3. 書き込み・検証コマンド・エラー分類

Write / Edit ツールで `docs/ADR/NNNNNN.md` を作成・更新し（heredoc や `cat > ...` 禁止）、必ず検証する:

```bash
# 単一 ADR 編集後（Phase 1 および Phase 2）
docdag validate --touching docs/ADR/NNNNNN.md

# 確定昇格・コミット前の不変条件検証（既確定 ADR は追記専用）
docdag validate --immutable-since origin/main

# リポジトリの ADR 総合ゲート（validate + adr-gate + lint）
./scripts/lint/run.sh adr
```

`docdag validate` で検出される主なエラー:
- 循環（`supersedes` と `depends-on` の和集合をまたぐ循環）
- dangling 参照（存在しない ID への辺・`[[000NNN]]` リンク）
- `empty_edge`（`supersedes:` / `depends-on:` が空）
- `status_drift`（inbound `supersedes` があるのに旧 ADR が `superseded` でない）
- `missing_section` / `section_order`（`Status` → `Context` → `Decision` → `Consequences` の欠落・順序違い）
- `unmanaged_file`（`docs/ADR/` 配下の命名規則外ファイル）
- `superseded_orphan`（誰も置き換えていない文書の `status: superseded`）
- `accepted_depends_on_withdrawn`（`accepted` ADR が `withdrawn` ADR に `depends-on` している）
- `immutability` 違反（`origin/main` で確定済みの ADR 本文の改変）

なお、`.claude/settings.json` / `.agents/hooks.json` / `.codex/hooks.json` のフックにより、`docs/ADR/`・`docdag.yaml` 編集時やセッション終了時にも `docdag validate` / `ergoviz-harness` 検証が自動実行される。
