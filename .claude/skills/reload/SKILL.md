---
name: reload
description: >-
  ErgoViz の正とされるプロジェクト文脈（CLAUDE.md・AGENTS.md・docdag 経由の現行 ADR）を読み直し、
  いま進めている作業に効くルールを言い直す。長時間セッションのあと、コンテキスト圧縮のあと、
  作業の前提がリポジトリの記述からずれてきたと感じたとき（「コンテキスト再読み込み」「ルールを読み直して」）に手動で使う。
  既にある計画を文書に照らして叩きたいときは `grill-with-docs` を使う。
allowed-tools: Read, Glob, Bash(docdag *)
disable-model-invocation: true
---

# Reload Project Context

次を読み、セッションの残りについて全行を正として扱う。

1. `./CLAUDE.md` — コマンド、Critical Rules、共有ルール
2. `./AGENTS.md` — エージェント共通ルール、開発規約
3. `docdag` 経由で `docs/ADR/` の現行 ADR（`docdag prime`、`docdag query --binding --fields id,title,status,path`、必要なものは `docdag context <id>`）を確認する。
   `docs/ADR/` を Glob やシェル読み取りで総当たりせず、`docdag` を使う。ステータスが `superseded` / `withdrawn` のものは現行契約として扱わない
4. 必要時のみ `docdag.yaml`（ADR スキーマ）や `moon.mod` / `moon.mod.json`（存在時）

スキルは各自の frontmatter から発見されるので、ここで読む必要はない。
`docs/internal/` は `.gitignore` された私的ドラフト置き場であり、契約ではない。読み直し・引用・転記の対象にしない。

## 出力チェックリスト

読み直した結果を、次の形で短くまとめる。

- [ ] **Critical Rules (`CLAUDE.md` / `AGENTS.md`)**: 進行中の作業に効くルールを言い直す
- [ ] **現行 ADR**: 作業に関係する binding ADR を 6 桁番号とタイトルで挙げ、その決定が課す制約を 1 行で書く
- [ ] **ずれ**: これまでの作業前提のうち、読み直した内容と食い違っていたものがあれば列挙する
