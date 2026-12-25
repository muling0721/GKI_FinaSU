#!/usr/bin/env python3
"""Disable FinaSU's independent path hiding backend at build time.

FinaSU's kernel/feature/path_hide.c keeps its implementation behind
`#if defined(__aarch64__)` and provides a stub `#else` branch that reports
`supported = 0` to the manager. Rewriting that guard to `#if 0` compiles the
stub instead, so the kernel advertises no path-hiding backend.

Usage: disable_path_hide.py <path/to/path_hide.c>
"""

import sys

MARKER = "#if defined(__aarch64__)"
DISABLED = "#if 0 /* disabled by use_path_hide=false */"


def main(argv):
    if len(argv) != 2:
        print("usage: disable_path_hide.py <path_hide.c>", file=sys.stderr)
        return 2
    path = argv[1]
    try:
        text = open(path, encoding="utf-8", errors="surrogateescape").read()
    except FileNotFoundError:
        print(f"{path} not found, skipped")
        return 0
    if DISABLED in text:
        print("path_hide is already disabled")
        return 0
    if text.count(MARKER) != 1:
        print(f"{path}: unexpected __aarch64__ guard count", file=sys.stderr)
        return 1
    text = text.replace(MARKER, DISABLED, 1)
    open(path, "w", encoding="utf-8", errors="surrogateescape").write(text)
    print("path_hide.c implementation disabled (stub branch is used)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
