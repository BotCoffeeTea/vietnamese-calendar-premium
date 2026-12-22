#!/usr/bin/env python3
"""Kiểm tra bảo mật cơ bản: bí mật, phụ thuộc và giấy phép/nguồn dữ liệu.

Chạy trong workflow Security Audit và có thể chạy cục bộ:

    python3 tool/security_check.py

Không cần mạng, không dùng khóa bí mật và không cần dịch vụ trả phí. Các kiểm
tra chỉ đọc tệp trong repo nên kết quả ổn định giữa các lần chạy.
"""

from __future__ import annotations

import json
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
    re.compile(r"\bGOCSPX-[A-Za-z0-9_-]{20,}\b"),
    re.compile(r"\bglpat-[A-Za-z0-9_-]{20,}\b"),
]

FORBIDDEN_FILES = (
    "key.properties",
    ".env",
    "firebase_config.json",
    "google-services.json",
    "GoogleService-Info.plist",
)

FORBIDDEN_SUFFIXES = (".jks", ".keystore", ".p12")

BINARY_SUFFIXES = {
    ".png",
    ".jpg",
    ".jpeg",
    ".gif",
    ".webp",
    ".pdf",
    ".ttf",
    ".otf",
    ".zip",
    ".apk",
    ".aab",
}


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


def secret_findings() -> list[str]:
    failures: list[str] = []
    for path in tracked_files():
        if not path.exists() or not path.is_file():
            continue
        name = path.name
        if name in FORBIDDEN_FILES or name.endswith(FORBIDDEN_SUFFIXES):
            failures.append(f"Tệp ký/bí mật bị commit: {path.relative_to(ROOT)}")
            continue
        if path.suffix.lower() in BINARY_SUFFIXES:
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
    return failures


def _pubspec_dependencies(
    text: str,
) -> tuple[list[tuple[str, str, str, dict[str, str]]], bool]:
    """Đọc các phụ thuộc trong pubspec.yaml mà không cần PyYAML."""
    entries: list[tuple[str, str, str, dict[str, str]]] = []
    has_overrides = False
    section: str | None = None
    lines = text.splitlines()
    index = 0
    while index < len(lines):
        raw = lines[index]
        stripped = raw.strip()
        if raw and not raw[0].isspace():
            if stripped.endswith(":") and not stripped.startswith("#"):
                section = stripped[:-1].strip()
                if section == "dependency_overrides":
                    has_overrides = True
            else:
                section = None
            index += 1
            continue
        if (
            section in ("dependencies", "dev_dependencies")
            and raw.startswith("  ")
            and not raw.startswith("    ")
            and stripped
            and not stripped.startswith("#")
            and ":" in stripped
        ):
            name, _, value = stripped.partition(":")
            nested: dict[str, str] = {}
            j = index + 1
            while j < len(lines):
                nxt = lines[j]
                if not nxt.strip() or nxt.lstrip().startswith("#"):
                    j += 1
                    continue
                if not nxt.startswith("    "):
                    break
                nested[nxt.strip().split(":", 1)[0].strip()] = nxt.strip()
                j += 1
            entries.append((section, name.strip(), value.strip(), nested))
            index = j
            continue
        index += 1
    return entries, has_overrides


def dependency_findings() -> list[str]:
    failures: list[str] = []
    pubspec = ROOT / "pubspec.yaml"
    if not pubspec.exists():
        return ["Thiếu pubspec.yaml."]
    entries, has_overrides = _pubspec_dependencies(
        pubspec.read_text(encoding="utf-8")
    )
    if has_overrides:
        failures.append(
            "pubspec.yaml có dependency_overrides; cần ghi rõ lý do và nguồn."
        )
    if not entries:
        failures.append("pubspec.yaml không có phụ thuộc nào được nhận diện.")
    for section, name, value, nested in entries:
        nested_keys = set(nested)
        if "git" in nested_keys or "path" in nested_keys:
            failures.append(
                f"Phụ thuộc {section}.{name} dùng nguồn git/path thay vì pub.dev có kiểm soát."
            )
        if value in ("", "any", "*") and "sdk" not in nested_keys:
            failures.append(
                f"Phụ thuộc {section}.{name} thiếu ràng buộc phiên bản."
            )
        if value.startswith("http://") or any(
            "http://" in declaration for declaration in nested.values()
        ):
            failures.append(
                f"Phụ thuộc {section}.{name} dùng URL http:// không mã hóa."
            )

    package_json = ROOT / "package.json"
    if package_json.exists():
        try:
            payload = json.loads(package_json.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            failures.append("package.json không đúng định dạng JSON.")
        else:
            for section in ("dependencies", "devDependencies"):
                packages = payload.get(section, {})
                if not isinstance(packages, dict):
                    failures.append(f"package.json: {section} không phải đối tượng.")
                    continue
                for name, spec in packages.items():
                    if not isinstance(spec, str) or not spec.strip():
                        failures.append(
                            f"package.json: {section}.{name} thiếu ràng buộc phiên bản."
                        )
                    elif spec.startswith(
                        ("file:", "link:", "git+http://", "github:", "latest", "*")
                    ):
                        failures.append(
                            f"package.json: {section}.{name} dùng nguồn/phiên bản chưa khóa ({spec})."
                        )
    return failures


def _read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        return ""


def license_findings() -> list[str]:
    failures: list[str] = []
    license_file = ROOT / "LICENSE"
    if not license_file.exists():
        failures.append("Thiếu tệp LICENSE.")
    else:
        license_text = _read_text(license_file)
        if "Permission is hereby granted" not in license_text:
            failures.append("LICENSE không khớp giấy phép MIT đã khai báo.")

    required_docs = (
        "docs/content/LICENSES.md",
        "docs/content/SOURCES.md",
    )
    for rel in required_docs:
        path = ROOT / rel
        if not path.exists() or not _read_text(path).strip():
            failures.append(f"Thiếu tài liệu nguồn/quyền: {rel}.")

    docs_text = "\n".join(
        _read_text(path) for path in sorted((ROOT / "docs").rglob("*.md"))
    )
    data_dir = ROOT / "assets" / "data"
    if not data_dir.exists():
        return failures
    for asset in sorted(data_dir.rglob("*.json")):
        relative = asset.relative_to(ROOT).as_posix()
        if relative not in docs_text and asset.name not in docs_text:
            failures.append(
                f"Dữ liệu {relative} chưa được ghi nguồn/quyền trong docs/."
            )
        if not asset.name.startswith("prayers"):
            continue
        try:
            payload = json.loads(asset.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            failures.append(f"{relative} không đúng định dạng JSON.")
            continue
        articles = payload.get("articles") if isinstance(payload, dict) else None
        if not isinstance(articles, list) or not articles:
            failures.append(f"{relative} thiếu danh sách articles.")
            continue
        seen: set[str] = set()
        for idx, article in enumerate(articles, start=1):
            if not isinstance(article, dict):
                failures.append(f"{relative}: bài #{idx} không phải đối tượng.")
                continue
            article_id = article.get("id")
            label = (
                article_id
                if isinstance(article_id, str) and article_id
                else f"#{idx}"
            )
            if not isinstance(article_id, str) or not article_id.strip():
                failures.append(f"{relative}: bài {label} thiếu id.")
            elif article_id in seen:
                failures.append(f"{relative}: id trùng {article_id}.")
            else:
                seen.add(article_id)
            for field in ("source", "license"):
                value = article.get(field)
                if not isinstance(value, str) or not value.strip():
                    failures.append(f"{relative}: bài {label} thiếu {field}.")
                elif value.strip().lower() in (
                    "unknown",
                    "todo",
                    "tbd",
                    "chưa rõ",
                ):
                    failures.append(
                        f"{relative}: bài {label} có {field} còn để trống/ghi tạm."
                    )
    return failures


def main() -> int:
    checks = (
        ("Bí mật/tệp ký", secret_findings()),
        ("Phụ thuộc", dependency_findings()),
        ("Giấy phép/nguồn dữ liệu", license_findings()),
    )
    failures = [
        f"[{title}] {finding}" for title, findings in checks for finding in findings
    ]

    if failures:
        print("Phát hiện vấn đề bảo mật:")
        for failure in failures:
            print(f"- {failure}")
        return 1
    print(
        "Không phát hiện mẫu bí mật, phụ thuộc chưa khóa hoặc dữ liệu thiếu "
        "nguồn/quyền."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
