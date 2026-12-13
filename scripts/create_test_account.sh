#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# Postgram — create the TEST ACCOUNT on the LIVE Firebase project.
#
#   Email:    test@postgram.com
#   Password: 12345678
#   Username: testgram
#
# Idempotent: if the account already exists, the password is verified instead
# and the Firestore profile is (re)provisioned if missing.
#
# PREREQUISITE: Firebase Auth (Identity Toolkit) must be enabled on the project
# with the Email/Password provider:
#   Firebase Console → Build → Authentication → Sign-in method → Email/Password → ON
# (Audit finding: identitytoolkit currently returns CONFIGURATION_NOT_FOUND
# for project postgram-51dc3 — Auth is not enabled yet.)
#
# Usage:
#   ./scripts/create_test_account.sh
#   FIREBASE_WEB_API_KEY=AIza... ./scripts/create_test_account.sh   # override key
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

PROJECT_ID="postgram-51dc3"
KEY="${FIREBASE_WEB_API_KEY:-AIzaSyC5ce3bwnMZla5OHTem40lL8BaOT11G91I}"
EMAIL="test@postgram.com"
PASSWORD="12345678"
USERNAME="testgram"
DISPLAY_NAME="Postgram Test Account"

AUTH_BASE="https://identitytoolkit.googleapis.com/v1/accounts"
FS_BASE="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents"

echo "==> Creating / verifying Auth user ${EMAIL} on project ${PROJECT_ID} ..."

SIGNUP=$(curl -s -m 30 -X POST "${AUTH_BASE}:signUp?key=${KEY}" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"${EMAIL}\",\"password\":\"${PASSWORD}\",\"returnSecureToken\":true}")

if echo "$SIGNUP" | grep -q '"idToken"'; then
  echo "    ✔ Account created."
elif echo "$SIGNUP" | grep -q 'EMAIL_EXISTS'; then
  echo "    ℹ Account already exists — verifying password via signInWithPassword ..."
  SIGNUP=$(curl -s -m 30 -X POST "${AUTH_BASE}:signInWithPassword?key=${KEY}" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${EMAIL}\",\"password\":\"${PASSWORD}\",\"returnSecureToken\":true}")
  echo "$SIGNUP" | grep -q '"idToken"' || { echo "    ✘ Password mismatch / sign-in failed:"; echo "$SIGNUP"; exit 1; }
  echo "    ✔ Password verified."
else
  echo "    ✘ Unexpected response from Auth API (is Email/Password enabled in the console?):"
  echo "$SIGNUP"
  exit 1
fi

ID_TOKEN=$(echo "$SIGNUP" | node -pe 'JSON.parse(require("fs").readFileSync(0,"utf8")).idToken')
UID_=$(echo "$SIGNUP" | node -pe 'JSON.parse(require("fs").readFileSync(0,"utf8")).localId')
echo "==> uid = ${UID_}"

# Firestore REST helpers (value format) ──────────────────────────────────────
now=$(node -e 'console.log(new Date().toISOString())')

profile_json=$(node -e '
  const now = process.argv[1], uid = process.argv[2];
  const f = (v) => typeof v === "string" ? {stringValue: v}
    : typeof v === "boolean" ? {booleanValue: v}
    : typeof v === "number" ? {integerValue: String(v)}
    : {nullValue: null};
  console.log(JSON.stringify({fields: {
    uid: f(uid), email: f("test@postgram.com"), username: f("testgram"),
    displayName: f("Postgram Test Account"),
    photoUrl: {nullValue: null}, coverUrl: {nullValue: null},
    bio: f("Official Postgram test account — used for automated testing."),
    location: f("Test Lab"), website: {nullValue: null},
    isVerified: f(false), isPrivate: f(false), isDeactivated: f(false),
    followersCount: f(0), followingCount: f(0), postsCount: f(0),
    createdAt: f(now),
  }}));
' "$now" "$UID_")

echo "==> Provisioning Firestore users/${UID_} ..."
code=$(curl -s -m 30 -o /tmp/pg_profile_resp.json -w "%{http_code}" -X PATCH \
  "${FS_BASE}/users/${UID_}?currentDocument.exists=false" \
  -H "Authorization: Bearer ${ID_TOKEN}" -H "Content-Type: application/json" \
  -d "$profile_json")
if [ "$code" = "200" ]; then echo "    ✔ Profile created.";
elif [ "$code" = "409" ]; then echo "    ℹ Profile already exists (skipped).";
else echo "    ✘ Profile create failed (HTTP ${code}):"; cat /tmp/pg_profile_resp.json; echo; fi

echo "==> Reserving username '${USERNAME}' ..."
code=$(curl -s -m 30 -o /tmp/pg_username_resp.json -w "%{http_code}" -X POST \
  "${FS_BASE}/usernames?documentId=${USERNAME}" \
  -H "Authorization: Bearer ${ID_TOKEN}" -H "Content-Type: application/json" \
  -d "{\"fields\":{\"uid\":{\"stringValue\":\"${UID_}\"}}}")
if [ "$code" = "200" ]; then echo "    ✔ Username reserved.";
elif [ "$code" = "409" ]; then echo "    ℹ Username already reserved (skipped).";
else echo "    ✘ Username reservation failed (HTTP ${code}):"; cat /tmp/pg_username_resp.json; echo; fi

echo
echo "✅ Done. Test account is ready:"
echo "   email:    ${EMAIL}"
echo "   password: ${PASSWORD}"
echo "   uid:      ${UID_}"
echo "   username: @${USERNAME}"
