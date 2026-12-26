#!/usr/bin/env python3
"""Checks that every text the app shows has a Turkish translation.

The compiler lists the localizable strings of each Swift file in `.stringsdata` files when the
build runs with SWIFT_EMIT_LOC_STRINGS=YES. This compares them with the string catalog and fails
when a key is missing or has no Turkish value, so a new screen cannot ship in English only.

Usage: scripts/check-strings.py <derived data folder>
"""
import json
import pathlib
import sys

CATALOG = pathlib.Path(__file__).resolve().parent.parent / "DayTracker/Resources/Localizable.xcstrings"
LANGUAGES = ["tr"]


def keys_in(node, found):
    if isinstance(node, dict):
        if isinstance(node.get("key"), str):
            found.add(node["key"])
        for value in node.values():
            keys_in(value, found)
    elif isinstance(node, list):
        for value in node:
            keys_in(value, found)


def main():
    build = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build")
    files = list(build.rglob("*.stringsdata"))
    extracted = set()
    for path in files:
        data = json.loads(path.read_text(encoding="utf-8"))
        for table, entries in data.get("tables", {}).items():
            if table == "Localizable":
                keys_in(entries, extracted)
    print(f"{len(files)} stringsdata files, {len(extracted)} keys in code")
    if not files:
        print("No stringsdata found: build with SWIFT_EMIT_LOC_STRINGS=YES")
        return 1
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
    missing = sorted(k for k in extracted if k not in catalog)
    untranslated = sorted(
        k for k in extracted if k in catalog
        and any(lang not in catalog[k].get("localizations", {}) for lang in LANGUAGES)
    )
    unused = sorted(k for k in catalog if k not in extracted)
    for key in missing:
        print(f"::error title=Missing translation::{key!r} is not in Localizable.xcstrings")
    for key in untranslated:
        print(f"::error title=Missing translation::{key!r} has no {', '.join(LANGUAGES)} value")
    if unused:
        print(f"{len(unused)} catalog keys not found in code (built in strings, enums or plain String calls):")
        for key in unused:
            print(f"  {key!r}")
    return 1 if missing or untranslated else 0


if __name__ == "__main__":
    sys.exit(main())
