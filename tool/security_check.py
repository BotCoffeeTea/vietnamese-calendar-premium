#!/usr/bin/env python3
"""Kiểm tra nhanh không có bí mật hoặc tệp ký bị commit."""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

SECRET_PATTERNS = [
    re.compile(r"-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    re.compile(r"\bAKIA[0-9A-Z]{16}\b"),
    re.compile(r"\bghp_[A-Za-z0-9]{20,}\b"),
    re.compile(r"\bsk-[A-Za-z0-9]{20,}\b"),
    re.compile(r"\bxox[baprs]-[A-Za-z0-9-]{10,}\b"),
]

FORBIDDEN_FILES = (
    "key.properties",
    ".env",
)

FORBIDDEN_SUFFIXES = (".jks", ".keystore")


def tracked_files() -> list[Path]:
    result = subprocess.run(
        ["git", "ls-files"],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        return [path for path in ROOT.rglob("*") if path.is_file() and ".git" not in path.parts]
    return [ROOT / line for line in result.stdout.splitlines() if line]


def main() -> int:
    failures: list[str] = []
    for path in tracked_files():
        if not path.exists() or not path.is_file():
            continue
        name = path.name
        if name in FORBIDDEN_FILES or name.endswith(FORBIDDEN_SUFFIXES):
            failures.append(f"Tệp ký/bí mật bị commit: {path.relative_to(ROOT)}")
            continue
        if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".gif", ".webp", ".pdf", ".ttf", ".otf", ".zip", ".apk", ".aab"}:
            continue
        if path.stat().st_size > 2_000_000:
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        for pattern in SECRET_PATTERNS:
            for match in pattern.finditer(text):
                failures.append(
                    f"Mẫu bí mật trong {path.relative_to(ROOT)}: {match.group(0)[:18]}…"
                )
                break

    if failures:
        print("Phát hiện vấn đề bảo mật:")
        for failure in failures:
            print(f"- {failure}")
        return 1
    print("Không phát hiện mẫu bí mật hoặc tệp ký bị commit.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
