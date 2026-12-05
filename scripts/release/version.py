#!/usr/bin/env python3
"""Release version helpers: moon.mod SoT, tag checks, CHANGELOG extraction.

Stdlib-only. Used by pytest and the GitHub Actions release workflow (ADR-000010).
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

SEMVER_RE = re.compile(
    r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)"
    r"(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)"
    r"(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?"
    r"(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$"
)
MOON_MOD_VERSION_RE = re.compile(
    r'(?m)^version\s*=\s*"(?P<version>[^"]+)"\s*$'
)
CHANGELOG_HEADING_RE = re.compile(
    r"(?m)^## \[(?P<version>[^\]]+)\](?:\s*-\s*(?P<date>\S+))?\s*$"
)


def read_moon_mod_version(moon_mod: Path) -> str:
    text = moon_mod.read_text(encoding="utf-8")
    match = MOON_MOD_VERSION_RE.search(text)
    if match is None:
        raise ValueError(f"no version = \"...\" field found in {moon_mod}")
    version = match.group("version")
    if SEMVER_RE.match(version) is None:
        raise ValueError(f"moon.mod version is not semver: {version!r}")
    return version


def normalize_tag_to_version(tag: str) -> str:
    raw = tag.strip()
    if raw.startswith("refs/tags/"):
        raw = raw[len("refs/tags/") :]
    if raw.startswith("v") and SEMVER_RE.match(raw[1:]) is not None:
        return raw[1:]
    return raw


def check_tag_matches_version(tag_or_version: str, moon_mod_version: str) -> str | None:
    normalized = normalize_tag_to_version(tag_or_version)
    if SEMVER_RE.match(normalized) is None:
        return f"tag/version {tag_or_version!r} is not a valid semver (optionally with v prefix)"
    if normalized != moon_mod_version:
        return (
            f"release version {normalized!r} does not match moon.mod version "
            f"{moon_mod_version!r}"
        )
    return None


def extract_changelog_section(changelog_text: str, version: str) -> str:
    matches = list(CHANGELOG_HEADING_RE.finditer(changelog_text))
    for index, match in enumerate(matches):
        if match.group("version") != version:
            continue
        start = match.start()
        end = matches[index + 1].start() if index + 1 < len(matches) else len(changelog_text)
        section = changelog_text[start:end].strip()
        if not section:
            raise ValueError(f"empty CHANGELOG section for version {version}")
        return section + "\n"
    raise ValueError(f"CHANGELOG.md has no ## [{version}] section")


def _cmd_read(args: argparse.Namespace) -> int:
    version = read_moon_mod_version(Path(args.moon_mod))
    sys.stdout.write(f"{version}\n")
    return 0


def _cmd_check_tag(args: argparse.Namespace) -> int:
    moon_version = read_moon_mod_version(Path(args.moon_mod))
    err = check_tag_matches_version(args.tag, moon_version)
    if err is not None:
        sys.stderr.write(f"Error: {err}\n")
        return 1
    sys.stdout.write(f"OK: tag matches moon.mod version {moon_version}\n")
    return 0


def _cmd_extract_changelog(args: argparse.Namespace) -> int:
    text = Path(args.changelog).read_text(encoding="utf-8")
    section = extract_changelog_section(text, args.version)
    if args.output:
        Path(args.output).write_text(section, encoding="utf-8")
    else:
        sys.stdout.write(section)
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    read_p = sub.add_parser("read", help="Print moon.mod version")
    read_p.add_argument("--moon-mod", default="moon.mod")
    read_p.set_defaults(func=_cmd_read)

    check_p = sub.add_parser("check-tag", help="Fail unless tag matches moon.mod")
    check_p.add_argument("tag", help="Git tag (vX.Y.Z) or bare version X.Y.Z")
    check_p.add_argument("--moon-mod", default="moon.mod")
    check_p.set_defaults(func=_cmd_check_tag)

    extract_p = sub.add_parser(
        "extract-changelog", help="Extract one Keep a Changelog section"
    )
    extract_p.add_argument("version", help="Bare semver without v prefix")
    extract_p.add_argument("--changelog", default="CHANGELOG.md")
    extract_p.add_argument("--output", default="")
    extract_p.set_defaults(func=_cmd_extract_changelog)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        return int(args.func(args))
    except (OSError, ValueError) as exc:
        sys.stderr.write(f"Error: {exc}\n")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
