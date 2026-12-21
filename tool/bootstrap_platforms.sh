#!/usr/bin/env bash
set -euo pipefail

# Tạo thư mục nền tảng Android/iOS trong thư mục tạm rồi sao chép vào repo.
# Cách này tránh `flutter create .` ghi đè mã nguồn hoặc manifest của dự án.
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

flutter create \
  --platforms=android,ios \
  --org vn.lichviet \
  --project-name vietnamese_calendar_premium \
  --description "Lịch Việt Nam Premium" \
  --no-pub \
  "$TMP_DIR/app"

rm -rf android ios
cp -R "$TMP_DIR/app/android" ./android
cp -R "$TMP_DIR/app/ios" ./ios

python3 tool/prepare_platforms.py
