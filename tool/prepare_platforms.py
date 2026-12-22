#!/usr/bin/env python3
"""Patching các thư mục nền tảng do `flutter create` sinh ra.

Script idempotent: chạy lại nhiều lần không nhân đôi permission/receiver.
"""

from __future__ import annotations

import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def write(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def patch_kotlin_version() -> None:
    targets = [
        ROOT / "android/settings.gradle.kts",
        ROOT / "android/settings.gradle",
    ]
    for path in targets:
        if not path.exists():
            continue
        content = read(path)
        content = re.sub(
            r'id\((["\'])org\.jetbrains\.kotlin\.android\1\)\s+version\s+(["\'])[^"\']+\2',
            r'id(\1org.jetbrains.kotlin.android\1) version "2.2.20"',
            content,
        )
        content = re.sub(
            r'id\s+(["\'])org\.jetbrains\.kotlin\.android\1\s+version\s+(["\'])[^"\']+\2',
            r'id \1org.jetbrains.kotlin.android\1 version "2.2.20"',
            content,
        )
        write(path, content)

    for name in ("android/build.gradle", "android/build.gradle.kts"):
        path = ROOT / name
        if not path.exists():
            continue
        content = read(path)
        content = re.sub(
            r"(?m)^(\s*)(?:ext\.kotlin_version|kotlinVersion)\s*=\s*.*$",
            r'\1ext.kotlin_version = "2.2.20"',
            content,
        )
        write(path, content)


def patch_android_manifest() -> None:
    manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
    if not manifest.exists():
        return
    content = read(manifest)

    permissions = [
        ("android.permission.POST_NOTIFICATIONS", True),
        ("android.permission.RECEIVE_BOOT_COMPLETED", True),
        ("android.permission.ACCESS_FINE_LOCATION", True),
        ("android.permission.ACCESS_COARSE_LOCATION", True),
        ("android.permission.SCHEDULE_EXACT_ALARM", True),
    ]
    for permission, required in permissions:
        if permission in content:
            continue
        line = f'    <uses-permission android:name="{permission}" />\n'
        if required:
            marker = "<application"
            if marker in content:
                content = content.replace(marker, line + marker, 1)
            else:
                content = content.replace("</manifest>", line + "</manifest>", 1)

    queries = """    <queries>
        <intent>
            <action android:name="android.intent.action.TTS_SERVICE" />
        </intent>
    </queries>
"""
    if "android.intent.action.TTS_SERVICE" not in content:
        content = content.replace("<application", queries + "    <application", 1)

    receivers = """        <receiver
            android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver
            android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
"""
    if "ScheduledNotificationReceiver" not in content:
        content = content.replace("</application>", receivers + "    </application>", 1)

    content = re.sub(
        r'android:label="[^"]*"',
        'android:label="@string/app_name"',
        content,
        count=1,
    )
    write(manifest, content)

    strings = ROOT / "android/app/src/main/res/values/strings.xml"
    if strings.exists():
        text = read(strings)
        if "app_name" in text:
            text = re.sub(
                r'<string name="app_name">[^<]*</string>',
                '<string name="app_name">Lịch Việt Nam</string>',
                text,
            )
        else:
            text = text.replace(
                "</resources>",
                '    <string name="app_name">Lịch Việt Nam</string>\n</resources>',
            )
        write(strings, text)
    else:
        write(
            strings,
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<resources>\n"
            '    <string name="app_name">Lịch Việt Nam</string>\n'
            "</resources>\n",
        )


def patch_android_gradle() -> None:
    groovy = ROOT / "android/app/build.gradle"
    kts = ROOT / "android/app/build.gradle.kts"
    if kts.exists():
        _patch_kts(kts)
    elif groovy.exists():
        _patch_groovy(groovy)


def _patch_groovy(path: Path) -> None:
    content = read(path)
    content = re.sub(
        r"(?m)^(\s*)compileSdk(?:Version)?\s+.*$",
        r"\1compileSdkVersion 36",
        content,
    )
    content = re.sub(
        r"(?m)^(\s*)minSdk(?:Version)?\s+.*$",
        r"\1minSdkVersion 24",
        content,
    )

    if "coreLibraryDesugaringEnabled" not in content:
        if re.search(r"compileOptions\s*\{", content):
            content = re.sub(
                r"compileOptions\s*\{",
                "compileOptions {\n        coreLibraryDesugaringEnabled true",
                content,
                count=1,
            )

    if "multiDexEnabled" not in content:
        content = re.sub(
            r"defaultConfig\s*\{",
            "defaultConfig {\n        multiDexEnabled true",
            content,
            count=1,
        )

    if "coreLibraryDesugaring" not in content:
        if "dependencies {" in content:
            content = re.sub(
                r"dependencies\s*\{",
                "dependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'",
                content,
                count=1,
            )
        else:
            content += (
                "\ndependencies {\n"
                "    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n"
                "}\n"
            )
    write(path, content)


def _patch_kts(path: Path) -> None:
    content = read(path)
    content = re.sub(
        r"(?m)^(\s*)compileSdk\s*=?.*$",
        r"\1compileSdk = 36",
        content,
    )
    content = re.sub(
        r"(?m)^(\s*)minSdk\s*=?.*$",
        r"\1minSdk = 24",
        content,
    )

    if "isCoreLibraryDesugaringEnabled" not in content:
        if re.search(r"compileOptions\s*\{", content):
            content = re.sub(
                r"compileOptions\s*\{",
                "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
                content,
                count=1,
            )

    if "multiDexEnabled" not in content:
        content = re.sub(
            r"defaultConfig\s*\{",
            "defaultConfig {\n        multiDexEnabled = true",
            content,
            count=1,
        )

    if "coreLibraryDesugaring(" not in content:
        if re.search(r"dependencies\s*\{", content):
            content = re.sub(
                r"dependencies\s*\{",
                'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")',
                content,
                count=1,
            )
        else:
            content += (
                "\ndependencies {\n"
                '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
                "}\n"
            )
    write(path, content)


def patch_ios_info_plist() -> None:
    plist = ROOT / "ios/Runner/Info.plist"
    if not plist.exists():
        return
    content = read(plist)

    if "NSLocationWhenInUseUsageDescription" not in content:
        content = content.replace(
            "</dict>",
            "    <key>NSLocationWhenInUseUsageDescription</key>\n"
            "    <string>Ứng dụng dùng vị trí để hiển thị thời tiết tại nơi bạn ở khi bạn chọn dùng vị trí hiện tại.</string>\n"
            "</dict>",
            1,
        )

    content = re.sub(
        r"<key>CFBundleDisplayName</key>\s*<string>[^<]*</string>",
        "<key>CFBundleDisplayName</key>\n    <string>Lịch Việt Nam</string>",
        content,
        count=1,
    )
    write(plist, content)


def patch_ios_app_delegate() -> None:
    app_delegate = ROOT / "ios/Runner/AppDelegate.swift"
    if not app_delegate.exists():
        return
    content = read(app_delegate)
    if "import UserNotifications" not in content:
        content = content.replace(
            "import Flutter",
            "import Flutter\nimport UserNotifications",
            1,
        )
    if "UNUserNotificationCenter.current().delegate" not in content:
        content = content.replace(
            "GeneratedPluginRegistrant.register(with: self)",
            "UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate\n"
            "    GeneratedPluginRegistrant.register(with: self)",
            1,
        )
    write(app_delegate, content)


def patch_ios_google_sign_in() -> None:
    """Thêm GIDClientID và URL scheme đảo của OAuth client iOS nếu có biến môi trường.

    Chỉ chạy khi GOOGLE_IOS_CLIENT_ID được đặt lúc build; thông tin này là cấu
    hình client công khai, không phải khóa bí mật.
    """
    plist = ROOT / "ios/Runner/Info.plist"
    if not plist.exists():
        return
    client_id = os.environ.get("GOOGLE_IOS_CLIENT_ID", "").strip()
    reversed_id = os.environ.get("GOOGLE_IOS_REVERSED_CLIENT_ID", "").strip()
    if not client_id:
        return
    content = read(plist)
    if "GIDClientID" not in content:
        content = content.replace(
            "</dict>",
            "    <key>GIDClientID</key>\n"
            f"    <string>{client_id}</string>\n"
            "</dict>",
            1,
        )
    if reversed_id and "CFBundleURLSchemes" not in content:
        content = content.replace(
            "</dict>",
            "    <key>CFBundleURLTypes</key>\n"
            "    <array>\n"
            "        <dict>\n"
            "            <key>CFBundleTypeRole</key>\n"
            "            <string>Editor</string>\n"
            "            <key>CFBundleURLSchemes</key>\n"
            "            <array>\n"
            f"                <string>{reversed_id}</string>\n"
            "            </array>\n"
            "        </dict>\n"
            "    </array>\n"
            "</dict>",
            1,
        )
    write(plist, content)


def main() -> None:
    patch_android_manifest()
    patch_android_gradle()
    patch_kotlin_version()
    patch_ios_info_plist()
    patch_ios_app_delegate()
    patch_ios_google_sign_in()
    print("Đã vá cấu hình Android/iOS.")


if __name__ == "__main__":
    main()
