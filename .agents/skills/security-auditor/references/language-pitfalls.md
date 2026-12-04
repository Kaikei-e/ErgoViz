# Language-Specific Security Pitfalls

ErgoViz のスタックに合わせた危険パターン集。各項目は **grep → なぜ危険 → 安全な書き方** の 3 点セット。
grep はリポジトリルートから実行する。

**出典ポリシー:** 各項目は OWASP Top 10:2025 / ASVS 5.0 / 公式言語ドキュメントに準拠。

## Contents
- [MoonBit / WebAssembly](#moonbit--webassembly)
- [Python（ハーネス・スクリプト）](#pythonハーネススクリプト)
- [TypeScript / JavaScript（Web / Wasm ホスト連携）](#typescript--javascriptweb--wasm-ホスト連携)
- [使い方](#使い方)

---

## MoonBit / WebAssembly

### Unhandled abort / panic & trap on untrusted input
```bash
grep -rnE 'abort\(|panic\(|unreachable!|\[\s*[a-zA-Z_]' --include='*.mbt' .
```
- **危険:** 外部入力や境界条件に依存する箇所で `abort` / `panic` や配列の境界外アクセスが起きると、WebAssembly ターゲットでは Wasm インスタンス全体が `unreachable` トラップで停止する（A10:2025、CWE-248 / CWE-754）。
- **安全:** 入力由来の異常は `Result` やエラー型（`raise` を含む適切なエラー処理）で呼び出し側へ返す。配列・文字列スライスは境界チェックまたは安全な取得 API を使う。

### Unbounded recursion / resource exhaustion
```bash
grep -rnE 'fn (parse|visit|walk|render|layout|eval)[a-zA-Z0-9_]*' --include='*.mbt' . | head -40
```
- **危険:** 深くネストしたデータや巨大な入力に対して再帰やメモリ確保の上限が無いと、Wasm の線形メモリ上限やコールスタックを使い切り DoS に直結する（CWE-400 / CWE-674）。
- **安全:** 再帰深度・ノード数・入力サイズに明示的な上限を設け、超過時はエラーとして拒否する。

### FFI / `extern` host boundary validation
```bash
grep -rnE 'extern "|#external' --include='*.mbt' .
```
- **危険:** MoonBit の `extern` 境界を通じて WebAssembly / JavaScript ホストと値やバッファをやり取りする際、長さやエンコーディング・エスケープを検証せずに渡すと、ホスト側での DOM XSS や不正メモリアクセス・型混乱につながる（CWE-20 / CWE-79）。
- **安全:** 境界を越える文字列・数値・バッファは入口で検証し、ホスト側へ出力するデータ（HTML / SVG / URL 等）は出力コンテキストに合わせてエスケープまたは構造化 API（`textContent` 等）で扱う。

---

## Python（ハーネス・スクリプト）

### Command injection / argument injection
```bash
grep -rnE 'subprocess\.(run|Popen|call|check_output)|os\.system|shell=True' scripts/ tests/
```
- **危険:** `shell=True` や `sh -c` に外部入力を渡すと任意のシェルコマンドが実行される（CWE-78）。shell を経由しなくても、外部由来の文字列が引数の先頭に来ると `-` 始まりの値がオプションとして解釈される（CWE-88）。
- **安全:** `shell=False` で引数リストを直接渡す。位置引数の前に `--` を置けるコマンドでは `--` を置き、渡す識別子やパスを事前検証する。

### Executable resolution via PATH
```bash
grep -rnE 'shutil\.which|subprocess\..*\(\["(python3?|git|docdag|moon)"' scripts/
```
- **危険:** カレントディレクトリや書き込み可能なディレクトリが `PATH` に含まれる環境では、素のコマンド名解決が意図しないバイナリを起動し得る（CWE-426）。
- **安全:** 実行コンテキスト（リポジトリルート、明示されたツールチェーン）を意識し、解決したパスや失敗理由を隠さずエラーにする。

### Path traversal / unintended overwrite
```bash
grep -rnE 'open\(|Path\(|\.write_text\(|\.write_bytes\(|os\.(remove|unlink|rename)|shutil\.rmtree' scripts/
```
- **危険:** 外部から渡されたパスや識別子に `..`・絶対パス・シンボリックリンクが含まれると、リポジトリルートや許可ディレクトリ外への読み書き・削除になる（CWE-22 / CWE-59）。
- **安全:** `Path.resolve()` 等で正規化したうえで、`is_relative_to(allowed_root)` により許可ディレクトリ配下にあることを検証してから読み書きする。

### Unsafe deserialization
```bash
grep -rnE 'pickle\.loads?|yaml\.load\(|eval\(|exec\(' scripts/
```
- **危険:** `pickle` や安全でない YAML ローダを外部入力に使うと任意コード実行につながる（A08:2025、CWE-502）。
- **安全:** `json.loads` や `yaml.safe_load` のみを使い、スキーマ・型・未知フィールドを検証する。

---

## TypeScript / JavaScript（Web / Wasm ホスト連携）

### Output injection / DOM XSS
```bash
grep -rnE 'innerHTML|outerHTML|document\.write|insertAdjacentHTML|dangerouslySetInnerHTML' --include='*.{ts,tsx,js,jsx,html}' .
```
- **危険:** MoonBit / Wasm からの出力や外部入力を未サニタイズで HTML / SVG DOM に流し込むと XSS が成立する（A05:2025、CWE-79）。
- **安全:** テキストは `textContent` / `createElement` で構築し、SVG/HTML 文字列を生成する場合は厳格なエスケープまたは許可リストベースのサニタイズを行う。

### Dynamic evaluation & prototype pollution
```bash
grep -rnE '\beval\(|new Function\(|__proto__|constructor\.prototype' --include='*.{ts,tsx,js,jsx}' .
```
- **危険:** 動的評価や未検証オブジェクトのマージは任意コード実行・プロパティ汚染を招く。
- **安全:** 使わない。入力 JSON 等は明示的なスキーマで検証し、許可キーのみ取り出す。

---

## 使い方

1. 対象を `Glob` で特定
2. 上記 grep を回して hit を列挙
3. hit ごとに context を Read で確認
4. 誤検知を除いた残りを report の Findings に起票（OWASP カテゴリ + ASVS ID を必ず添える）

grep で hit しない = 安全ではない（書き方を変えれば同等に危険なので、パターンはあくまで入口）。
重要なのは **データフロー** と **信頼境界** の確認。
