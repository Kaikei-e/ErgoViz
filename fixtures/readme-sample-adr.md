---
title: Migrate CI artifact signing to a single static Rust verifier binary
date: 2026-09-14
status: proposed
affected_components:
  - tooling
  - ci
  - compiler
tags:
  - supply-chain
  - verification
  - wasm
depends-on:
  - "000012"
  - "000019"
supersedes:
  - "000007"
---

# ADR-000024: Migrate CI artifact signing to a single static Rust verifier binary

## Status

Proposed. Builds on [[000012]] (reproducible release digests) and [[000019]] (offline air-gapped runners), and supersedes [[000007]] (shell + Python verification scripts).

## Context

Three build pipelines run the same artifact signature and provenance policy using two diverging implementations:

- **Duplicate parsers.** GitHub Actions and GitLab runners call four Python scripts (`verify_sig.py`, `check_provenance.py`, `digest_manifest.py`, `policy_eval.py`), while local release previews call the new `sigcheck` static binary introduced in [[000019]].
- **Interpreter drift.** During dry-run audits across runner images, symlink resolution inside extracted tarballs diverged by interpreter version:

  | Runner runtime | Cyclic symlink entry | Escaping relative link |
  | --- | --- | --- |
  | Python 3.11 | Exit 2 (rejected) | Exit 2 (rejected) |
  | Python 3.13 | Exit 0 (allowed) | Exit 2 (rejected) |
  | `sigcheck` static binary | Exit 2 (depth cap 32) | Exit 2 (rejected) |

  This matches the policy parity gap noted in [[000021]].
- **Startup latency.** Cold container jobs spend 180-420 ms initializing the Python runtime and third-party crypto bindings per artifact batch, compared to 8-24 ms for `sigcheck`.
- **Unverified.** Behavior on FIPS-enabled enterprise runners where OpenSSL module loading is restricted has not been measured yet.

## Evidence

All numbers below were measured on the `ubuntu-24.04` x86_64 runner image against 1,640 recorded release bundles (referenced from [[000015]]):

```ev-metrics
title: Differential Parity Corpus
unit: cases
breakdown:
  - label: Both deny
    value: "612"
    tone: neutral
  - label: Both allow
    value: "1025"
    tone: ok
  - label: Documented symlink exceptions
    value: "3"
    tone: warn
```

```ev-metrics
title: Verification Latency
unit: ms
threshold:
  value: "5000"
  label: 5s CI step budget
bars:
  - label: sigcheck (direct)
    min: "8"
    max: "19"
    tone: ok
  - label: sigcheck (wrapper)
    min: "11"
    max: "24"
    tone: ok
  - label: Python 3.13 (direct)
    min: "72"
    max: "195"
    tone: warn
  - label: Python venv + pip cache
    min: "180"
    max: "420"
    tone: danger
```

```text
$ sigcheck-diff --corpus fixtures/release-bundles.json
checked: 1640 (both_deny=612, both_allow=1025, mismatch=0, exceptions=3)
```

## Alternatives

```ev-compare
options:
  static: Single static binary
  dual: Keep Python + binary
  pyonly: Python everywhere
  sidecar: Container sidecar
criteria:
  - Single policy source: [high, low, high, high]
  - Cold-start latency: [high, mid, low, low]
  - Air-gapped portability: [high, low, mid, low]
  - Incremental rollout: [high, high, mid, mid]
  - FIPS runtime coverage: [?, mid, high, ?]
verdict: static
```

- **Keep Python and `sigcheck` in parallel.** Avoids retiring legacy CI jobs immediately, but every policy rule change requires editing and auditing two codebases.
- **Standardize on Python everywhere.** Preserves existing scripts, but retains interpreter-version drift and requires bundling crypto wheels into air-gapped runners ([[000019]]).
- **Run a verification container sidecar.** Isolates runtime dependencies, but adds image pull latency and fails in rootless environments without container nested execution.

## Decision

Consolidate all signature, digest, and provenance checks into the single static binary `sigcheck` (`cli`, `ci-github`, and `ci-gitlab` subcommands sharing one pure `policy` library), retiring the Python scripts only after all four staged gates pass:

```ev-flow
title: Four-Stage Rollout & Retirement Gate
lanes:
  - id: bin
    label: sigcheck binary
  - id: ci
    label: CI workflows
  - id: py
    label: Python scripts
steps:
  - id: s1
    label: "Step 1: Add adapters"
    lane: bin
    note: Match exit codes and JSON output
    zone: reversible
  - id: s2
    label: "Step 2: Port unit tests"
    lane: py
    note: Run without Python on PATH
    zone: reversible
  - id: s3
    label: "Step 3: Switch CI wiring"
    lane: ci
    note: Revertible via single commit
    zone: reversible
  - id: gate
    label: "Gate (a-c)"
    kind: gate
    note: 14 days, 0 false denies
    zone: gate
  - id: s4
    label: "Step 4: Remove Python"
    lane: bin
    note: Snapshot expected outputs
    zone: irreversible
edges:
  - from: s1
    to: s2
  - from: s2
    to: s3
    label: 0 diff
  - from: s3
    to: gate
  - from: gate
    to: s4
```

```ev-tree
title: sigcheck Module Layout
children:
  - label: policy (pure)
    note: No filesystem I/O
    children:
      - Digest check
      - Symlink depth guard
  - label: adapters
    note: Thin I/O wrappers
    children:
      - ci-github
      - ci-gitlab
```

- **Step 1 (Adapters & parity):** Extend differential tests across `ci-github` and `ci-gitlab` payloads, comparing exit codes, stdout JSON, and stderr messages.
- **Step 2 (Self-contained tests):** Port remaining regression cases into `sigcheck` so `cargo test` passes with no `python3` binary on `PATH`.
- **Step 3 (Reversible wiring):** Switch workflow steps to `sigcheck` in an isolated commit while keeping the Python scripts and differential job active.
- **Step 4 (Retirement):** Delete `scripts/verify/*.py` only once Gate (a-c) holds (0 mismatches, documented exceptions, 14 days with 0 false denies).

## Consequences

### Pros

- Single pure policy library shared by local release previews and every CI provider.
- Sub-25 ms startup with zero runtime interpreter or wheel cache dependencies.
- Consistent cyclic-symlink rejection independent of host Python version.

### Cons / Tradeoffs

- Requires a cross-compiled release binary for Linux `x86_64`, `arm64`, and macOS `arm64`.
- Removes an independent reference implementation after Step 4, relying on pinned golden test outputs.

### Risks

- Broken binary builds block every release pipeline until a maintainer fixes the build or reverts Step 3.
- Undocumented CI runner environment variables may differ between hosted and self-hosted agents.

### Unknowns

- Throughput on archives larger than 2 GiB (> 50,000 entries).
- Pure-Rust Ed25519 acceptance on FIPS-enforcing runners.
- Empty-cache build time inside minimal Alpine containers.

### Revisit Threshold

- Revisit if Step 3 experiences more than 1 false denial during the 14-day soak window.
- Revisit if FIPS compliance mandates delegating Ed25519 verification to a system-provided dynamic library.

## Related ADRs

- [[000007]]: Original shell and Python verification pipeline superseded by this decision.
- [[000012]]: Canonical SHA-256 release digest manifest format.
- [[000015]]: Recorded release bundle differential test corpus.
- [[000019]]: Offline air-gapped runner portability constraints.
- [[000021]]: Initial audit documenting cyclic-symlink interpreter divergence.
