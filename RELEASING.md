# Releasing ErgoViz

ErgoViz versions use [Semantic Versioning](https://semver.org/). The single
source of truth is the `version` field in root `moon.mod`. Git tags are
`vX.Y.Z` and must match that field exactly.

Before any release path:

1. Update `moon.mod` `version` (and only that field as the package version).
2. Add a Keep a Changelog section for the same version in `CHANGELOG.md`.
3. Merge the release prep PR to `main`.
4. Confirm CI is green on `main` (`moonbit-compiler`, `harness-lint`, `adr-graph`).

Do **not** create tags or GitHub Releases from a dirty or unreviewed tree. The
owner cuts the release after review.

## Path A — push a tag

From the commit on `main` that already contains the matching `moon.mod` and
`CHANGELOG.md` section:

```bash
git tag -a "v0.1.0" -m "ErgoViz 0.1.0"
git push origin "v0.1.0"
```

Pushing `v*.*.*` runs `.github/workflows/release.yml`, which:

- installs the pinned MoonBit toolchain
- runs `moon fmt --check`, `moon check --target wasm --deny-warn`, `moon test --target wasm`
- builds `_build/wasm/release/build/wasm_abi/wasm_abi.wasm` twice and compares SHA-256
- verifies the tag matches `moon.mod`
- writes `SHA256SUMS` and publishes a GitHub Release with the WASM artifact and
  the matching `CHANGELOG.md` section as notes

## Path B — workflow_dispatch with a version input

1. Open **Actions → Release → Run workflow**.
2. Enter the bare version (example: `0.1.0`, no `v` prefix). The value must
   equal `moon.mod` on the selected ref (usually `main`).
3. After fmt / check / test / deterministic release build succeed, the workflow
   creates tag `v<version>` on that commit and publishes the GitHub Release.

## Local checks (optional)

```bash
python3 scripts/release/version.py read
python3 scripts/release/version.py check-tag v0.1.0
python3 scripts/release/version.py extract-changelog 0.1.0
node hosts/js/cli.mjs --version
moon build --target wasm --release
```

## Artifacts

v0.1.0 ships the single Core WASM entry point produced by MoonBit:

- `ergoviz-<version>.wasm` — release build of `src/wasm_abi` (zero host imports)
- `SHA256SUMS` — SHA-256 digests of release assets

Node.js (`hosts/js`) and Wasmtime (`hosts/wasmtime/runner.wat`) hosts remain
source wrappers that load the published `.wasm`; they are not separate compiled
binaries. WIT component artifacts are intentionally out of scope (see ADR-000005).
