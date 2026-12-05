"""End-to-end dual-host (Node.js + Wasmtime), dogfooding, and security contract tests.

Verifies the compiled Core WASM linear-memory artifact (`wasm_abi.wasm`) against:
  - ADR-000003: Two-Plane Contract (Plane 1 fail-closed, Plane 2 fail-open)
  - ADR-000004: Profile A schema, strict ev-compare / ev-tree, strict YAML subset
  - ADR-000005: Zero host imports, linear-memory WASM, byte determinism
  - ADR-000006: Single-file Zero-JS HTML5, strict meta CSP SHA-256, XSS defenses
  - ADR-000007: Core WASM UTF-8 envelope ABI and flags bitmask across dual hosts
"""

from __future__ import annotations

import base64
import hashlib
import json
import re
import shutil
import subprocess
from html.parser import HTMLParser
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent
WASM_ARTIFACT = (
    REPO_ROOT / "_build" / "wasm" / "release" / "build" / "wasm_abi" / "wasm_abi.wasm"
)
JS_CLI = REPO_ROOT / "hosts" / "js" / "cli.mjs"
JS_WRAPPER = REPO_ROOT / "hosts" / "js" / "ergoviz-wasm.mjs"
WASMTIME_RUNNER = REPO_ROOT / "hosts" / "wasmtime" / "runner.wat"
ADR_DIR = REPO_ROOT / "docs" / "ADR"

REPO_ADR_IDS = [f"{i:06d}" for i in range(1, 8)]

FORBIDDEN_ELEMENTS = frozenset(
    {
        "script",
        "foreignobject",
        "animate",
        "animatemotion",
        "animatetransform",
        "set",
        "link",
        "img",
        "iframe",
        "object",
        "embed",
        "use",
        "base",
        "form",
    }
)

FORBIDDEN_CSP_TOKENS = (
    "frame-ancestors",
    "sandbox",
    "report-uri",
    "'unsafe-inline'",
    "'unsafe-eval'",
)

REQUIRED_CSP_DIRECTIVES = (
    "default-src 'none'",
    "script-src 'none'",
    "object-src 'none'",
    "img-src 'none'",
    "base-uri 'none'",
    "form-action 'none'",
    "style-src-attr 'none'",
)

UNSAFE_URL_SCHEMES = ("javascript:", "data:", "vbscript:")

DIAGNOSTIC_KEYS = ["code", "plane", "line", "col", "message"]


def _resolve_tool(name: str, fallback: Path | None = None) -> str:
    found = shutil.which(name)
    if found:
        return found
    if fallback is not None and fallback.is_file():
        return str(fallback)
    pytest.fail(f"Required toolchain binary not found: {name} (checked PATH and {fallback})")


def _sha256_hex(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class _SecurityHtmlAuditParser(HTMLParser):
    """Audits every emitted HTML/SVG element and attribute for ADR-000006 invariants."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=False)
        self.head_children: list[tuple[str, dict[str, str | None]]] = []
        self.in_head = False
        self.head_closed = False
        self.details_attrs: list[dict[str, str | None]] = []
        self.links: list[dict[str, str | None]] = []
        self.violations: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        tag_l = tag.lower()
        attr_map: dict[str, str | None] = {}
        for k, v in attrs:
            kl = k.lower()
            attr_map[kl] = v
            if kl == "style":
                self.violations.append(f"Forbidden inline style attribute on <{tag_l}>")
            if kl == "xlink:href":
                self.violations.append(f"Forbidden xlink:href attribute on <{tag_l}>")
            if kl.startswith("on"):
                self.violations.append(f"Forbidden event handler {kl} on <{tag_l}>")
            if kl in ("href", "src") and v is not None:
                compact = re.sub(r"[\x00-\x20]+", "", v).lower()
                for scheme in UNSAFE_URL_SCHEMES:
                    if compact.startswith(scheme):
                        self.violations.append(
                            f"Forbidden URL scheme in {kl}={v!r} on <{tag_l}>"
                        )

        if tag_l == "head":
            self.in_head = True
            return

        if self.in_head and not self.head_closed:
            self.head_children.append((tag_l, attr_map))

        if tag_l in FORBIDDEN_ELEMENTS:
            self.violations.append(f"Forbidden HTML/SVG element <{tag_l}>")

        if tag_l == "details":
            self.details_attrs.append(attr_map)
            if "name" in attr_map:
                self.violations.append("Forbidden exclusive accordion attribute <details name=...>")

        if tag_l == "a":
            self.links.append(attr_map)
            href = attr_map.get("href") or ""
            if href and not href.startswith("#"):
                rel = attr_map.get("rel") or ""
                rel_tokens = set(rel.split())
                if not {"noopener", "noreferrer"}.issubset(rel_tokens):
                    self.violations.append(
                        f"External link {href!r} missing rel='noopener noreferrer' (got {rel!r})"
                    )

    def handle_endtag(self, tag: str) -> None:
        if tag.lower() == "head":
            self.in_head = False
            self.head_closed = True


def verify_html_security_contract(
    html_bytes: bytes,
    *,
    expand_all: bool,
    strict_raw_no_unsafe_tokens: bool = False,
) -> str:
    """Independently verifies ADR-000006 CSP hash, Zero-JS, and XSS invariants."""
    html = html_bytes.decode("utf-8")
    assert html.startswith("<!DOCTYPE html>"), "Output must start with <!DOCTYPE html>"

    # Verify <meta http-equiv="Content-Security-Policy"> is the very first child of <head>.
    csp_head_match = re.search(
        r'<head><meta http-equiv="Content-Security-Policy" content="([^"]+)">',
        html,
    )
    assert csp_head_match is not None, (
        "<meta http-equiv='Content-Security-Policy'> must be the very first child of <head>"
    )
    csp_value = csp_head_match.group(1)

    # Verify single <style>...</style> block and independently compute SHA-256 Base64.
    style_blocks = re.findall(r"<style>(.*?)</style>", html, flags=re.DOTALL)
    assert len(style_blocks) == 1, f"Expected exactly 1 <style> block, found {len(style_blocks)}"
    assert html.lower().count("<style") == 1, "Unexpected extra <style tag in output"
    assert html.lower().count("</style>") == 1, "Unexpected extra </style> tag in output"

    style_inner = style_blocks[0]
    expected_sha256_b64 = base64.b64encode(
        hashlib.sha256(style_inner.encode("utf-8")).digest()
    ).decode("ascii")
    expected_hash_directive = f"style-src-elem 'sha256-{expected_sha256_b64}'"
    assert expected_hash_directive in csp_value, (
        f"CSP style-src-elem hash mismatch: expected {expected_hash_directive!r} in {csp_value!r}"
    )

    for directive in REQUIRED_CSP_DIRECTIVES:
        assert directive in csp_value, f"Missing required CSP directive {directive!r}"
    for forbidden in FORBIDDEN_CSP_TOKENS:
        assert forbidden not in csp_value, f"Forbidden CSP token {forbidden!r} in {csp_value!r}"

    # Verify stylesheet itself never pulls external resources.
    style_lower = style_inner.lower()
    assert "url(" not in style_lower, "Built-in <style> must not contain url("
    assert "@import" not in style_lower, "Built-in <style> must not contain @import"

    # Raw tag / attribute sweeps across the whole HTML document.
    html_lower = html.lower()
    for raw_forbidden in (
        'style="',
        "style='",
        "<script",
        "<foreignobject",
        "<animate",
        "<set",
        "<link",
        "<img",
        "<details name=",
    ):
        assert raw_forbidden not in html_lower, (
            f"Forbidden raw HTML substring {raw_forbidden!r} found in output"
        )
    assert re.search(r"<[^>]*xlink:href", html_lower) is None, (
        "Forbidden xlink:href attribute found inside an HTML/SVG tag"
    )

    if strict_raw_no_unsafe_tokens:
        for token in (
            "javascript:",
            "data:",
            "vbscript:",
            "xlink:href",
            "url(",
            "@import",
        ):
            assert token not in html_lower, (
                f"Unsafe raw token {token!r} leaked into compiled HTML"
            )

    # Full structural DOM audit with Python's stdlib HTMLParser.
    parser = _SecurityHtmlAuditParser()
    parser.feed(html)
    parser.close()
    assert not parser.violations, f"HTML security violations: {parser.violations}"
    assert parser.head_children, "<head> must not be empty"
    first_head_tag, first_head_attrs = parser.head_children[0]
    assert first_head_tag == "meta"
    assert first_head_attrs.get("http-equiv") == "Content-Security-Policy"

    assert parser.details_attrs, "ADR HTML should render section <details> elements"
    for idx, attrs in enumerate(parser.details_attrs):
        if expand_all:
            assert "open" in attrs, f"<details> #{idx} missing open attribute under expand_all=1"
        else:
            assert "open" not in attrs, (
                f"<details> #{idx} unexpectedly has open attribute under expand_all=0"
            )

    return html


def extract_html_body(html: str) -> str:
    idx = html.find("</head>")
    return html[idx + len("</head>") :] if idx >= 0 else html


def parse_and_verify_diagnostics_json(raw_bytes: bytes) -> list[dict[str, object]]:
    text = raw_bytes.decode("utf-8")
    assert "<!DOCTYPE html>" not in text, "Fail-closed error output must not contain HTML"
    parsed = json.loads(text)
    assert isinstance(parsed, list) and len(parsed) >= 1, (
        f"Expected non-empty JSON diagnostic array, got: {text!r}"
    )
    for item in parsed:
        assert isinstance(item, dict)
        assert list(item.keys()) == DIAGNOSTIC_KEYS, (
            f"Unexpected diagnostic key order: {list(item.keys())}"
        )
        assert isinstance(item["code"], str) and item["code"]
        assert item["plane"] in ("plane1", "plane2")
        assert isinstance(item["line"], int) and item["line"] >= 1
        assert isinstance(item["col"], int) and item["col"] >= 1
        assert isinstance(item["message"], str) and item["message"]
    return parsed


@pytest.fixture(scope="module")
def toolchain() -> dict[str, str]:
    return {
        "moon": _resolve_tool("moon", Path.home() / ".moon" / "bin" / "moon"),
        "wasmtime": _resolve_tool(
            "wasmtime", Path.home() / ".wasmtime" / "bin" / "wasmtime"
        ),
        "node": _resolve_tool("node"),
    }


@pytest.fixture(scope="module")
def wasm_binary(toolchain: dict[str, str]) -> Path:
    proc = subprocess.run(
        [toolchain["moon"], "build", "--target", "wasm", "--release"],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 0, (
        f"moon build --target wasm --release failed (rc={proc.returncode}):\n"
        f"STDOUT:\n{proc.stdout}\nSTDERR:\n{proc.stderr}"
    )
    assert WASM_ARTIFACT.is_file(), f"Missing release WASM artifact at {WASM_ARTIFACT}"
    magic = WASM_ARTIFACT.read_bytes()[:4]
    assert magic == b"\x00asm", f"Expected WASM magic header, got {magic!r}"
    return WASM_ARTIFACT


def run_node_cli(
    toolchain: dict[str, str],
    wasm_path: Path,
    input_bytes: bytes,
    *,
    flags: int | None = 0,
    expand_all_flag: bool = False,
) -> subprocess.CompletedProcess[bytes]:
    cmd = [toolchain["node"], str(JS_CLI), "--wasm", str(wasm_path)]
    if expand_all_flag:
        cmd.append("--expand-all")
    if flags is not None:
        cmd.extend(["--flags", str(flags)])
    return subprocess.run(
        cmd,
        cwd=REPO_ROOT,
        input=input_bytes,
        capture_output=True,
        check=False,
    )


def run_wasmtime_cli(
    toolchain: dict[str, str],
    wasm_path: Path,
    input_bytes: bytes,
    *,
    flags: int | None = 0,
) -> subprocess.CompletedProcess[bytes]:
    cmd = [
        toolchain["wasmtime"],
        "run",
        "--preload",
        f"ergoviz={wasm_path}",
    ]
    if flags is not None:
        cmd.extend(["--env", f"ERGOVIZ_FLAGS={flags}"])
    cmd.append(str(WASMTIME_RUNNER))
    return subprocess.run(
        cmd,
        cwd=REPO_ROOT,
        input=input_bytes,
        capture_output=True,
        check=False,
    )


def compile_dual_host(
    toolchain: dict[str, str],
    wasm_path: Path,
    input_bytes: bytes,
    *,
    flags: int = 0,
    expected_exit: int = 0,
) -> bytes:
    node_res = run_node_cli(toolchain, wasm_path, input_bytes, flags=flags)
    wt_res = run_wasmtime_cli(toolchain, wasm_path, input_bytes, flags=flags)

    assert node_res.returncode == expected_exit, (
        f"Node.js host exit code {node_res.returncode} != {expected_exit}\n"
        f"STDERR: {node_res.stderr.decode('utf-8', errors='replace')}\n"
        f"STDOUT: {node_res.stdout[:500].decode('utf-8', errors='replace')}"
    )
    assert wt_res.returncode == expected_exit, (
        f"Wasmtime host exit code {wt_res.returncode} != {expected_exit}\n"
        f"STDERR: {wt_res.stderr.decode('utf-8', errors='replace')}\n"
        f"STDOUT: {wt_res.stdout[:500].decode('utf-8', errors='replace')}"
    )
    assert node_res.stderr == b"", (
        f"Unexpected Node.js stderr: {node_res.stderr.decode('utf-8', errors='replace')}"
    )
    assert wt_res.stderr == b"", (
        f"Unexpected Wasmtime stderr: {wt_res.stderr.decode('utf-8', errors='replace')}"
    )

    node_sha = _sha256_hex(node_res.stdout)
    wt_sha = _sha256_hex(wt_res.stdout)
    assert node_sha == wt_sha, (
        f"Dual-host SHA-256 mismatch (flags={flags}): node={node_sha} vs wasmtime={wt_sha} "
        f"(len {len(node_res.stdout)} vs {len(wt_res.stdout)})"
    )
    assert node_res.stdout == wt_res.stdout
    return node_res.stdout


def test_wasm_module_zero_imports_and_exact_exports(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    script = (
        "import { readFileSync } from 'node:fs';"
        "const mod = new WebAssembly.Module(readFileSync(process.argv[1]));"
        "console.log(JSON.stringify({"
        "  imports: WebAssembly.Module.imports(mod),"
        "  exports: WebAssembly.Module.exports(mod)"
        "}));"
    )
    proc = subprocess.run(
        [toolchain["node"], "--input-type=module", "-e", script, str(wasm_binary)],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=True,
    )
    info = json.loads(proc.stdout)
    assert info["imports"] == [], f"WASM module must have ZERO host imports: {info['imports']}"
    exports_by_name = {entry["name"]: entry["kind"] for entry in info["exports"]}
    assert exports_by_name == {
        "memory": "memory",
        "alloc": "function",
        "dealloc": "function",
        "compile_utf8": "function",
    }, f"Unexpected WASM exports: {exports_by_name}"


@pytest.mark.parametrize("adr_id", REPO_ADR_IDS)
@pytest.mark.parametrize("flags", [0, 1])
def test_dogfood_repo_adrs_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, adr_id: str, flags: int
) -> None:
    adr_path = ADR_DIR / f"{adr_id}.md"
    assert adr_path.is_file(), f"Expected repository ADR at {adr_path}"
    raw_bytes = adr_path.read_bytes()

    html_bytes = compile_dual_host(
        toolchain, wasm_binary, raw_bytes, flags=flags, expected_exit=0
    )
    html = verify_html_security_contract(html_bytes, expand_all=(flags == 1))
    body = extract_html_body(html)
    assert re.search(r'<li>.*?<ul class="ev-list"><li>.*?</ul></li>', body), (
        f"Expected genuine nested <ul> inside <li> for dogfooded ADR {adr_id}"
    )
    assert "\n- " not in body, (
        f"Collapsed raw newline bullet text leaked into rendered HTML for ADR {adr_id}"
    )


def test_host_flag_shorthands_match_canonical_flags(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    raw_bytes = (ADR_DIR / "000001.md").read_bytes()

    # Node --expand-all (without --flags) must match --flags 1 and Wasmtime ERGOVIZ_FLAGS=1.
    canonical_expanded = compile_dual_host(
        toolchain, wasm_binary, raw_bytes, flags=1, expected_exit=0
    )
    node_expand_all = run_node_cli(
        toolchain, wasm_binary, raw_bytes, flags=None, expand_all_flag=True
    )
    assert node_expand_all.returncode == 0
    assert _sha256_hex(node_expand_all.stdout) == _sha256_hex(canonical_expanded)

    # Wasmtime with no ERGOVIZ_FLAGS env must match explicit ERGOVIZ_FLAGS=0.
    canonical_collapsed = compile_dual_host(
        toolchain, wasm_binary, raw_bytes, flags=0, expected_exit=0
    )
    wt_default = run_wasmtime_cli(toolchain, wasm_binary, raw_bytes, flags=None)
    assert wt_default.returncode == 0
    assert _sha256_hex(wt_default.stdout) == _sha256_hex(canonical_collapsed)


@pytest.mark.parametrize("flags", [0, 1])
def test_rich_bilingual_features_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, flags: int
) -> None:
    doc = """---
title: "二言語 ADR と全構造ブロック統合テスト"
date: 2026-06-15
status: proposed
affected_components:
  - compiler
  - docs
tags:
  - wasm
  - security
depends-on:
  - "000001"
  - "000003"
---
# ADR-000099: 二言語 ADR と全構造ブロック統合テスト

## Status

Proposed (depends on [[000001]] and [[000003]]).

## Context

Evaluating compact SVG vs HTML+CSS orthogonal trees and Plane 2 unknown tracking.

## Decision

```ev-compare
options:
  linear: 線形 WASM
  gc: WasmGC
criteria:
  - 可搬性: [高, 中]
  - メモリ効率: [?, high]
  - 実行速度: [low, high]
verdict: linear
```

```ev-tree
title: Flat Checklist
children:
  - Frontmatter validation
  - label: HTML emission
    note: Zero-JS
```

```ev-tree
title: Pipeline
children:
  - label: Layer 1
    children:
      - YAML
      - Markdown
  - label: Layer 2
    note: Pure
    children:
      - HTML
      - SVG
```

```ev-tree
title: 日本語長文見出しを含む大規模アーキテクチャ構成ツリー検証ブロック
children:
  - label: 日本語の非常に長いラベルを持つ子ノードでありコンパクトSVG閾値を超える要素
    note: 長文ノート付きの直交コネクタ描画フォールバック検証
    children:
      - 孫ノード甲の詳細ラベル記述
      - 孫ノード乙の詳細ラベル記述
```

## Consequences

### Pros

- Deterministic single-file HTML5 output across Node.js and Wasmtime.

### Cons / Tradeoffs

- Custom strict YAML subset requires explicit quoting around `: `.

### 未確認

- 実運用環境における巨大 ADR でのピークメモリ使用量。
- 印刷プレビュー時の長大比較表の改ページ挙動。

### 決定を覆す条件（Threshold）

- ピークメモリ使用量が 64 MiB を超過した場合に再設計する。
""".encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain, wasm_binary, doc, flags=flags, expected_exit=0
    )
    html = verify_html_security_contract(html_bytes, expand_all=(flags == 1))
    body = extract_html_body(html)

    # Plane 2 Unknowns card: 2 items + 1 `?` cell = 3
    assert "ev-unknowns-active" in body
    assert '<span class="ev-count-badge">3</span>' in body
    assert "1 unknown rating cell (?) in decision matrices." in body
    assert "ev-revisit-card" in body
    assert "ピークメモリ使用量が 64 MiB を超過した場合に再設計する。" in body

    # Weak cells on verdict (`?` and `low`) suppress uncritical audit notice.
    assert "ev-cell-weak" in body
    assert "ev-weak-badge" in body
    assert "ev-audit-notice" not in body

    # All 3 ev-tree render forms present (and only compact uses inline <svg>).
    assert "ev-tree-flat" in body
    assert "ev-tree-compact" in body
    assert body.count('<svg class="ev-tree-svg"') == 1
    assert 'role="img"' in body
    assert "ev-tree-large" in body
    assert "ev-tree-ortho" in body


def test_english_unknowns_and_revisit_threshold_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    doc = """---
title: English slot headings verification
date: 2026-06-15
status: proposed
affected_components: [compiler]
---
## Status
Proposed
## Context
Testing English `Unknowns` and `Revisit Threshold` slots.
## Decision
Keep both English and Japanese slot headings deterministic.
## Consequences
### Unknowns
- Memory peak on 500-section ADRs.
### Revisit Threshold
- Revisit if WASM binary exceeds 512 KiB.
""".encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain, wasm_binary, doc, flags=0, expected_exit=0
    )
    html = verify_html_security_contract(html_bytes, expand_all=False)
    body = extract_html_body(html)
    assert "ev-unknowns-active" in body
    assert '<span class="ev-count-badge">1</span>' in body
    assert "Memory peak on 500-section ADRs." in body
    assert "ev-revisit-card" in body
    assert "Revisit if WASM binary exceeds 512 KiB." in body


def test_uncritical_verdict_audit_notice_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    def make_doc(cons_body: str, ratings: str = "[high, mid]") -> bytes:
        return (
            "---\n"
            "title: Audit notice test\n"
            "date: 2026-06-15\n"
            "status: proposed\n"
            "affected_components: [compiler]\n"
            "---\n"
            "## Status\nProposed\n"
            "## Context\nComparing two options.\n"
            "## Decision\n"
            "```ev-compare\n"
            "options:\n"
            "  a: Option A\n"
            "  b: Option B\n"
            "criteria:\n"
            f"  - Speed: {ratings}\n"
            "  - Safety: [高, 低]\n"
            "verdict: a\n"
            "```\n"
            "## Consequences\n"
            "### Cons / Tradeoffs\n"
            f"{cons_body}\n"
        ).encode("utf-8")

    # 1. All-High verdict + empty Cons / Tradeoffs -> audit notice fires.
    empty_cons_html = verify_html_security_contract(
        compile_dual_host(toolchain, wasm_binary, make_doc("- none"), flags=0),
        expand_all=False,
    )
    empty_cons_body = extract_html_body(empty_cons_html)
    assert '<aside class="ev-audit-notice" role="note">' in empty_cons_body
    assert "ev-cell-weak" not in empty_cons_body

    # 2. All-High verdict + populated Cons / Tradeoffs -> audit notice suppressed.
    filled_cons_html = verify_html_security_contract(
        compile_dual_host(
            toolchain,
            wasm_binary,
            make_doc("- Higher initial parser implementation cost."),
            flags=0,
        ),
        expand_all=False,
    )
    filled_cons_body = extract_html_body(filled_cons_html)
    assert "ev-audit-notice" not in filled_cons_body
    assert "ev-cell-weak" not in filled_cons_body

    # 3. Weak cell + empty Cons / Tradeoffs -> weak cell fires, audit notice suppressed.
    weak_html = verify_html_security_contract(
        compile_dual_host(
            toolchain, wasm_binary, make_doc("- なし", ratings="[mid, high]"), flags=0
        ),
        expand_all=False,
    )
    weak_body = extract_html_body(weak_html)
    assert "ev-cell-weak" in weak_body
    assert "ev-audit-notice" not in weak_body


def test_adversarial_xss_rawtext_and_url_schemes_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    adversarial = (
        "---\n"
        'title: "</style><script>alert(1)</script> & Adversarial"\n'
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\n"
        "Proposed\n"
        "## Context\n"
        "RAWTEXT payload: </style><script>alert(1)</script>\n\n"
        "HTML payload: <img src=x onerror=alert(1)>\n\n"
        "Unsafe links: "
        "[x1](javascript:alert(1)) "
        "[x2](JavaScript:alert(1)) "
        "[x3](java\tscript:alert(1)) "
        "[x4](data:text/html,hi) "
        "[x5](vbscript:msgbox) "
        "[x6](mailto:user@example.com?subject=x%0d%0aBcc:evil@example.com) "
        "[x7](https://example.com/hello world)\n\n"
        "Safe links: [Docs](https://example.com/a?x=1&y=2) and [Local](#decision).\n"
        "## Decision\n"
        "Reject or escape all untrusted HTML and unsafe URL schemes.\n"
        "## Consequences\n"
        "### Unknowns\n"
        "- Escaped unknown: <img src=x onerror=alert(2)>\n"
    ).encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain, wasm_binary, adversarial, flags=0, expected_exit=0
    )
    html = verify_html_security_contract(
        html_bytes,
        expand_all=False,
        strict_raw_no_unsafe_tokens=True,
    )
    body = extract_html_body(html)
    assert body.count('<span class="ev-blocked-link">') == 7
    assert '<span class="ev-blocked-link">x6</span>' in body
    assert '<span class="ev-blocked-link">x7</span>' in body
    assert "mailto:" not in body
    assert "&lt;/style&gt;&lt;script&gt;alert(1)&lt;/script&gt;" in body
    assert "&lt;img src=x onerror=alert(1)&gt;" in body
    assert (
        '<a class="ev-link ev-link-external" href="https://example.com/a?x=1&amp;y=2" '
        'rel="noopener noreferrer">Docs</a>'
    ) in body
    assert '<a class="ev-link ev-link-fragment" href="#decision">Local</a>' in body


PLANE1_ERROR_CASES = [
    (
        "missing_frontmatter",
        "## Status\nProposed\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        "E_FM_MISSING",
    ),
    (
        "invalid_calendar_date",
        "---\ntitle: Leap\ndate: 2026-02-29\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        "E_FM_INVALID_DATE",
    ),
    (
        "unknown_frontmatter_key",
        "---\ntitle: Extra\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n"
        "mystery: true\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        "E_FM_UNKNOWN_KEY",
    ),
    (
        "section_out_of_order",
        "---\ntitle: Order\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Decision\nD\n## Context\nC\n## Consequences\nE\n",
        "E_SECTION_ORDER",
    ),
    (
        "compare_col_mismatch",
        "---\ntitle: Col\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\n"
        "```ev-compare\noptions:\n  a: A\n  b: B\ncriteria:\n  - Speed: [high]\nverdict: a\n```\n"
        "## Consequences\nE\n",
        "E_COMPARE_COL_MISMATCH",
    ),
    (
        "compare_unknown_verdict",
        "---\ntitle: Verdict\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\n"
        "```ev-compare\noptions:\n  a: A\n  b: B\ncriteria:\n  - Speed: [high, low]\nverdict: ghost\n```\n"
        "## Consequences\nE\n",
        "E_COMPARE_UNKNOWN_VERDICT",
    ),
    (
        "tree_empty_children",
        "---\ntitle: Tree\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\n"
        "```ev-tree\ntitle: Root\nchildren: []\n```\n"
        "## Consequences\nE\n",
        "E_TREE_EMPTY_CHILDREN",
    ),
    (
        "yaml_anchor",
        "---\ntitle: &a Anchored\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        None,
    ),
    (
        "yaml_alias",
        "---\ntitle: *a\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        None,
    ),
    (
        "yaml_merge_key",
        "---\ntitle: Merge\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n"
        "<<: other\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        None,
    ),
    (
        "malformed_adr_ref",
        "---\ntitle: Ref\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nSee [[123]].\n## Decision\nD\n## Consequences\nE\n",
        "E_INVALID_ADR_REF",
    ),
    (
        "malformed_compare_in_4space_list",
        "---\ntitle: List compare\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "## Status\nP\n## Context\nC\n## Decision\n"
        "1. Evaluate:\n\n"
        "    ```ev-compare\n"
        "    options:\n"
        "      a: A\n"
        "      b: B\n"
        "    criteria:\n"
        "      - Speed: [high, bad_rating]\n"
        "    verdict: a\n"
        "    ```\n"
        "2. Done\n"
        "## Consequences\nE\n",
        "E_COMPARE_INVALID_RATING",
    ),
    (
        "content_before_first_h2_paragraph",
        "---\ntitle: Preamble\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "# Heading\n\nStray preamble.\n\n"
        "## Status\nP\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        "E_CONTENT_BEFORE_SECTION",
    ),
    (
        "duplicate_h1_before_first_h2",
        "---\ntitle: Dup H1\ndate: 2026-06-15\nstatus: proposed\naffected_components: [compiler]\n---\n"
        "# First H1\n# Second H1\n"
        "## Status\nP\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        "E_CONTENT_BEFORE_SECTION",
    ),
]


@pytest.mark.parametrize(
    ("case_name", "markdown_src", "expected_code"),
    PLANE1_ERROR_CASES,
    ids=[case[0] for case in PLANE1_ERROR_CASES],
)
def test_plane1_fail_closed_dual_host(
    toolchain: dict[str, str],
    wasm_binary: Path,
    case_name: str,
    markdown_src: str,
    expected_code: str | None,
) -> None:
    del case_name
    out_bytes = compile_dual_host(
        toolchain, wasm_binary, markdown_src.encode("utf-8"), flags=0, expected_exit=1
    )
    diags = parse_and_verify_diagnostics_json(out_bytes)
    assert all(d["plane"] == "plane1" for d in diags)
    if expected_code is not None:
        codes = {d["code"] for d in diags}
        assert expected_code in codes, f"Expected {expected_code} in {codes} ({diags})"


@pytest.mark.parametrize(
    ("case_name", "raw_input", "flags", "expected_code"),
    [
        ("invalid_utf8_ff_fe_fd", b"\xff\xfe\xfd", 0, "E_INVALID_UTF8"),
        ("invalid_utf8_truncated_jp", b"\xe6\x97", 0, "E_INVALID_UTF8"),
        ("unknown_flags_2", b"---\ntitle: X\n---\n", 2, "E_WASM_UNKNOWN_FLAGS"),
        ("unknown_flags_neg1", b"---\ntitle: X\n---\n", -1, "E_WASM_UNKNOWN_FLAGS"),
        ("empty_zero_bytes", b"", 0, "E_FM_MISSING"),
    ],
    ids=[
        "invalid_utf8_ff_fe_fd",
        "invalid_utf8_truncated_jp",
        "unknown_flags_2",
        "unknown_flags_neg1",
        "empty_zero_bytes",
    ],
)
def test_wasm_boundary_errors_dual_host(
    toolchain: dict[str, str],
    wasm_binary: Path,
    case_name: str,
    raw_input: bytes,
    flags: int,
    expected_code: str,
) -> None:
    del case_name
    out_bytes = compile_dual_host(
        toolchain, wasm_binary, raw_input, flags=flags, expected_exit=1
    )
    diags = parse_and_verify_diagnostics_json(out_bytes)
    codes = {d["code"] for d in diags}
    assert expected_code in codes, f"Expected {expected_code} in {codes} ({diags})"


def test_js_esm_wrapper_api_and_repeated_invocations(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    assert JS_WRAPPER.is_file()
    script = """
import { readFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

const { loadErgoViz } = await import(pathToFileURL(process.argv[1]).href);
const wasmBytes = readFileSync(process.argv[2]);
const adrText = readFileSync(process.argv[3], "utf8");
const ev = await loadErgoViz(wasmBytes);

const r0 = ev.compile(adrText);
const r1 = ev.compile(adrText, { expandAll: true });
const rBadUtf8 = ev.compileRawBytes(new Uint8Array([0xff, 0xfe, 0xfd]), 0);
const rBadFlags = ev.compile(adrText, { flags: 2 });

// Repeated invocations must stay byte-identical without leaking or corrupting memory.
let stable = true;
for (let i = 0; i < 15; i += 1) {
  const again = ev.compile(adrText);
  if (!again.ok || again.html !== r0.html) {
    stable = false;
    break;
  }
}

console.log(JSON.stringify({
  r0_ok: r0.ok,
  r1_ok: r1.ok,
  r0_has_open: r0.html.includes('<details class="ev-section" open>'),
  r1_has_open: r1.html.includes('<details class="ev-section" open>'),
  bad_utf8_code: rBadUtf8.diagnostics?.[0]?.code ?? null,
  bad_flags_code: rBadFlags.diagnostics?.[0]?.code ?? null,
  stable,
}));
"""
    proc = subprocess.run(
        [
            toolchain["node"],
            "--input-type=module",
            "-e",
            script,
            str(JS_WRAPPER),
            str(wasm_binary),
            str(ADR_DIR / "000007.md"),
        ],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=True,
    )
    summary = json.loads(proc.stdout)
    assert summary == {
        "r0_ok": True,
        "r1_ok": True,
        "r0_has_open": False,
        "r1_has_open": True,
        "bad_utf8_code": "E_INVALID_UTF8",
        "bad_flags_code": "E_WASM_UNKNOWN_FLAGS",
        "stable": True,
    }


def test_indented_ev_compare_exact_column_and_list_fences_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    indented_bad = (
        "---\n"
        "title: Indented compare col\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\n"
        "## Context\n"
        "## Decision\n"
        "  ```ev-compare\n"
        "  options:\n"
        "    a: Option A\n"
        "    b: Option B\n"
        "  criteria:\n"
        "    - Speed: [high, bad_token]\n"
        "  verdict: a\n"
        "  ```\n"
        "## Consequences\n"
    ).encode("utf-8")
    err_bytes = compile_dual_host(
        toolchain, wasm_binary, indented_bad, flags=0, expected_exit=1
    )
    diags = parse_and_verify_diagnostics_json(err_bytes)
    assert len(diags) == 1
    assert diags[0]["code"] == "E_COMPARE_INVALID_RATING"
    assert diags[0]["line"] == 15
    assert diags[0]["col"] == 21


def test_unknowns_placeholder_clear_and_table_nonzero_badge_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    clear_doc = (
        "---\n"
        "title: Placeholder unknowns clear\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\nProposed\n"
        "## Context\nNo open questions.\n"
        "## Decision\nKeep placeholder filter symmetric.\n"
        "## Consequences\n"
        "### 未確認\n"
        "- なし\n"
    ).encode("utf-8")
    clear_html = verify_html_security_contract(
        compile_dual_host(toolchain, wasm_binary, clear_doc, flags=0, expected_exit=0),
        expand_all=False,
    )
    clear_body = extract_html_body(clear_html)
    assert "ev-unknowns-clear" in clear_body
    assert "ev-unknowns-active" not in clear_body
    assert '<span class="ev-count-badge">0</span>' in clear_body
    assert "No explicit unknowns recorded." in clear_body

    table_doc = (
        "---\n"
        "title: Table unknowns badge\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\nProposed\n"
        "## Context\nOpen measurements.\n"
        "## Decision\nTrack structured unknowns in a table.\n"
        "## Consequences\n"
        "### Unknowns\n"
        "| Question | Status |\n"
        "| --- | --- |\n"
        "| Memory ceiling | Pending |\n"
        "| なし | - |\n"
        "| Print pagination | Pending |\n"
    ).encode("utf-8")
    table_html = verify_html_security_contract(
        compile_dual_host(toolchain, wasm_binary, table_doc, flags=0, expected_exit=0),
        expand_all=False,
    )
    table_body = extract_html_body(table_html)
    assert "ev-unknowns-active" in table_body
    assert '<span class="ev-count-badge">2</span>' in table_body


def test_input_too_large_rejected_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    oversized = b"a" * 4_194_305
    err_bytes = compile_dual_host(
        toolchain, wasm_binary, oversized, flags=0, expected_exit=1
    )
    diags = parse_and_verify_diagnostics_json(err_bytes)
    assert len(diags) == 1
    assert diags[0]["code"] == "E_INPUT_TOO_LARGE"
    assert diags[0]["plane"] == "plane1"
    assert diags[0]["line"] == 1
    assert diags[0]["col"] == 1


def test_adversarial_linear_time_inline_floods_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    flood_links = "[a]((" * 10000 + "])"
    flood_stars = "***x " * 10000 + "* "
    doc = (
        "---\n"
        "title: Linear time inline stress test\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\nProposed\n"
        "## Context\n"
        f"{flood_links}\n\n"
        f"{flood_stars}\n"
        "## Decision\nLinear inline parsing.\n"
        "## Consequences\nNo quadratic blowup.\n"
    ).encode("utf-8")
    html_bytes = compile_dual_host(
        toolchain, wasm_binary, doc, flags=0, expected_exit=0
    )
    verify_html_security_contract(html_bytes, expand_all=False)
