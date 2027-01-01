"""End-to-end dual-host (Node.js + Wasmtime), dogfooding, and security contract tests.

Verifies the compiled Core WASM linear-memory artifact (`wasm_abi.wasm`) against:
  - ADR-000003: Two-Plane Contract (Plane 1 fail-closed, Plane 2 fail-open)
  - ADR-000004: Profile A schema, strict ev-compare / ev-tree, strict YAML subset
  - ADR-000005: Zero host imports, linear-memory WASM, byte determinism
  - ADR-000006: Single-file Zero-JS HTML5, strict meta CSP SHA-256, XSS defenses
  - ADR-000007: Core WASM UTF-8 envelope ABI and flags bitmask across dual hosts
  - ADR-000008: Optional docdag.yaml schema injection and compile_utf8_with_config ABI
  - ADR-000009: Structured bold-lead slots, nested list tables, ev-flow, and ev-metrics
  - ADR-000013: Single-column ADR layout, lineage header, open-items summary, consequence ledger, and HTML/SVG figures
"""

from __future__ import annotations

import base64
import hashlib
import json
import re
import shutil
import subprocess
import tempfile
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
DOCDAG_CONFIG = REPO_ROOT / "docdag.yaml"
ADR_DIR = REPO_ROOT / "docs" / "ADR"

REPO_ADR_IDS = [f"{i:06d}" for i in range(1, 11)]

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
        "input",
        "label",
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
    """Audits every emitted HTML/SVG element and attribute for ADR-000006 and ADR-000009 invariants."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=False)
        self.head_children: list[tuple[str, dict[str, str | None]]] = []
        self.in_head = False
        self.head_closed = False
        self.details_attrs: list[dict[str, str | None]] = []
        self.links: list[dict[str, str | None]] = []
        self.seen_ids: dict[str, str] = {}
        self.violations: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        tag_l = tag.lower()
        attr_map: dict[str, str | None] = {}
        for k, v in attrs:
            kl = k.lower()
            attr_map[kl] = v
            if kl == "id":
                if not v:
                    self.violations.append(f"Empty HTML id attribute on <{tag_l}>")
                elif v in self.seen_ids:
                    self.violations.append(
                        f"Duplicate HTML id attribute {v!r} on <{tag_l}> "
                        f"(first seen on <{self.seen_ids[v]}>)"
                    )
                else:
                    self.seen_ids[v] = tag_l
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


def find_unresolved_compiler_fragments(
    parser: _SecurityHtmlAuditParser,
) -> list[str]:
    """Return compiler-generated href="#..." fragments whose target id is missing."""
    unresolved: list[str] = []
    for attrs in parser.links:
        href = attrs.get("href") or ""
        if not href.startswith("#"):
            continue
        class_tokens = set((attrs.get("class") or "").split())
        if "ev-link-fragment" in class_tokens:
            continue
        target_id = href[1:]
        if not target_id or target_id not in parser.seen_ids:
            unresolved.append(href)
    return unresolved


def extract_section_classes(body: str) -> list[str]:
    """Return rendered section modifier classes in document order."""
    return re.findall(r'<section class="ev-section (ev-section-[a-z]+)"', body)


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
        "<form",
        "<input",
        "<label",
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

    unresolved = find_unresolved_compiler_fragments(parser)
    assert not unresolved, f"Unresolved compiler fragment hrefs: {unresolved}"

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
    sort_keys = [
        (item["line"], item["col"], item["code"], item["message"], item["plane"])
        for item in parsed
    ]
    assert sort_keys == sorted(sort_keys), (
        f"Diagnostics JSON must be deterministically sorted, got: {parsed!r}"
    )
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
    config_path: Path | str | None = None,
    config_bytes: bytes | None = None,
    tmp_path: Path | None = None,
    extra_args: list[str] | None = None,
) -> subprocess.CompletedProcess[bytes]:
    if config_path is not None and config_bytes is not None:
        raise ValueError("Pass either config_path or config_bytes, not both")

    def _invoke(
        resolved_cfg_path: Path | str | None,
    ) -> subprocess.CompletedProcess[bytes]:
        cmd = [toolchain["node"], str(JS_CLI), "--wasm", str(wasm_path)]
        if resolved_cfg_path is not None:
            cmd.extend(["--config", str(resolved_cfg_path)])
        if expand_all_flag:
            cmd.append("--expand-all")
        if flags is not None:
            cmd.extend(["--flags", str(flags)])
        if extra_args:
            cmd.extend(extra_args)
        return subprocess.run(
            cmd,
            cwd=REPO_ROOT,
            input=input_bytes,
            capture_output=True,
            check=False,
        )

    if config_bytes is not None:
        with tempfile.TemporaryDirectory(
            dir=str(tmp_path) if tmp_path is not None else None
        ) as tmp_dir:
            cfg_file = Path(tmp_dir) / "docdag.yaml"
            cfg_file.write_bytes(config_bytes)
            return _invoke(cfg_file)
    return _invoke(config_path)


def run_wasmtime_cli(
    toolchain: dict[str, str],
    wasm_path: Path,
    input_bytes: bytes,
    *,
    flags: int | None = 0,
    config_bytes: bytes | None = None,
    config_len_env: str | int | None = None,
) -> subprocess.CompletedProcess[bytes]:
    cmd = [
        toolchain["wasmtime"],
        "run",
        "--preload",
        f"ergoviz={wasm_path}",
    ]
    if flags is not None:
        cmd.extend(["--env", f"ERGOVIZ_FLAGS={flags}"])
    stdin_bytes = input_bytes
    if config_bytes is not None:
        effective_len = (
            str(len(config_bytes)) if config_len_env is None else str(config_len_env)
        )
        cmd.extend(["--env", f"ERGOVIZ_CONFIG_LEN={effective_len}"])
        stdin_bytes = config_bytes + input_bytes
    elif config_len_env is not None:
        cmd.extend(["--env", f"ERGOVIZ_CONFIG_LEN={config_len_env}"])
    cmd.append(str(WASMTIME_RUNNER))
    return subprocess.run(
        cmd,
        cwd=REPO_ROOT,
        input=stdin_bytes,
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
    config_bytes: bytes | None = None,
    config_path: Path | str | None = None,
    tmp_path: Path | None = None,
) -> bytes:
    if config_path is not None and config_bytes is not None:
        raise ValueError("Pass either config_path or config_bytes, not both")
    wt_config_bytes = (
        Path(config_path).read_bytes() if config_path is not None else config_bytes
    )
    node_res = run_node_cli(
        toolchain,
        wasm_path,
        input_bytes,
        flags=flags,
        config_path=config_path,
        config_bytes=config_bytes,
        tmp_path=tmp_path,
    )
    wt_res = run_wasmtime_cli(
        toolchain,
        wasm_path,
        input_bytes,
        flags=flags,
        config_bytes=wt_config_bytes,
    )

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
        "compile_utf8_with_config": "function",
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
    assert re.search(
        r'<li[^>]*>.*?<ul class="ev-list">.*?<li[^>]*>.*?</ul>.*?</li>', body
    ), f"Expected genuine nested <ul> inside <li> for dogfooded ADR {adr_id}"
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

    # Header state and note
    assert '<header class="ev-lineage ev-is-proposed">' in body
    assert (
        '<p class="ev-state"><strong class="ev-state-word">proposed</strong>'
        '<span class="ev-state-note">Not binding yet</span></p>'
    ) in body
    assert '<span class="ev-id">ADR-000099</span>' in body
    assert '<p class="ev-choice">Recommended: <a href="#ev-cmp-1">線形 WASM</a></p>' in body

    # Open items in ev-out: 2 unknown items + 1 `?` cell = 3; 1 weak cell (`low`); revisit threshold
    assert '<div class="ev-open ev-open-revisit">' in body
    assert "ピークメモリ使用量が 64 MiB を超過した場合に再設計する。" in body
    assert (
        '<div class="ev-open ev-open-weak"><p class="ev-open-title">'
        '<span>Weak ratings</span><span class="ev-open-count">1</span></p>'
    ) in body
    assert "実行速度: low" in body
    assert (
        '<div class="ev-open ev-open-unknowns"><p class="ev-open-title">'
        '<span>Unknowns</span><span class="ev-open-count">3</span></p>'
    ) in body
    assert "1 cell rated ? in the comparison" in body

    # Weak cells on verdict (`?` and `low`) suppress uncritical audit notice.
    assert '<figure class="ev-compare-figure" id="ev-cmp-1">' in body
    assert "ev-cell-weak" in body
    assert "ev-weak-badge" in body
    assert "ev-audit-notice" not in body

    # All 3 ev-tree render forms present, each rendered exactly once.
    assert "ev-figure ev-tree-figure ev-tree-flat" in body
    assert "ev-figure ev-tree-figure ev-tree-compact" in body
    assert body.count('<svg class="ev-tree-svg"') == 1
    tree_title_ids = re.findall(r'<title id="(ev-tree-title-\d+)">Pipeline</title>', body)
    assert len(tree_title_ids) == 1
    assert 'role="img"' in body
    assert "ev-figure ev-tree-figure ev-tree-large" in body
    assert "ev-tree-ortho" in body

    # Consequence ledger, section order, and related ADR table
    assert "ev-ledger" in body
    assert "ev-entry-gain" in body
    assert "ev-entry-loss" in body
    assert "ev-entry-unknown" in body
    assert "ev-entry-revisit" in body
    assert extract_section_classes(body) == [
        "ev-section-decision",
        "ev-section-consequences",
        "ev-section-context",
        "ev-section-status",
        "ev-section-related",
    ]
    assert '<table class="ev-ref-table">' in body
    assert '<tr id="ev-ref-000001"><th scope="row">000001</th><td>depends-on</td></tr>' in body
    assert '<tr id="ev-ref-000003"><th scope="row">000003</th><td>depends-on</td></tr>' in body
    assert '<a class="ev-adr-ref" href="#ev-ref-000001">000001</a>' in body
    assert '<a class="ev-adr-ref" href="#ev-ref-000003">000003</a>' in body
    assert "[[000001]]" not in body
    assert "[[000003]]" not in body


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
    assert '<header class="ev-lineage ev-is-proposed">' in body
    assert (
        '<p class="ev-state"><strong class="ev-state-word">proposed</strong>'
        '<span class="ev-state-note">Not binding yet</span></p>'
    ) in body
    assert (
        '<div class="ev-open ev-open-unknowns"><p class="ev-open-title">'
        '<span>Unknowns</span><span class="ev-open-count">1</span></p>'
    ) in body
    assert "Memory peak on 500-section ADRs." in body
    assert '<div class="ev-open ev-open-revisit">' in body
    assert "Revisit if WASM binary exceeds 512 KiB." in body
    assert "ev-entry-unknown" in body
    assert "ev-entry-revisit" in body
    assert extract_section_classes(body) == [
        "ev-section-decision",
        "ev-section-consequences",
        "ev-section-context",
    ]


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
    assert (
        '<div class="ev-open ev-open-weak"><p class="ev-open-title">'
        "<span>No tradeoffs recorded</span></p>"
    ) in empty_cons_body
    assert "Every criterion rates the recommended option highest" in empty_cons_body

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
    assert "ev-open-weak" not in filled_cons_body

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
    assert (
        '<div class="ev-open ev-open-weak"><p class="ev-open-title">'
        '<span>Weak ratings</span><span class="ev-open-count">1</span></p>'
    ) in weak_body
    assert "Speed: mid" in weak_body
    assert "No tradeoffs recorded" not in weak_body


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
    # 7 blocked links render once in Context (no duplicated archive).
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
const r1Flags = ev.compile(adrText, { flags: 1 });
const rBadUtf8 = ev.compileRawBytes(new Uint8Array([0xff, 0xfe, 0xfd]), 0);
const rBadFlags = ev.compile(adrText, { flags: 2 });

const expandDoc = [
  "---",
  "title: Expand details check",
  "date: 2026-06-15",
  "status: proposed",
  "affected_components: [compiler]",
  "---",
  "## Status",
  "Proposed",
  "## Context",
  "Context.",
  "## Decision",
  "### 1. First clause",
  "Details one.",
  "### 2. Second clause",
  "Details two.",
  "## Consequences",
  "Done.",
].join("\\n");
const e0 = ev.compile(expandDoc);
const e1 = ev.compile(expandDoc, { expandAll: true });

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
  r1_matches_flags1: r1.html === r1Flags.html,
  e0_has_index_more: e0.html.includes('<details class="ev-index-more">'),
  e0_has_open: e0.html.includes('<details class="ev-index-more" open>'),
  e1_has_open: e1.html.includes('<details class="ev-index-more" open>'),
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
        "r1_matches_flags1": True,
        "e0_has_index_more": True,
        "e0_has_open": False,
        "e1_has_open": True,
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
    assert (
        '<div class="ev-open ev-open-unknowns ev-open-none">'
        '<p class="ev-open-title"><span>No unknowns recorded</span></p></div>'
    ) in clear_body
    assert "ev-open-count" not in clear_body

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
    assert (
        '<div class="ev-open ev-open-unknowns"><p class="ev-open-title">'
        '<span>Unknowns</span><span class="ev-open-count">2</span></p>'
    ) in table_body
    assert "ev-open-none" not in table_body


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


SYNTHETIC_JP_4DIGIT_CONFIG = """\
preset: adr
id_width: 4
edges:
  - name: supersedes
  - name: depends-on
sections:
  level: 2
  ordered: true
  required:
    - "コンテキスト"
    - "決定"
    - "根拠（調査結果・出典）|根拠"
    - "検討した代替案|代替案と棄却理由"
    - "影響とトレードオフ|帰結"
    - "関連ADR"
""".encode("utf-8")

SYNTHETIC_JP_4DIGIT_ADR = """\
---
title: "4桁IDと日本語セクション設定注入テスト"
date: 2026-06-15
status: accepted
depends-on:
  - "0049"
---
# ADR-0050: 4桁IDと日本語セクション設定注入テスト

## コンテキスト

先行決定 [[0049]] を踏まえ、複数リポジトリの異なる見出し体系を単一バイナリで扱う。

## 決定

設定注入によりスキーマ駆動の検証と描画を行う。

```ev-compare
options:
  inject: スキーマ注入
  fork: リポジトリ別フォーク
criteria:
  - 保守性: [高, 低]
  - 初期検証コスト: [?, 中]
verdict: inject
```

```ev-tree
title: Schema Pipeline
children:
  - label: Config
    children:
      - Parse YAML
      - Build Schema
  - label: Document
    note: Pure
    children:
      - Validate
      - Render
```

## 根拠

ベンチマークおよび [[0049]] の運用実績から、設定ファイル経由の注入が最小複雑度である。

## 代替案と棄却理由

- リポジトリごとにコンパイラを分岐させる案は保守負荷が高いため棄却した。

## 帰結

### 未確認

- 1000件規模の多言語コーパスでの一括変換時間。

### 決定を覆す条件

- 設定パーサが許容メモリ上限を超過した場合に見直す。

## 関連ADR

- [[0049]]: 基礎スキーマ方針
""".encode("utf-8")


@pytest.mark.parametrize("adr_id", REPO_ADR_IDS)
@pytest.mark.parametrize("flags", [0, 1])
def test_dogfood_repo_adrs_with_docdag_yaml_parity_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, adr_id: str, flags: int
) -> None:
    assert DOCDAG_CONFIG.is_file(), f"Expected repository config at {DOCDAG_CONFIG}"
    adr_path = ADR_DIR / f"{adr_id}.md"
    assert adr_path.is_file(), f"Expected repository ADR at {adr_path}"
    raw_bytes = adr_path.read_bytes()

    without_cfg = compile_dual_host(
        toolchain, wasm_binary, raw_bytes, flags=flags, expected_exit=0
    )
    with_cfg = compile_dual_host(
        toolchain,
        wasm_binary,
        raw_bytes,
        flags=flags,
        expected_exit=0,
        config_path=DOCDAG_CONFIG,
    )
    assert _sha256_hex(with_cfg) == _sha256_hex(without_cfg), (
        f"Config-injected output diverged from default Profile A for ADR {adr_id} (flags={flags})"
    )
    assert with_cfg == without_cfg
    verify_html_security_contract(with_cfg, expand_all=(flags == 1))


@pytest.mark.parametrize("flags", [0, 1])
def test_empty_config_matches_default_profile_a_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path, flags: int
) -> None:
    raw_bytes = (ADR_DIR / "000008.md").read_bytes()
    default_html = compile_dual_host(
        toolchain, wasm_binary, raw_bytes, flags=flags, expected_exit=0
    )
    empty_cfg_html = compile_dual_host(
        toolchain,
        wasm_binary,
        raw_bytes,
        flags=flags,
        expected_exit=0,
        config_bytes=b"",
        tmp_path=tmp_path,
    )
    assert _sha256_hex(empty_cfg_html) == _sha256_hex(default_html)
    assert empty_cfg_html == default_html

    # Wasmtime with ERGOVIZ_CONFIG_LEN omitted must also match explicit ERGOVIZ_CONFIG_LEN=0.
    wt_omitted = run_wasmtime_cli(toolchain, wasm_binary, raw_bytes, flags=flags)
    assert wt_omitted.returncode == 0
    assert wt_omitted.stderr == b""
    assert _sha256_hex(wt_omitted.stdout) == _sha256_hex(default_html)


def test_js_esm_wrapper_config_api_and_empty_config_parity(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    assert JS_WRAPPER.is_file()
    assert DOCDAG_CONFIG.is_file()
    adr_path = ADR_DIR / "000008.md"
    raw_bytes = adr_path.read_bytes()
    expected_sha0 = _sha256_hex(
        compile_dual_host(toolchain, wasm_binary, raw_bytes, flags=0, expected_exit=0)
    )
    expected_sha1 = _sha256_hex(
        compile_dual_host(toolchain, wasm_binary, raw_bytes, flags=1, expected_exit=0)
    )

    script = """
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

const sha = (bytes) => createHash("sha256").update(bytes).digest("hex");
const { loadErgoViz, compileRawBytesWithConfig } = await import(
  pathToFileURL(process.argv[1]).href
);
const wasmBytes = readFileSync(process.argv[2]);
const adrBytes = readFileSync(process.argv[3]);
const adrText = adrBytes.toString("utf8");
const cfgBytes = readFileSync(process.argv[4]);
const cfgText = cfgBytes.toString("utf8");

const ev = await loadErgoViz(wasmBytes);

const base0 = ev.compile(adrText);
const base1 = ev.compile(adrText, { expandAll: true });
const cfg0 = ev.compile(adrText, { configYaml: cfgText });
const cfg1 = ev.compile(adrText, { configYaml: cfgText, expandAll: true });
const emptyYaml0 = ev.compile(adrText, { configYaml: "" });
const emptyRaw0 = ev.compileRawBytesWithConfig(adrBytes, new Uint8Array(0), 0);
const emptyRaw1 = ev.compileRawBytesWithConfig(adrBytes, new Uint8Array(0), 1);
const directCfg0 = compileRawBytesWithConfig(ev, adrBytes, cfgBytes, 0);
const badCfg = ev.compile(adrText, { configYaml: "preset: spec\\n" });

let stable = true;
for (let i = 0; i < 15; i += 1) {
  const again = ev.compile(adrText, { configYaml: cfgText });
  if (!again.ok || again.html !== base0.html) {
    stable = false;
    break;
  }
}

console.log(JSON.stringify({
  base0_ok: base0.ok,
  base1_ok: base1.ok,
  cfg0_ok: cfg0.ok,
  cfg1_ok: cfg1.ok,
  empty_yaml0_ok: emptyYaml0.ok,
  empty_raw0_ok: emptyRaw0.ok,
  empty_raw1_ok: emptyRaw1.ok,
  direct_cfg0_ok: directCfg0.ok,
  sha_base0: sha(base0.rawBytes),
  sha_base1: sha(base1.rawBytes),
  sha_cfg0: sha(cfg0.rawBytes),
  sha_cfg1: sha(cfg1.rawBytes),
  sha_empty_yaml0: sha(emptyYaml0.rawBytes),
  sha_empty_raw0: sha(emptyRaw0.rawBytes),
  sha_empty_raw1: sha(emptyRaw1.rawBytes),
  sha_direct_cfg0: sha(directCfg0.rawBytes),
  bad_cfg_ok: badCfg.ok,
  bad_cfg_status: badCfg.status,
  bad_cfg_code: badCfg.diagnostics?.[0]?.code ?? null,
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
            str(adr_path),
            str(DOCDAG_CONFIG),
        ],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=True,
    )
    summary = json.loads(proc.stdout)
    assert summary == {
        "base0_ok": True,
        "base1_ok": True,
        "cfg0_ok": True,
        "cfg1_ok": True,
        "empty_yaml0_ok": True,
        "empty_raw0_ok": True,
        "empty_raw1_ok": True,
        "direct_cfg0_ok": True,
        "sha_base0": expected_sha0,
        "sha_base1": expected_sha1,
        "sha_cfg0": expected_sha0,
        "sha_cfg1": expected_sha1,
        "sha_empty_yaml0": expected_sha0,
        "sha_empty_raw0": expected_sha0,
        "sha_empty_raw1": expected_sha1,
        "sha_direct_cfg0": expected_sha0,
        "bad_cfg_ok": False,
        "bad_cfg_status": 1,
        "bad_cfg_code": "E_CONFIG_UNSUPPORTED_PRESET",
        "stable": True,
    }


@pytest.mark.parametrize("flags", [0, 1])
def test_synthetic_jp_4digit_corpus_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path, flags: int
) -> None:
    html_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        SYNTHETIC_JP_4DIGIT_ADR,
        flags=flags,
        expected_exit=0,
        config_bytes=SYNTHETIC_JP_4DIGIT_CONFIG,
        tmp_path=tmp_path,
    )
    html = verify_html_security_contract(html_bytes, expand_all=(flags == 1))
    body = extract_html_body(html)

    assert '<header class="ev-lineage ev-is-accepted">' in body
    assert (
        '<p class="ev-state"><strong class="ev-state-word">accepted</strong>'
        '<span class="ev-state-note">Binding</span></p>'
    ) in body
    assert '<span class="ev-id">ADR-0050</span>' in body
    assert "ev-components" not in body
    assert '<a class="ev-edge-id" href="#ev-ref-0049">0049</a>' in body
    assert '<a class="ev-adr-ref" href="#ev-ref-0049">0049</a>' in body
    assert "[[0049]]" not in body

    assert extract_section_classes(body) == [
        "ev-section-decision",
        "ev-section-alternatives",
        "ev-section-consequences",
        "ev-section-context",
        "ev-section-evidence",
        "ev-section-related",
    ]
    for heading in (
        "決定",
        "代替案と棄却理由",
        "帰結",
        "コンテキスト",
        "根拠",
        "関連ADR",
    ):
        assert f">{heading}</h2>" in body

    assert '<table class="ev-ref-table">' in body
    assert (
        '<tr id="ev-ref-0049"><th scope="row">0049</th><td>depends-on</td><td>基礎スキーマ方針</td></tr>'
    ) in body

    # Verify ev-compare and ev-tree blocks inside `## 決定`.
    assert '<figure class="ev-compare-figure" id="ev-cmp-1">' in body
    assert "スキーマ注入" in body
    assert "ev-figure ev-tree-figure ev-tree-compact" in body
    assert body.count('<svg class="ev-tree-svg"') == 1

    # Verify Plane 2 unknown extraction works on Japanese Consequences (`## 帰結`).
    # 1 explicit unknown bullet + 1 `?` rating cell in ev-compare = 2.
    assert (
        '<div class="ev-open ev-open-unknowns"><p class="ev-open-title">'
        '<span>Unknowns</span><span class="ev-open-count">2</span></p>'
    ) in body
    assert "1000件規模の多言語コーパスでの一括変換時間。" in body
    assert "1 cell rated ? in the comparison" in body
    assert '<div class="ev-open ev-open-revisit">' in body
    assert "設定パーサが許容メモリ上限を超過した場合に見直す。" in body
    assert "ev-entry-unknown" in body
    assert "ev-entry-revisit" in body


def test_custom_status_values_xss_and_class_safety_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path
) -> None:
    cfg = (
        "preset: adr\n"
        "id_width: 4\n"
        'status_values: [draft, "x\\" onclick=\\"alert(1)\\"><script>evil()</script>"]\n'
        "sections:\n"
        "  level: 2\n"
        "  ordered: true\n"
        "  required:\n"
        '    - "Context"\n'
        '    - "Decision"\n'
    ).encode("utf-8")

    xss_adr = (
        "---\n"
        "title: Custom status XSS safety\n"
        "date: 2026-06-15\n"
        'status: "x\\" onclick=\\"alert(1)\\"><script>evil()</script>"\n'
        "---\n"
        "## Context\n"
        "Testing custom status escaping and fixed CSS class.\n"
        "## Decision\n"
        "Use a static CSS class for all custom statuses.\n"
    ).encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        xss_adr,
        flags=0,
        expected_exit=0,
        config_bytes=cfg,
        tmp_path=tmp_path,
    )
    html = verify_html_security_contract(
        html_bytes, expand_all=False, strict_raw_no_unsafe_tokens=True
    )
    body = extract_html_body(html)
    assert '<header class="ev-lineage ev-is-other">' in body
    assert '<strong class="ev-state-word">' in body
    assert "ev-state-note" not in body
    assert (
        "x&quot; onclick=&quot;alert(1)&quot;&gt;&lt;script&gt;evil()&lt;/script&gt;"
        in body
    )
    assert 'onclick="alert(1)"' not in html
    assert "<script" not in html.lower()

    draft_adr = (
        "---\n"
        "title: Custom draft status\n"
        "date: 2026-06-15\n"
        "status: draft\n"
        "---\n"
        "## Context\n"
        "Draft context.\n"
        "## Decision\n"
        "Draft decision.\n"
    ).encode("utf-8")
    draft_html = verify_html_security_contract(
        compile_dual_host(
            toolchain,
            wasm_binary,
            draft_adr,
            flags=0,
            expected_exit=0,
            config_bytes=cfg,
            tmp_path=tmp_path,
        ),
        expand_all=False,
    )
    draft_body = extract_html_body(draft_html)
    assert '<header class="ev-lineage ev-is-proposed">' in draft_body
    assert (
        '<p class="ev-state"><strong class="ev-state-word">draft</strong>'
        '<span class="ev-state-note">Not binding yet</span></p>'
    ) in draft_body


SYNTHETIC_FLOW_CONFIG = """\
preset: adr
id_width: 6
edges:
  - { key: depends-on }
  - { name: supersedes }
  - { key: amends }
fields:
  title: { required: true }
  date: { required: true }
  owners: { type: list, required: true, min_items: 1 }
  tags: { type: list }
sections:
  level: 2
  ordered: true
  required: ["Status", "Context", "Decision", "Consequences"]
""".encode("utf-8")

SYNTHETIC_FLOW_DOC = """\
---
title: "Flow Config and Lenient Refs Integration"
date: 2026-06-15
status: proposed
owners:
  - alice
  - bob
tags:
  - auth
  - migration
amends:
  - "000004"
team: identity
reviewers: [kenji, mika]
contacts:
  # owners
  - name: Aoi
    role: lead
---
## Status

Proposed. See [[000002|Login flow]] and [[ADR-000003]].

## Context

Tracking ticket [[PM-2026-009]] alongside [[000002|Login flow]].

## Decision

Adopt lenient frontmatter and reference handling.

## Consequences

Deterministic output across both hosts.
""".encode("utf-8")


@pytest.mark.parametrize("flags", [0, 1])
def test_flow_config_extra_frontmatter_and_lenient_refs_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path, flags: int
) -> None:
    html_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        SYNTHETIC_FLOW_DOC,
        flags=flags,
        expected_exit=0,
        config_bytes=SYNTHETIC_FLOW_CONFIG,
        tmp_path=tmp_path,
    )
    html_bytes_second = compile_dual_host(
        toolchain,
        wasm_binary,
        SYNTHETIC_FLOW_DOC,
        flags=flags,
        expected_exit=0,
        config_bytes=SYNTHETIC_FLOW_CONFIG,
        tmp_path=tmp_path,
    )
    assert html_bytes_second == html_bytes

    html = verify_html_security_contract(html_bytes, expand_all=(flags == 1))
    body = extract_html_body(html)

    assert (
        '<li><a class="ev-index-link" href="#ev-other-frontmatter">Other frontmatter</a></li>'
        in body
    )
    assert body.index('href="#ev-related"') < body.index('href="#ev-other-frontmatter"')

    assert (
        '<section class="ev-section"><h2 class="ev-section-title" id="ev-other-frontmatter">'
        'Other frontmatter</h2><ul class="ev-list ev-lead-list">'
    ) in body
    assert (
        body.index('id="ev-related"')
        < body.index('id="ev-other-frontmatter"')
        < body.index('<footer class="ev-foot">')
    )

    assert (
        '<li class="ev-lead-row"><div class="ev-lead-key"><strong>owners</strong></div>'
        '<div class="ev-lead-val"><p class="ev-paragraph"><code class="ev-inline-code">alice</code>, '
        '<code class="ev-inline-code">bob</code></p></div></li>'
    ) in body
    assert (
        '<li class="ev-lead-row"><div class="ev-lead-key"><strong>amends</strong></div>'
        '<div class="ev-lead-val"><p class="ev-paragraph"><code class="ev-inline-code">000004</code>'
        "</p></div></li>"
    ) in body
    assert (
        '<li class="ev-lead-row"><div class="ev-lead-key"><strong>team</strong></div>'
        '<div class="ev-lead-val"><p class="ev-paragraph">identity</p></div></li>'
    ) in body
    assert (
        '<li class="ev-lead-row"><div class="ev-lead-key"><strong>reviewers</strong></div>'
        '<div class="ev-lead-val"><p class="ev-paragraph"><code class="ev-inline-code">kenji</code>, '
        '<code class="ev-inline-code">mika</code></p></div></li>'
    ) in body
    assert (
        '<li class="ev-lead-row"><div class="ev-lead-key"><strong>contacts</strong></div>'
        '<div class="ev-lead-val"><pre class="ev-code-block"><code>  - name: Aoi\n'
        "    role: lead</code></pre></div></li>"
    ) in body

    assert '<a class="ev-adr-ref" href="#ev-ref-000002">Login flow</a>' in body
    assert '<a class="ev-adr-ref" href="#ev-ref-000003">ADR-000003</a>' in body
    assert "[[PM-2026-009]]" in body
    assert "ev-ref-PM-2026-009" not in body
    assert (
        '<tr id="ev-ref-000002"><th scope="row">000002</th><td>mentioned</td></tr>'
        in body
    )
    assert (
        '<tr id="ev-ref-000003"><th scope="row">000003</th><td>mentioned</td></tr>'
        in body
    )


def test_synthetic_flow_doc_without_config_rejected_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    err_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        SYNTHETIC_FLOW_DOC,
        flags=0,
        expected_exit=1,
    )
    diags = parse_and_verify_diagnostics_json(err_bytes)
    assert all(d["plane"] == "plane1" for d in diags)
    codes = {d["code"] for d in diags}
    assert {"E_FM_UNKNOWN_KEY", "E_INVALID_ADR_REF"}.issubset(codes), (
        f"Expected E_FM_UNKNOWN_KEY and E_INVALID_ADR_REF in {codes} ({diags})"
    )


def test_undeclared_affected_components_accepted_in_config_mode_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path
) -> None:
    doc = (
        "---\n"
        "title: 未定義フィールドの受理\n"
        "date: 2026-06-15\n"
        "status: accepted\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## コンテキスト\n背景。\n"
        "## 決定\n決定。\n"
        "## 根拠\n根拠。\n"
        "## 代替案と棄却理由\n代替案。\n"
        "## 帰結\n帰結。\n"
        "## 関連ADR\n関連。\n"
    ).encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        doc,
        flags=0,
        expected_exit=0,
        config_bytes=SYNTHETIC_JP_4DIGIT_CONFIG,
        tmp_path=tmp_path,
    )
    html = verify_html_security_contract(html_bytes, expand_all=False)
    body = extract_html_body(html)
    assert '<span class="ev-components">compiler</span>' in body
    assert "ev-other-frontmatter" not in body
    assert "Other frontmatter" not in body


SCHEMA_PLANE1_ERROR_CASES = [
    (
        "four_digit_rejects_six_digit_ref_and_edge",
        SYNTHETIC_JP_4DIGIT_CONFIG,
        (
            "---\n"
            "title: 6桁参照とエッジの拒否\n"
            "date: 2026-06-15\n"
            "status: accepted\n"
            'depends-on: ["000001"]\n'
            "---\n"
            "## コンテキスト\n"
            "誤った6桁参照 [[000001]] を含む。\n"
            "## 決定\n決定。\n"
            "## 根拠\n根拠。\n"
            "## 代替案と棄却理由\n代替案。\n"
            "## 帰結\n帰結。\n"
            "## 関連ADR\nなし。\n"
        ).encode("utf-8"),
        {"E_FM_INVALID_EDGE", "E_INVALID_ADR_REF"},
    ),
    (
        "jp_required_h2_omitted",
        SYNTHETIC_JP_4DIGIT_CONFIG,
        (
            "---\n"
            "title: 必須セクション欠落\n"
            "date: 2026-06-15\n"
            "status: accepted\n"
            "---\n"
            "## コンテキスト\n背景。\n"
            "## 決定\n決定。\n"
            "## 根拠\n根拠。\n"
            "## 代替案と棄却理由\n代替案。\n"
            "## 帰結\n帰結。\n"
        ).encode("utf-8"),
        {"E_SECTION_MISSING"},
    ),
    (
        "jp_required_h2_out_of_order",
        SYNTHETIC_JP_4DIGIT_CONFIG,
        (
            "---\n"
            "title: 必須セクション順序違反\n"
            "date: 2026-06-15\n"
            "status: accepted\n"
            "---\n"
            "## 決定\n決定が先。\n"
            "## コンテキスト\n背景が後。\n"
            "## 根拠\n根拠。\n"
            "## 代替案と棄却理由\n代替案。\n"
            "## 帰結\n帰結。\n"
            "## 関連ADR\n関連。\n"
        ).encode("utf-8"),
        {"E_SECTION_ORDER"},
    ),
    (
        "wrong_digit_count_adr_ref",
        SYNTHETIC_FLOW_CONFIG,
        (
            "---\n"
            "title: Wrong digit count ref\n"
            "date: 2026-06-15\n"
            "status: proposed\n"
            "owners: [alice]\n"
            "---\n"
            "## Status\nProposed.\n"
            "## Context\nSee [[ADR-00012]].\n"
            "## Decision\nD.\n"
            "## Consequences\nC.\n"
        ).encode("utf-8"),
        {"E_INVALID_ADR_REF"},
    ),
    (
        "duplicate_undeclared_key",
        SYNTHETIC_FLOW_CONFIG,
        (
            "---\n"
            "title: Duplicate undeclared key\n"
            "date: 2026-06-15\n"
            "status: proposed\n"
            "owners: [alice]\n"
            "team: alpha\n"
            "team: beta\n"
            "---\n"
            "## Status\nProposed.\n"
            "## Context\nC.\n"
            "## Decision\nD.\n"
            "## Consequences\nC.\n"
        ).encode("utf-8"),
        {"E_YAML_DUPLICATE_KEY"},
    ),
    (
        "flow_mapping_in_frontmatter",
        SYNTHETIC_JP_4DIGIT_CONFIG,
        (
            "---\n"
            "title: Flow mapping in frontmatter\n"
            "date: 2026-06-15\n"
            "status: accepted\n"
            "extra: { a: 1 }\n"
            "---\n"
            "## コンテキスト\nC.\n"
            "## 決定\nD.\n"
            "## 根拠\nE.\n"
            "## 代替案と棄却理由\nA.\n"
            "## 帰結\nC.\n"
            "## 関連ADR\nR.\n"
        ).encode("utf-8"),
        {"E_YAML_FORBIDDEN_FEATURE"},
    ),
]


@pytest.mark.parametrize(
    ("case_name", "config_bytes", "doc_bytes", "expected_codes"),
    SCHEMA_PLANE1_ERROR_CASES,
    ids=[case[0] for case in SCHEMA_PLANE1_ERROR_CASES],
)
def test_schema_plane1_fail_closed_dual_host(
    toolchain: dict[str, str],
    wasm_binary: Path,
    tmp_path: Path,
    case_name: str,
    config_bytes: bytes,
    doc_bytes: bytes,
    expected_codes: set[str],
) -> None:
    del case_name
    out_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        doc_bytes,
        flags=0,
        expected_exit=1,
        config_bytes=config_bytes,
        tmp_path=tmp_path,
    )
    diags = parse_and_verify_diagnostics_json(out_bytes)
    assert all(d["plane"] == "plane1" for d in diags)
    codes = {d["code"] for d in diags}
    assert expected_codes.issubset(codes), (
        f"Expected {expected_codes} subset of {codes} ({diags})"
    )


def test_sections_ordered_false_allows_reordering_but_rejects_missing_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path
) -> None:
    unordered_cfg = (
        "preset: adr\n"
        "id_width: 4\n"
        "sections:\n"
        "  level: 2\n"
        "  ordered: false\n"
        "  required:\n"
        '    - "コンテキスト"\n'
        '    - "決定"\n'
        '    - "影響とトレードオフ|帰結"\n'
    ).encode("utf-8")

    reordered_adr = (
        "---\n"
        "title: 順不同セクション許可テスト\n"
        "date: 2026-06-15\n"
        "status: accepted\n"
        "---\n"
        "## 帰結\n帰結が先頭。\n"
        "## 決定\n決定が中間。\n"
        "## コンテキスト\nコンテキストが末尾。\n"
    ).encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        reordered_adr,
        flags=0,
        expected_exit=0,
        config_bytes=unordered_cfg,
        tmp_path=tmp_path,
    )
    verify_html_security_contract(html_bytes, expand_all=False)

    missing_adr = (
        "---\n"
        "title: 順不同でも必須欠落は失敗\n"
        "date: 2026-06-15\n"
        "status: accepted\n"
        "---\n"
        "## 決定\n決定のみ。\n"
        "## コンテキスト\nコンテキスト。\n"
    ).encode("utf-8")
    err_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        missing_adr,
        flags=0,
        expected_exit=1,
        config_bytes=unordered_cfg,
        tmp_path=tmp_path,
    )
    diags = parse_and_verify_diagnostics_json(err_bytes)
    assert all(d["plane"] == "plane1" for d in diags)
    assert "E_SECTION_MISSING" in {d["code"] for d in diags}


INVALID_DOCDAG_CONFIG_CASES = [
    ("unsupported_preset_spec", b"preset: spec\n", "E_CONFIG_UNSUPPORTED_PRESET"),
    ("id_width_zero", b"preset: adr\nid_width: 0\n", "E_CONFIG_INVALID"),
    ("id_width_thirteen", b"preset: adr\nid_width: 13\n", "E_CONFIG_INVALID"),
    ("yaml_anchor", b"preset: &a adr\n", "E_YAML_FORBIDDEN_FEATURE"),
    ("yaml_alias", b"preset: *a\n", "E_YAML_FORBIDDEN_FEATURE"),
    (
        "yaml_tab_indent",
        b"preset: adr\nsections:\n\tlevel: 2\n",
        "E_YAML_TAB_INDENT",
    ),
    ("rules_block_scalar_pipe", b"rules: |\n  preset: adr\n", "E_YAML_FORBIDDEN_FEATURE"),
    ("rules_block_scalar_folded", b"rules: >\n  preset: adr\n", "E_YAML_FORBIDDEN_FEATURE"),
    (
        "rules_unclosed_quote_multiline",
        b'preset: adr\nrules:\n  - name: "unclosed\n    when: &a { eq: x }\n',
        "E_YAML_UNCLOSED_QUOTE",
    ),
    (
        "rules_inline_unclosed_quote",
        b'preset: adr\nrules: "unclosed\n',
        "E_YAML_UNCLOSED_QUOTE",
    ),
    (
        "rules_inline_invalid_scalar",
        b"preset: adr\nrules: foo\n",
        "E_CONFIG_INVALID",
    ),
    (
        "indented_root_mapping_with_rules",
        b"  preset: adr\nrules:\n  - name: r1\n  id_width: 999\n",
        "E_YAML_BAD_INDENT",
    ),
    (
        "edge_collides_with_core_title",
        b"preset: adr\nedges:\n  - key: title\n",
        "E_CONFIG_INVALID",
    ),
    (
        "field_collides_with_default_edge",
        b"preset: adr\nfields:\n  depends-on:\n    required: true\n    type: list\n",
        "E_CONFIG_INVALID",
    ),
    (
        "custom_field_edge_collision",
        b"preset: adr\nfields:\n  relates:\n    type: list\nedges:\n  - key: relates\n",
        "E_CONFIG_INVALID",
    ),
    (
        "flow_mapping_multiline_unclosed",
        b"preset: adr\nedges:\n  - { key: amends,\n    name: amends }\n",
        "E_YAML_UNCLOSED_MAPPING",
    ),
    (
        "flow_mapping_trailing_comma",
        b"preset: adr\nedges:\n  - { key: amends, }\n",
        "E_YAML_SYNTAX",
    ),
    ("invalid_utf8_ff_fe_fd", b"\xff\xfe\xfd", "E_INVALID_UTF8"),
    ("invalid_utf8_truncated_jp", b"\xe6\x97", "E_INVALID_UTF8"),
    ("config_too_large_over_4mib", b"a" * 4_194_305, "E_INPUT_TOO_LARGE"),
]


@pytest.mark.parametrize(
    ("case_name", "bad_config_bytes", "expected_code"),
    INVALID_DOCDAG_CONFIG_CASES,
    ids=[case[0] for case in INVALID_DOCDAG_CONFIG_CASES],
)
def test_invalid_docdag_config_fail_closed_dual_host(
    toolchain: dict[str, str],
    wasm_binary: Path,
    tmp_path: Path,
    case_name: str,
    bad_config_bytes: bytes,
    expected_code: str,
) -> None:
    del case_name
    minimal_adr = (
        "---\n"
        "title: Minimal ADR for config rejection\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\nProposed\n"
        "## Context\nC\n"
        "## Decision\nD\n"
        "## Consequences\nE\n"
    ).encode("utf-8")
    err_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        minimal_adr,
        flags=0,
        expected_exit=1,
        config_bytes=bad_config_bytes,
        tmp_path=tmp_path,
    )
    diags = parse_and_verify_diagnostics_json(err_bytes)
    assert all(d["plane"] == "plane1" for d in diags)
    codes = {d["code"] for d in diags}
    assert expected_code in codes, f"Expected {expected_code} in {codes} ({diags})"


def test_node_cli_config_host_errors_exit_2(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path
) -> None:
    sample_doc = (ADR_DIR / "000001.md").read_bytes()

    # 1. Missing value after --config
    missing_val = run_node_cli(
        toolchain, wasm_binary, sample_doc, flags=None, extra_args=["--config"]
    )
    assert missing_val.returncode == 2
    assert missing_val.stdout == b""
    assert missing_val.stderr != b""

    # 2. Empty value via --config=""
    empty_eq = run_node_cli(
        toolchain, wasm_binary, sample_doc, flags=None, extra_args=["--config="]
    )
    assert empty_eq.returncode == 2
    assert empty_eq.stdout == b""
    assert empty_eq.stderr != b""

    # 3. Empty value via --config ""
    empty_sep = run_node_cli(
        toolchain, wasm_binary, sample_doc, flags=None, extra_args=["--config", ""]
    )
    assert empty_sep.returncode == 2
    assert empty_sep.stdout == b""
    assert empty_sep.stderr != b""

    # 4. Nonexistent config path
    missing_path = tmp_path / "nonexistent" / "docdag.yaml"
    not_found = run_node_cli(
        toolchain, wasm_binary, sample_doc, flags=0, config_path=missing_path
    )
    assert not_found.returncode == 2
    assert not_found.stdout == b""
    assert not_found.stderr != b""


@pytest.mark.parametrize(
    ("case_name", "config_len_env"),
    [
        ("empty", ""),
        ("negative", "-1"),
        ("plus_sign", "+4"),
        ("non_numeric", "abc"),
        ("exceeds_stdin", "9999"),
    ],
    ids=["empty", "negative", "plus_sign", "non_numeric", "exceeds_stdin"],
)
def test_wasmtime_config_len_host_errors_exit_2(
    toolchain: dict[str, str],
    wasm_binary: Path,
    case_name: str,
    config_len_env: str,
) -> None:
    del case_name
    short_doc = b"---\ntitle: Short\n---\n"
    res = run_wasmtime_cli(
        toolchain,
        wasm_binary,
        short_doc,
        flags=0,
        config_len_env=config_len_env,
    )
    assert res.returncode == 2, (
        f"Expected Wasmtime exit 2 for ERGOVIZ_CONFIG_LEN={config_len_env!r}, "
        f"got rc={res.returncode}, stderr={res.stderr.decode('utf-8', errors='replace')!r}"
    )
    assert res.stdout == b""


def _wrap_profile_a_decision(decision_body: str, title: str = "ADR-000009 Plane 1 check") -> str:
    return (
        "---\n"
        f"title: {title}\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\nProposed.\n"
        "## Context\nContext.\n"
        f"## Decision\n{decision_body}\n"
        "## Consequences\nConsequences.\n"
    )


def test_security_audit_parser_rejects_duplicate_ids_and_form() -> None:
    assert {"form", "input", "label"}.issubset(FORBIDDEN_ELEMENTS)
    dup_parser = _SecurityHtmlAuditParser()
    dup_parser.feed(
        '<div id="dup-1"></div><span id="dup-1"></span>'
        "<form></form><input><label></label>"
        '<a href="#missing">bad</a>'
        '<a class="ev-link ev-link-fragment" href="#decision">ok</a>'
    )
    dup_parser.close()
    assert any("Duplicate HTML id attribute 'dup-1'" in v for v in dup_parser.violations)
    assert any("Forbidden HTML/SVG element <form>" in v for v in dup_parser.violations)
    assert any("Forbidden HTML/SVG element <input>" in v for v in dup_parser.violations)
    assert any("Forbidden HTML/SVG element <label>" in v for v in dup_parser.violations)
    assert find_unresolved_compiler_fragments(dup_parser) == ["#missing"]


@pytest.mark.parametrize("flags", [0, 1])
def test_adr9_full_five_lens_console_showcase_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, flags: int
) -> None:
    showcase = """---
title: "Full 5-Lens Review Console Showcase"
date: 2026-06-15
status: accepted
affected_components:
  - compiler
  - docs
tags:
  - console
  - wasm
depends-on:
  - "000003"
  - "000006"
supersedes:
  - "000002"
---
# ADR-000099: Full 5-Lens Review Console Showcase

## Status

Accepted, superseding [[000002]] and building on [[000003]] and [[000006]].

## Context

Benchmark snapshot referencing [[000008]]:

- **Corpus breakdown:** measured across deterministic fixtures.
  | Stage | Budget | Observed |
  | --- | --- | --- |
  | Parse | 200 ms | 120.5 ms |
  | Render | 500 ms | 250.25 ms |
- **Environment:** reproducible linear-memory WASM runtimes.

```ev-metrics
title: End-to-End Compile Latency
unit: ms
breakdown:
  - label: Parse
    value: 120.5
    tone: accent
  - label: Validate
    value: 85.25
    tone: ok
  - label: Render
    value: 250.25
    tone: warn
bars:
  - label: Median
    value: 180
    tone: ok
  - label: p95 Envelope
    min: 240
    max: 456
    note: Warm cache
    tone: accent
threshold:
  value: 10000
  label: Upper Bound
```

## Decision

Adopt the pure-CSS 5-lens review console with integer inline diagrams.

```ev-compare
options:
  css: Pure-CSS Lenses
  js: Client-Side Router
criteria:
  - Zero-JS CSP: [high, low]
  - Offline Parity: [high, mid]
  - Large Corpus Perf: [?, high]
verdict: css
```

```ev-flow
title: Staged Cutover Pipeline
lanes:
  - id: host
    label: Dual Host
  - id: core
    label: WASM Core
steps:
  - id: s1
    label: Draft ADR
    lane: host
    kind: start
    zone: reversible
  - id: s2
    label: Parity Check
    lane: core
    kind: step
    zone: reversible
    note: SHA-256 lock
  - id: g1
    label: Release Gate
    lane: host
    kind: gate
    zone: gate
  - id: s3
    label: Retire Legacy
    lane: core
    kind: end
    zone: irreversible
edges:
  - from: s1
    to: s2
    label: compile
  - from: s2
    to: g1
  - from: g1
    to: s3
    label: sign-off
```

```ev-tree
title: Compiler Layers
children:
  - label: Layer 1
    children:
      - YAML
      - Markdown
  - label: Layer 2
    note: Pure
    children:
      - Layout
      - Render
```

## Consequences

### Pros

- Zero JavaScript and strict SHA-256 CSP enforcement.

### Cons / Tradeoffs

- Strict typed block schemas reject free-form YAML anchors.

### Accepted Risks

- Pure-CSS radio switching relies on top-level sibling structure.

### Unknowns

- Long-term print pagination across 50-row matrices.

### Revisit Threshold

- Revisit if compressed WASM artifact exceeds 512 KiB.
""".encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain, wasm_binary, showcase, flags=flags, expected_exit=0
    )
    html = verify_html_security_contract(html_bytes, expand_all=(flags == 1))
    assert html.startswith('<!DOCTYPE html><html lang="en">')
    body = extract_html_body(html)

    # Single-column page skeleton and lineage header (no 5-lens console or telemetry chrome).
    assert '<div class="ev-page">' in body
    assert '<header class="ev-lineage ev-is-accepted">' in body
    assert (
        '<p class="ev-state"><strong class="ev-state-word">accepted</strong>'
        '<span class="ev-state-note">Binding</span></p>'
    ) in body
    assert '<h1 class="ev-title ev-title-l">Full 5-Lens Review Console Showcase</h1>' in body
    assert '<p class="ev-choice">Recommended: <a href="#ev-cmp-1">Pure-CSS Lenses</a></p>' in body
    assert '<span class="ev-id">ADR-000099</span>' in body
    assert '<span class="ev-components">compiler, docs</span>' in body
    assert '<div class="ev-edge ev-edge-supersedes">' in body
    assert '<a class="ev-edge-id" href="#ev-ref-000002">000002</a>' in body
    assert '<div class="ev-edge ev-edge-depends">' in body
    assert '<a class="ev-edge-id" href="#ev-ref-000003">000003</a>' in body
    assert '<a class="ev-edge-id" href="#ev-ref-000006">000006</a>' in body
    assert '<nav class="ev-index" aria-label="Sections">' in body
    assert '<footer class="ev-foot">Tags: console, wasm</footer>' in body

    for removed_marker in (
        "ev-lens",
        "ev-kpi",
        "ev-console",
        "ev-telemetry",
        "ev-badge-status",
        "ev-chip",
        "ev-flow-svg",
        "ev-metrics-svg",
        "ev-dep-svg",
        "ev-quad",
        "ev-spotlight",
        "ev-archive-heading",
        "ev-conseq-full",
    ):
        assert removed_marker not in body

    # Open items column (ev-out): revisit, no non-unknown weak ratings, 2 unknowns.
    assert '<div class="ev-open ev-open-revisit">' in body
    assert "Revisit if compressed WASM artifact exceeds 512 KiB." in body
    assert "ev-open-weak" not in body
    assert (
        '<div class="ev-open ev-open-unknowns"><p class="ev-open-title">'
        '<span>Unknowns</span><span class="ev-open-count">2</span></p>'
    ) in body
    assert "Long-term print pagination across 50-row matrices." in body
    assert "1 cell rated ? in the comparison" in body

    # Typed blocks render in place once.
    assert '<figure class="ev-compare-figure" id="ev-cmp-1">' in body
    assert body.count('class="ev-compare-table"') == 1
    assert "ev-figure ev-tree-figure ev-tree-compact" in body
    assert body.count('<svg class="ev-tree-svg"') == 1

    # ev-flow renders as semantic track list with zones, lanes, and non-trivial edges.
    assert '<figure class="ev-figure ev-flow-figure">' in body
    assert '<ol class="ev-track ev-track-row ev-track-4">' in body
    assert '<li class="ev-stage ev-stage-reversible ev-stage-kind-start">' in body
    assert '<li class="ev-stage ev-stage-reversible ev-stage-kind-step">' in body
    assert '<li class="ev-stage ev-stage-gate ev-stage-kind-gate">' in body
    assert '<li class="ev-stage ev-stage-irreversible ev-stage-kind-end">' in body
    assert '<p class="ev-stage-zone">Reversible</p>' in body
    assert '<p class="ev-stage-zone">Gate</p>' in body
    assert '<p class="ev-stage-zone">Irreversible</p>' in body
    assert '<p class="ev-stage-note">SHA-256 lock</p>' in body
    assert '<p class="ev-stage-lane">Dual Host</p>' in body
    assert '<p class="ev-stage-lane">WASM Core</p>' in body
    assert '<p class="ev-stage-next">Next: Parity Check (compile)</p>' in body
    assert '<p class="ev-stage-next">Next: Retire Legacy (sign-off)</p>' in body

    # ev-metrics renders as HTML tables + geometric SVG stack/bars and limit note.
    assert '<figure class="ev-figure ev-metrics-figure">' in body
    assert (
        '<figcaption class="ev-figure-caption">End-to-End Compile Latency '
        '<span class="ev-figure-unit">(ms)</span></figcaption>'
    ) in body
    assert body.count('<svg class="ev-metric-stack"') == 1
    assert "120.5 ms" in body
    assert "85.25 ms" in body
    assert "250.25 ms" in body
    assert body.count('<table class="ev-metric-table ev-metric-bars">') == 1
    assert '<svg class="ev-metric-bar"' in body
    assert "240–456 ms" in body
    assert '<span class="ev-metric-note">Warm cache</span>' in body
    assert "ev-metric-threshold" not in body
    assert '<p class="ev-metric-limit">Limit: Upper Bound, 10000 ms (beyond this scale)</p>' in body

    # Nested GFM pipe table rendered inside a list item.
    assert re.search(
        r'<li[^>]*>.*?<table class="ev-md-table">.*?<td>120\.5 ms</td>.*?</table>.*?</li>',
        body,
    )
    assert "| --- |" not in body

    # Consequence ledger entries and section order.
    assert '<div class="ev-ledger">' in body
    assert "ev-entry-gain" in body
    assert "ev-entry-loss" in body
    assert "ev-entry-risk" in body
    assert "ev-entry-unknown" in body
    assert "ev-entry-revisit" in body
    assert extract_section_classes(body) == [
        "ev-section-decision",
        "ev-section-consequences",
        "ev-section-context",
        "ev-section-status",
        "ev-section-related",
    ]

    # Generated Related ADRs table with Supersedes > DependsOn > Mentioned priority.
    assert '<h2 class="ev-section-title" id="ev-related">Related ADRs</h2>' in body
    assert '<table class="ev-ref-table">' in body
    assert '<tr id="ev-ref-000002"><th scope="row">000002</th><td>supersedes</td></tr>' in body
    assert '<tr id="ev-ref-000003"><th scope="row">000003</th><td>depends-on</td></tr>' in body
    assert '<tr id="ev-ref-000006"><th scope="row">000006</th><td>depends-on</td></tr>' in body
    assert '<tr id="ev-ref-000008"><th scope="row">000008</th><td>mentioned</td></tr>' in body
    for ref_id in ("000002", "000003", "000006", "000008"):
        assert f'<a class="ev-adr-ref" href="#ev-ref-{ref_id}">{ref_id}</a>' in body
        assert f"[[{ref_id}]]" not in body


@pytest.mark.parametrize("flags", [0, 1])
def test_adr9_jp_4digit_nested_table_bold_lead_slots_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path, flags: int
) -> None:
    jp_adr = """---
title: "4桁コーパスでのネスト表と太字リードスロット抽出"
date: 2026-06-15
status: accepted
depends-on:
  - "0049"
supersedes:
  - "0012"
---
# ADR-0051: 4桁コーパスでのネスト表と太字リードスロット抽出

## コンテキスト

先行決定 [[0049]] および [[0012]] に加え、補助資料 [[0050]] を参照する。

- **計測一覧：** 箇条書き配下のネスト GFM 表。
  | 指標 | 実測値 | 判定 |
  | --- | --- | --- |
  | 変換速度 | 94 ms | 良好 |
  | 参照検証 | 4 桁 | 厳格 |
- **確かめていないこと。** 巨大コーパスでのメモリ上限。
- **懸念点：** 許可リスト外の太字リードは未確認件数に含めない。

## 決定

厳格な許可リストのみでスロット抽出と 2 列レイアウトを行う。

## 根拠

- **再現性：** 同一入力から Node.js と Wasmtime で完全一致の HTML を出力する。
- **確かめていないこと。** 巨大コーパスでのメモリ上限。

## 代替案と棄却理由

- **正規表現抽出：** 認識的ドリフトを招くため棄却した。
- **クライアント JS：** Zero-JS CSP 契約に反するため棄却した。

## 影響とトレードオフ

- **得るもの：** 決定論的な 4 象限トレードオフ可視化。
- **失うもの：** 許可リスト外の語彙は原文アーカイブのみで閲覧する。
- **引き受けるリスク：** 新しい日本語見出し語彙の追加には ADR 更新が必要。
- **確かめていないこと。** 巨大コーパスでのメモリ上限。
  - 巨大コーパスでのメモリ上限。
  - 印刷プレビューでの長大表改ページ。
- **今後の検証ゲート：** 1000 件規模コーパスでの一括変換時間を計測する。

## 関連ADR

- [[0012]]: 旧レイアウト方針
- [[0049]]: 基礎スキーマ方針
- [[0050]]: 補助検証記録
""".encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain,
        wasm_binary,
        jp_adr,
        flags=flags,
        expected_exit=0,
        config_bytes=SYNTHETIC_JP_4DIGIT_CONFIG,
        tmp_path=tmp_path,
    )
    html = verify_html_security_contract(html_bytes, expand_all=(flags == 1))
    assert html.startswith('<!DOCTYPE html><html lang="ja">')
    body = extract_html_body(html)

    # Nested Japanese GFM pipe table rendered as <table> inside <li>, NOT flattened to <p>.
    assert re.search(
        r'<li[^>]*>.*?<table class="ev-md-table">.*?<th>指標</th>.*?<td>94 ms</td>.*?</table>.*?</li>',
        body,
    ) or re.search(
        r'<li[^>]*>.*?<table class="ev-md-table">.*?<th scope="col">指標</th>.*?<td>94 ms</td>.*?</table>.*?</li>',
        body,
    )
    assert "| --- |" not in body
    assert "| 指標 |" not in body

    # Deduplicated bold-lead unknowns: inline "巨大コーパスでのメモリ上限。" across 3 places + nested duplicate -> 1,
    # plus nested "印刷プレビューでの長大表改ページ。" -> total 2. Non-allowlisted "懸念点：" MUST NOT be counted.
    assert '<header class="ev-lineage ev-is-accepted">' in body
    assert (
        '<p class="ev-state"><strong class="ev-state-word">accepted</strong>'
        '<span class="ev-state-note">Binding</span></p>'
    ) in body
    assert '<span class="ev-id">ADR-0051</span>' in body
    assert (
        '<div class="ev-open ev-open-unknowns"><p class="ev-open-title">'
        '<span>Unknowns</span><span class="ev-open-count">2</span></p>'
    ) in body
    out_match = re.search(r'<div class="ev-out">(.*?)</header>', body, flags=re.DOTALL)
    assert out_match is not None
    out_html = out_match.group(1)
    assert "巨大コーパスでのメモリ上限。" in out_html
    assert "印刷プレビューでの長大表改ページ。" in out_html
    assert "許可リスト外の太字リードは未確認件数に含めない。" not in out_html
    assert '<div class="ev-open ev-open-revisit">' in out_html
    assert "1000 件規模コーパスでの一括変換時間を計測する。" in out_html

    # Consequence ledger entries and section order.
    assert extract_section_classes(body) == [
        "ev-section-decision",
        "ev-section-alternatives",
        "ev-section-consequences",
        "ev-section-context",
        "ev-section-evidence",
        "ev-section-related",
    ]
    assert '<div class="ev-ledger">' in body
    gain_match = re.search(r'ev-entry-gain"(.*?)ev-entry-loss"', body, flags=re.DOTALL)
    loss_match = re.search(r'ev-entry-loss"(.*?)ev-entry-risk"', body, flags=re.DOTALL)
    risk_match = re.search(r'ev-entry-risk"(.*?)ev-entry-unknown"', body, flags=re.DOTALL)
    assert gain_match and "決定論的な 4 象限トレードオフ可視化。" in gain_match.group(1)
    assert (
        loss_match
        and "許可リスト外の語彙は原文アーカイブのみで閲覧する。" in loss_match.group(1)
    )
    assert (
        risk_match
        and "新しい日本語見出し語彙の追加には ADR 更新が必要。" in risk_match.group(1)
    )
    assert "ev-entry-revisit" in body

    # Context/Evidence bold-lead lists keep 2-column layout; no <input>/<label> spotlight toggle.
    assert "ev-spotlight-unknowns" not in body
    assert "ev-quad" not in body
    assert '<ul class="ev-list ev-lead-list">' in body
    assert "ev-lead-key" in body
    assert "ev-lead-val" in body

    # Related ADRs table (0012 supersedes, 0049 depends-on, 0050 mentioned) and linked refs.
    assert '<table class="ev-ref-table">' in body
    assert (
        '<tr id="ev-ref-0012"><th scope="row">0012</th><td>supersedes</td><td>旧レイアウト方針</td></tr>'
    ) in body
    assert (
        '<tr id="ev-ref-0049"><th scope="row">0049</th><td>depends-on</td><td>基礎スキーマ方針</td></tr>'
    ) in body
    assert (
        '<tr id="ev-ref-0050"><th scope="row">0050</th><td>mentioned</td><td>補助検証記録</td></tr>'
    ) in body
    for ref_id in ("0012", "0049", "0050"):
        assert f'<a class="ev-adr-ref" href="#ev-ref-{ref_id}">{ref_id}</a>' in body
        assert f"[[{ref_id}]]" not in body


def test_adr9_empty_optional_lens_omission_dual_host(
    toolchain: dict[str, str], wasm_binary: Path, tmp_path: Path
) -> None:
    minimal_profile_a = (
        "---\n"
        "title: Minimal Profile A without alternatives\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\nProposed.\n"
        "## Context\nShort context.\n"
        "## Decision\nDirect decision with no ev-compare.\n"
        "## Consequences\nMinimal impact.\n"
    ).encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain, wasm_binary, minimal_profile_a, flags=0, expected_exit=0
    )
    html = verify_html_security_contract(html_bytes, expand_all=False)
    body = extract_html_body(html)

    assert "ev-lens" not in body
    assert '<div class="ev-in">' not in body
    assert '<p class="ev-choice">' not in body
    assert '<footer class="ev-foot">' not in body
    assert (
        '<div class="ev-open ev-open-unknowns ev-open-none">'
        '<p class="ev-open-title"><span>No unknowns recorded</span></p></div>'
    ) in body
    assert "ev-open-revisit" not in body
    assert "ev-open-weak" not in body
    assert extract_section_classes(body) == [
        "ev-section-decision",
        "ev-section-consequences",
        "ev-section-context",
        "ev-section-status",
    ]

    # Custom schema with only Status + Decision omits optional chrome and unauthored sections.
    two_sec_cfg = (
        "preset: adr\n"
        "id_width: 4\n"
        "sections:\n"
        "  level: 2\n"
        "  ordered: true\n"
        '  required: ["Status", "Decision"]\n'
    ).encode("utf-8")
    two_sec_adr = (
        "---\n"
        "title: Only status and decision sections\n"
        "date: 2026-06-15\n"
        "status: accepted\n"
        "---\n"
        "## Status\nAccepted.\n"
        "## Decision\nSingle statement.\n"
    ).encode("utf-8")
    two_sec_html = verify_html_security_contract(
        compile_dual_host(
            toolchain,
            wasm_binary,
            two_sec_adr,
            flags=0,
            expected_exit=0,
            config_bytes=two_sec_cfg,
            tmp_path=tmp_path,
        ),
        expand_all=False,
    )
    two_sec_body = extract_html_body(two_sec_html)
    assert "ev-lens" not in two_sec_body
    assert '<div class="ev-in">' not in two_sec_body
    assert '<footer class="ev-foot">' not in two_sec_body
    assert (
        '<div class="ev-open ev-open-unknowns ev-open-none">'
        '<p class="ev-open-title"><span>No unknowns recorded</span></p></div>'
    ) in two_sec_body
    assert extract_section_classes(two_sec_body) == [
        "ev-section-decision",
        "ev-section-status",
    ]


def test_adr9_flow_and_dep_graph_html_fallbacks_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    # 1. 7+ steps (13 steps) uses plain <ol class="ev-track"> without ev-track-row or SVG.
    steps_13 = "\n".join(
        f"  - id: s{i}\n    label: Step {i}" for i in range(1, 14)
    )
    many_steps_doc = _wrap_profile_a_decision(
        f"```ev-flow\ntitle: Thirteen Step Flow\nsteps:\n{steps_13}\n```",
        title="Oversized step count flow track",
    ).encode("utf-8")
    many_steps_html = verify_html_security_contract(
        compile_dual_host(toolchain, wasm_binary, many_steps_doc, flags=0, expected_exit=0),
        expand_all=False,
    )
    many_steps_body = extract_html_body(many_steps_html)
    assert '<ol class="ev-track">' in many_steps_body
    assert "ev-track-row" not in many_steps_body
    assert "ev-flow-svg" not in many_steps_body
    assert "ev-flow-fallback" not in many_steps_body
    assert many_steps_body.count('<li class="ev-stage ') == 13

    # 2. Long label (>40 UAX #11 units) with 2 steps still uses the single ev-track-row form.
    long_label_doc = _wrap_profile_a_decision(
        "```ev-flow\n"
        "title: Long Label Flow\n"
        "steps:\n"
        "  - id: a\n"
        '    label: "This step label deliberately exceeds forty display width units"\n'
        "  - id: b\n"
        "    label: Finish\n"
        "```",
        title="Long label flow track",
    ).encode("utf-8")
    long_label_html = verify_html_security_contract(
        compile_dual_host(toolchain, wasm_binary, long_label_doc, flags=0, expected_exit=0),
        expand_all=False,
    )
    long_label_body = extract_html_body(long_label_html)
    assert '<ol class="ev-track ev-track-row ev-track-2">' in long_label_body
    assert (
        '<p class="ev-stage-label">'
        "This step label deliberately exceeds forty display width units</p>"
    ) in long_label_body
    assert "ev-flow-svg" not in long_label_body
    assert "ev-flow-fallback" not in long_label_body

    # 3. 25 unique ADR refs render in generated Related ADRs table (ev-ref-table) with no SVG.
    refs_25 = " ".join(f"[[{i:06d}]]" for i in range(1, 26))
    many_refs_doc = (
        "---\n"
        "title: Related ADR table over 24 refs\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        'supersedes: ["000001"]\n'
        'depends-on: ["000002", "000003"]\n'
        "---\n"
        "## Status\nProposed.\n"
        f"## Context\nReferences: {refs_25}.\n"
        "## Decision\nRender grouped Related ADRs table for all referenced ADRs.\n"
        "## Consequences\nKeeps references navigable.\n"
    ).encode("utf-8")
    many_refs_html = verify_html_security_contract(
        compile_dual_host(toolchain, wasm_binary, many_refs_doc, flags=0, expected_exit=0),
        expand_all=False,
    )
    many_refs_body = extract_html_body(many_refs_html)
    assert '<h2 class="ev-section-title" id="ev-related">Related ADRs</h2>' in many_refs_body
    assert '<table class="ev-ref-table">' in many_refs_body
    assert '<tr id="ev-ref-000001"><th scope="row">000001</th><td>supersedes</td></tr>' in many_refs_body
    assert '<tr id="ev-ref-000002"><th scope="row">000002</th><td>depends-on</td></tr>' in many_refs_body
    assert '<tr id="ev-ref-000025"><th scope="row">000025</th><td>mentioned</td></tr>' in many_refs_body
    assert "ev-dep-svg" not in many_refs_body
    assert "ev-dep-fallback" not in many_refs_body


def test_adr9_flow_and_metrics_xss_escaping_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    xss_doc = (
        "---\n"
        "title: Typed block XSS safety check\n"
        "date: 2026-06-15\n"
        "status: proposed\n"
        "affected_components: [compiler]\n"
        "---\n"
        "## Status\nProposed.\n"
        "## Context\n"
        "```ev-metrics\n"
        'title: "</style><script>m1()</script>"\n'
        'unit: "ms\\" onclick=\\"m2()"\n'
        "breakdown:\n"
        '  - label: "</style><script>m3()</script>"\n'
        "    value: 50\n"
        "    tone: accent\n"
        '  - label: "b\\" onclick=\\"m4()"\n'
        "    value: 50\n"
        "    tone: ok\n"
        "bars:\n"
        '  - label: "</style><script>m5()</script>"\n'
        "    value: 100\n"
        '    note: "n\\" onclick=\\"m6()"\n'
        "    tone: warn\n"
        "threshold:\n"
        "  value: 10000\n"
        '  label: "</style><script>m7()</script>"\n'
        "```\n"
        "## Decision\n"
        "```ev-flow\n"
        'title: "</style><script>f1()</script>"\n'
        "lanes:\n"
        "  - id: l1\n"
        '    label: "ln\\" onclick=\\"f2()"\n'
        "steps:\n"
        "  - id: s1\n"
        '    label: "</style><script>f3()</script>"\n'
        "    lane: l1\n"
        '    note: "nt\\" onclick=\\"f4()"\n'
        "    kind: gate\n"
        "    zone: gate\n"
        "  - id: s2\n"
        '    label: "s2\\" onclick=\\"f5()"\n'
        "    lane: l1\n"
        "edges:\n"
        "  - from: s1\n"
        "    to: s2\n"
        '    label: "</style><script>f6()</script>"\n'
        "```\n"
        "```ev-flow\n"
        'title: "Fallback </style><script>fb1()</script>"\n'
        "steps:\n"
        "  - id: x1\n"
        '    label: "oversized-fallback-label-for-xss-check </style><script>fb2()</script>"\n'
        '    note: "fb\\" onclick=\\"fb3()"\n'
        "  - id: x2\n"
        "    label: End\n"
        "edges:\n"
        "  - from: x1\n"
        "    to: x2\n"
        '    label: "e\\" onclick=\\"fb4()"\n'
        "```\n"
        "## Consequences\nAll payloads escaped.\n"
    ).encode("utf-8")

    html_bytes = compile_dual_host(
        toolchain, wasm_binary, xss_doc, flags=0, expected_exit=0
    )
    html = verify_html_security_contract(
        html_bytes, expand_all=False, strict_raw_no_unsafe_tokens=True
    )
    body = extract_html_body(html)

    # Confirm both ev-flow blocks render as ev-track lists alongside ev-metrics stack/bars.
    assert body.count('<ol class="ev-track ev-track-row ev-track-2">') == 2
    assert "ev-flow-svg" not in body
    assert "ev-flow-fallback" not in body
    assert body.count('<svg class="ev-metric-stack"') == 1
    assert body.count('<table class="ev-metric-table ev-metric-bars">') == 1
    assert body.count('<p class="ev-metric-limit">') == 1
    assert "ev-metrics-svg" not in body

    # Confirm literal escaping of script breakout and quote/attribute injection payloads.
    for tag_id in ("m1", "m3", "m5", "m7", "f1", "f3", "f6", "fb1", "fb2"):
        assert f"&lt;/style&gt;&lt;script&gt;{tag_id}()&lt;/script&gt;" in body
    for handler_id in ("m2", "m4", "m6", "f2", "f4", "f5", "fb3", "fb4"):
        assert f"&quot; onclick=&quot;{handler_id}()" in body
        assert f'onclick="{handler_id}()' not in html


_FLOW_33_STEPS = "\n".join(
    f"  - id: s{i}\n    label: Step {i}" for i in range(1, 34)
)

ADR9_FLOW_METRICS_PLANE1_ERROR_CASES = [
    (
        "flow_unknown_step_in_edge_from",
        _wrap_profile_a_decision(
            "```ev-flow\ntitle: Bad Edge From\nsteps:\n  - id: a\n    label: A\n"
            "edges:\n  - from: ghost\n    to: a\n```"
        ),
        "E_FLOW_UNKNOWN_STEP",
    ),
    (
        "flow_unknown_step_in_edge_to",
        _wrap_profile_a_decision(
            "```ev-flow\ntitle: Bad Edge To\nsteps:\n  - id: a\n    label: A\n"
            "edges:\n  - from: a\n    to: ghost\n```"
        ),
        "E_FLOW_UNKNOWN_STEP",
    ),
    (
        "flow_unknown_lane",
        _wrap_profile_a_decision(
            "```ev-flow\ntitle: Bad Lane\nlanes:\n  - id: l1\n    label: Lane 1\n"
            "steps:\n  - id: a\n    label: A\n    lane: missing\n```"
        ),
        "E_FLOW_UNKNOWN_LANE",
    ),
    (
        "flow_duplicate_step",
        _wrap_profile_a_decision(
            "```ev-flow\ntitle: Dup Step\nsteps:\n  - id: a\n    label: First\n"
            "  - id: a\n    label: Second\n```"
        ),
        "E_FLOW_DUPLICATE_STEP",
    ),
    (
        "flow_invalid_kind",
        _wrap_profile_a_decision(
            "```ev-flow\ntitle: Bad Kind\nsteps:\n  - id: a\n    label: A\n    kind: branch\n```"
        ),
        "E_FLOW_INVALID_KIND",
    ),
    (
        "flow_invalid_zone",
        _wrap_profile_a_decision(
            "```ev-flow\ntitle: Bad Zone\nsteps:\n  - id: a\n    label: A\n    zone: unsafe\n```"
        ),
        "E_FLOW_INVALID_ZONE",
    ),
    (
        "flow_over_32_steps",
        _wrap_profile_a_decision(
            f"```ev-flow\ntitle: Too Many Steps\nsteps:\n{_FLOW_33_STEPS}\n```"
        ),
        "E_FLOW_TOO_LARGE",
    ),
    (
        "metrics_empty_data",
        _wrap_profile_a_decision("```ev-metrics\ntitle: Empty Metrics\n```"),
        "E_METRICS_EMPTY_DATA",
    ),
    (
        "metrics_negative_number",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: Negative\nbars:\n  - label: X\n    value: -1\n```"
        ),
        "E_METRICS_INVALID_NUMBER",
    ),
    (
        "metrics_four_decimal_number",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: Four Decimals\nbars:\n  - label: X\n    value: 1.2345\n```"
        ),
        "E_METRICS_INVALID_NUMBER",
    ),
    (
        "metrics_scientific_number",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: Scientific\nbars:\n  - label: X\n    value: 1e3\n```"
        ),
        "E_METRICS_INVALID_NUMBER",
    ),
    (
        "metrics_range_min_gt_max",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: Inverted Range\nbars:\n  - label: X\n    min: 50\n    max: 10\n```"
        ),
        "E_METRICS_INVALID_RANGE",
    ),
    (
        "metrics_mixed_value_and_min",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: Mixed Value Min\nbars:\n  - label: X\n    value: 20\n    min: 10\n```"
        ),
        "E_METRICS_INVALID_RANGE",
    ),
    (
        "metrics_breakdown_sum_zero",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: Zero Sum\nbreakdown:\n  - label: A\n    value: 0\n"
            "  - label: B\n    value: 0.000\n```"
        ),
        "E_METRICS_INVALID_BREAKDOWN",
    ),
    (
        "metrics_threshold_without_bars",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: Orphan Threshold\nbreakdown:\n  - label: A\n    value: 10\n"
            "threshold:\n  value: 5\n```"
        ),
        "E_METRICS_INVALID_THRESHOLD",
    ),
    (
        "flow_yaml_anchor",
        _wrap_profile_a_decision(
            "```ev-flow\ntitle: &anc Anchored Flow\nsteps:\n  - id: a\n    label: A\n```"
        ),
        "E_YAML_FORBIDDEN_FEATURE",
    ),
    (
        "metrics_yaml_anchor",
        _wrap_profile_a_decision(
            "```ev-metrics\ntitle: &anc Anchored Metrics\nbars:\n  - label: A\n    value: 1\n```"
        ),
        "E_YAML_FORBIDDEN_FEATURE",
    ),
]


@pytest.mark.parametrize(
    ("case_name", "markdown_src", "expected_code"),
    ADR9_FLOW_METRICS_PLANE1_ERROR_CASES,
    ids=[case[0] for case in ADR9_FLOW_METRICS_PLANE1_ERROR_CASES],
)
def test_adr9_flow_and_metrics_plane1_fail_closed_dual_host(
    toolchain: dict[str, str],
    wasm_binary: Path,
    case_name: str,
    markdown_src: str,
    expected_code: str,
) -> None:
    del case_name
    out_bytes = compile_dual_host(
        toolchain, wasm_binary, markdown_src.encode("utf-8"), flags=0, expected_exit=1
    )
    diags = parse_and_verify_diagnostics_json(out_bytes)
    assert all(d["plane"] == "plane1" for d in diags)
    codes = {d["code"] for d in diags}
    assert expected_code in codes, f"Expected {expected_code} in {codes} ({diags})"


def test_light_only_color_contract_dual_host(
    toolchain: dict[str, str], wasm_binary: Path
) -> None:
    sample_bytes = (REPO_ROOT / "fixtures" / "readme-sample-adr.md").read_bytes()
    html_bytes = compile_dual_host(
        toolchain, wasm_binary, sample_bytes, flags=0, expected_exit=0
    )
    html = verify_html_security_contract(html_bytes, expand_all=False)
    style_start = html.index("<style>") + len("<style>")
    style_end = html.index("</style>", style_start)
    css = html[style_start:style_end]
    assert "color-scheme: light;" in css
    assert "color-scheme: light dark" not in css.lower()
    assert "prefers-color-scheme" not in css.lower()
    for token in (
        "#0d2621",
        "#13352e",
        "#f5f8f6",
        "#d4ded9",
        "#42544f",
        "#0f766e",
        "#eef8f5",
        "#b45309",
        "#fef7e8",
        "#be123c",
        "#5b6f68",
    ):
        assert token in css, f"Missing expected palette token: {token}"
    allowed = {
        "#0d2621",
        "#13352e",
        "#f2f7f5",
        "#adc5bc",
        "#5eead4",
        "#ffffff",
        "#f5f8f6",
        "#d4ded9",
        "#8fa39b",
        "#111c19",
        "#42544f",
        "#0f766e",
        "#eef8f5",
        "#b45309",
        "#fef7e8",
        "#be123c",
        "#5b6f68",
        "#000000",
    }
    assert set(re.findall(r"#[0-9a-f]{6}\b", css)) <= allowed
    for removed in ("#166534", "#cfd8d5", "#f0fdfa", "#fffbeb", "#fff1f2", "#475854"):
        assert removed not in css, f"Unexpected legacy token still present: {removed}"
