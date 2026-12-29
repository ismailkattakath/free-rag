#!/usr/bin/env python3
"""Extraction snapshot: re-extract every fixtures/extract/<name>.html and compare it
with the recorded <name>.md, byte for byte.

GOES RED WHEN the extractor's output changes, which is what a flake.lock bump that moves
trafilatura does (2.3.1 -> 2.4.0 dropped " | Google for Developers" from every devsite
title). Retrieval quality is invisible in a diff, so this makes the change visible: re-bench,
re-ingest, re-bench, then `--update` (fixtures/extract/README.md).

Offline and credential-free: it runs inside the flake's no-network check sandbox.
"""

from __future__ import annotations

import difflib
import pathlib
import re
import sys

import ingest

FIXTURES = pathlib.Path(__file__).resolve().parent / "fixtures" / "extract"
SOURCE_RE = re.compile(r"^Source: (\S+)$", re.M)


def render(html_path: pathlib.Path, url: str) -> str:
    page = ingest.extract(html_path.read_text(encoding="utf-8"), url)
    return "(no article body extracted)\n" if page is None else ingest.render_body(page)


def main(argv: list[str]) -> int:
    update = argv == ["--update"]
    if argv and not update:
        print("usage: check_extract.py [--update]", file=sys.stderr)
        return 2
    fixtures = sorted(FIXTURES.glob("*.html"))
    if not fixtures:
        print(f"check_extract: no fixtures in {FIXTURES}", file=sys.stderr)
        return 1
    changed = 0
    for html in fixtures:
        expected_path = html.with_suffix(".md")
        expected = expected_path.read_text(encoding="utf-8")
        m = SOURCE_RE.search(expected)
        if not m:
            print(
                f"check_extract: {expected_path.name} has no 'Source: <url>' line",
                file=sys.stderr,
            )
            return 1
        got = render(html, m.group(1))
        if got == expected:
            print(f"  ok   {html.stem}")
            continue
        changed += 1
        if update:
            expected_path.write_text(got, encoding="utf-8")
            print(f"  re-recorded {expected_path.name}")
            continue
        print(f"  CHANGED {html.stem}")
        sys.stdout.writelines(
            difflib.unified_diff(
                expected.splitlines(keepends=True),
                got.splitlines(keepends=True),
                f"{expected_path.name} (recorded)",
                f"{html.stem} (extracted now)",
                n=1,
            )
        )
    if changed and not update:
        print(
            f"\ncheck_extract: extraction output changed on {changed} fixture(s). The extractor "
            "moved (a flake.lock bump?). Re-bench and re-ingest, then re-record with "
            "`nix develop --command python3 check_extract.py --update` (fixtures/extract/README.md).",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
