#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# Postgram — production web build with the FCM Web Push (VAPID) key wired in.
#
# The web push VAPID key is a build-time secret. Read it from the environment
# so it is never committed to source control. Get the key from:
#   Firebase Console → Project settings → Cloud Messaging → Web Push
#   certificates → Generate key pair
#
# Usage:
#   FCM_WEB_VAPID_KEY=<your-key> ./scripts/build_web.sh
#   ./scripts/build_web.sh --release          # default
#   ./scripts/build_web.sh --profile
#
# Without FCM_WEB_VAPID_KEY the build still succeeds, but the client skips web
# token registration (native platforms are unaffected).
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

BUILD_MODE="${1:---release}"
VAPID_KEY="${FCM_WEB_VAPID_KEY:-}"

if [[ -z "${VAPID_KEY}" ]]; then
  echo "!! FCM_WEB_VAPID_KEY is not set." >&2
  echo "   Web push token registration will be skipped in this build." >&2
  echo "   Export FCM_WEB_VAPID_KEY=<key> to enable web notifications." >&2
fi

echo "==> flutter build web ${BUILD_MODE} (web push: $([[ -n "${VAPID_KEY}" ]] && echo enabled || echo disabled))"

flutter build web "${BUILD_MODE}" \
  --dart-define=FCM_WEB_VAPID_KEY="${VAPID_KEY}"

echo "==> Web build complete → build/web"
