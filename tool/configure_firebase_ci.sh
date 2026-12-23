#!/usr/bin/env bash
set -euo pipefail

# Ghi cấu hình Firebase client từ GitHub Actions secrets vào thư mục gốc repo.
# Không in nội dung bí mật; không bắt buộc có cấu hình để build.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

write_secret_file() {
  local env_name="$1"
  local target="$2"
  local kind="$3"
  local value="${!env_name:-}"
  if [ -z "$value" ]; then
    return 0
  fi
  mkdir -p "$(dirname "$target")"
  printf '%s' "$value" > "$target"
  case "$kind" in
    json)
      python3 -c 'import json, sys; json.load(open(sys.argv[1], encoding="utf-8"))' "$target"
      ;;
    plist)
      python3 -c 'import sys; text = open(sys.argv[1], encoding="utf-8").read(); assert "<plist" in text and "</plist>" in text' "$target"
      ;;
  esac
  echo "Đã tạo $target từ $env_name (không in nội dung)."
}

write_secret_file FIREBASE_CONFIG_JSON firebase_config.json json
write_secret_file GOOGLE_SERVICES_JSON google-services.json json
write_secret_file GOOGLE_SERVICE_INFO_PLIST GoogleService-Info.plist plist

if [ -f firebase_config.json ]; then
  python3 - <<'PY'
import json
from pathlib import Path

data = json.loads(Path("firebase_config.json").read_text(encoding="utf-8"))
required = (
    "FIREBASE_PROJECT_ID",
    "FIREBASE_API_KEY",
    "FIREBASE_APP_ID",
    "FIREBASE_MESSAGING_SENDER_ID",
)
missing = [key for key in required if not str(data.get(key, "")).strip()]
if missing:
    print("Cấu hình Firebase client còn thiếu: " + ", ".join(missing))
else:
    print("Đã có cấu hình Firebase client (không in giá trị).")
PY
else
  echo "Chưa có firebase_config.json; build sẽ ở trạng thái chưa cấu hình Firebase (vẫn đủ offline)."
fi
