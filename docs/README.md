# Postgram — Documentation Index

- **Purpose:** Central entry point for all Postgram documentation. Links to the authoritative source for each topic; avoids duplicating facts across files.
- **Scope:** Navigation only. Each linked file owns its own content.
- **Last audited:** 2026-12-22
- **Source-of-truth rule:** For *current implementation state*, trust the evidence-based [`audit_reports/`](../audit_reports/) system (file:line citations). The `MD files/` collection is largely historical; where it disagrees with `audit_reports/` or the code, the code wins.

## Read me first

| Need | Go to |
|---|---|
| What is Postgram / stack / setup | [`MD files/README.md`](../MD%20files/README.md) |
| System architecture | [`MD files/ARCHITECTURE.md`](../MD%20files/ARCHITECTURE.md) |
| Verified current state (screens, routes, backend) | [`audit_reports/GROUND_TRUTH.md`](../audit_reports/GROUND_TRUTH.md) |
| Per-feature implementation status | [`audit_reports/audit_*.md`](../audit_reports/) |
| End-to-end feature flows | [`audit_reports/FEATURE_FLOWS.md`](../audit_reports/FEATURE_FLOWS.md) |
| Screen-by-screen evidence | [`audit_reports/SCREEN_MATRIX.csv`](../audit_reports/SCREEN_MATRIX.csv) |
| Route → screen map | [`audit_reports/ROUTE_TABLE.csv`](../audit_reports/ROUTE_TABLE.csv) |
| Audit progress / next steps | [`audit_reports/PROGRESS.md`](../audit_reports/PROGRESS.md) |
| Documentation inventory & reconciliation status | [`docs/DOCUMENTATION_AUDIT.md`](DOCUMENTATION_AUDIT.md) |

## Categories

### Project & architecture
- [`MD files/README.md`](../MD%20files/README.md) — project overview, stack, setup.
- [`MD files/ARCHITECTURE.md`](../MD%20files/ARCHITECTURE.md) — hybrid Firebase + Node WebRTC/mediasoup/coturn.
- [`MD files/NAVIGATION_SYSTEM.md`](../MD%20files/NAVIGATION_SYSTEM.md) — routing.
- [`MD files/WEBRTC_ARCHITECTURE.md`](../MD%20files/WEBRTC_ARCHITECTURE.md), [`GROUP_CALL_ARCHITECTURE.md`](../MD%20files/GROUP_CALL_ARCHITECTURE.md), [`SIGNALING_SERVER.md`](../MD%20files/SIGNALING_SERVER.md), [`TURN_SERVER_SETUP.md`](../MD%20files/TURN_SERVER_SETUP.md) — real-time comms.

### Backend / Firebase / data
- [`MD files/FIRESTORE_SCHEMA.md`](../MD%20files/FIRESTORE_SCHEMA.md), [`FIREBASE_SETUP.md`](../MD%20files/FIREBASE_SETUP.md), [`SECURITY_RULES.md`](../MD%20files/SECURITY_RULES.md).
- [`MD files/POSTGRAM_FIREBASE_AUDIT.md`](../MD%20files/POSTGRAM_FIREBASE_AUDIT.md).
- Source of truth: `firestore.rules`, `firestore.indexes.json`, `functions/`, `backend/`, `server/`.

### Feature audits (authoritative, current)
- [`audit_reports/`](../audit_reports/) — `audit_auth`, `audit_feed`, `audit_posts`, `audit_reels`, `audit_stories`, `audit_highlights`, `audit_profiles`, `audit_followers`, `audit_discovery`, `audit_search`, `audit_messaging`, `audit_calls`, `audit_video_calling`, `audit_live`, `audit_channels`, `audit_communities`, `audit_groups`, `audit_hashtags`, `audit_notifications`, `audit_voice_notes`.

### Design system & UI
- [`lib/core/design_system/POSTGRAM_DESIGN_SYSTEM.md`](../lib/core/design_system/POSTGRAM_DESIGN_SYSTEM.md), [`DESIGN_SYSTEM_IMPLEMENTATION.md`](../lib/core/design_system/DESIGN_SYSTEM_IMPLEMENTATION.md).
- [`MD files/POSTGRAM_DESIGN_SYSTEM_MASTER.md`](../MD%20files/POSTGRAM_DESIGN_SYSTEM_MASTER.md), `DESIGN_SYSTEM_SUMMARY.md`.
- [`SCREEN_EFFECTS_AUDIT.md`](../SCREEN_EFFECTS_AUDIT.md).

### Security
- [`MD files/SECURITY_RULES.md`](../MD%20files/SECURITY_RULES.md), [`POSTGRAM_FIREBASE_AUDIT.md`](../MD%20files/POSTGRAM_FIREBASE_AUDIT.md).
- Per-module rule findings inside each `audit_reports/audit_*.md`.

### Development & deployment
- [`MD files/ENVIRONMENT_VARIABLES.md`](../MD%20files/ENVIRONMENT_VARIABLES.md), [`DEPLOYMENT.md`](../MD%20files/DEPLOYMENT.md), [`FIREBASE_SETUP.md`](../MD%20files/FIREBASE_SETUP.md).
- [`scripts/README.md`](../scripts/README.md), [`cloudflare/README.md`](../cloudflare/README.md).

### Testing
- [`test/FEATURE_TESTING_CHECKLIST.md`](../test/FEATURE_TESTING_CHECKLIST.md).
- Verification labels used across docs: STATICALLY VERIFIED / UNIT TEST VERIFIED / WIDGET TEST VERIFIED / EMULATOR VERIFIED / INTEGRATION TEST VERIFIED / DEVICE VERIFIED / NEEDS-RUNTIME-TEST / NEEDS-INFRASTRUCTURE / NOT IMPLEMENTED / BLOCKED.

### Project tracking
- [`audit_reports/PROGRESS.md`](../audit_reports/PROGRESS.md) — live audit checkpoint.
- [`MD files/CURRENT_WORK_STATUS.md`](../MD%20files/CURRENT_WORK_STATUS.md) — legacy status (pending reconciliation).
- [`MD files/POSTGRAM_RECOMMENDED_ROADMAP.md`](../MD%20files/POSTGRAM_RECOMMENDED_ROADMAP.md).

### Historical (preserved, not current-state)
- `MD files/IMPLEMENTATION_SUMMARY_*.md` (18 per-feature summaries), `AUDIT_2026-12_RUNNING.md`, `FINAL_DELIVERY_REPORT.md`, `PROJECT_ANALYSIS_COMPLETE.md`, `FLUTTER_UI_CROSSCHECK_REPORT.md`, `UIUX_IMAGE_SCREEN_CROSSCHECK.md`, `PHASE_4_MESSAGING_IMPLEMENTATION.md`, `PROJECT_ANALYSIS_COMPLETE.md`.

## Known contradictions (being reconciled)

1. **Screen/route counts disagree** across `PROJECT_AUDIT_STATUS.md` (206/166), `SCREENS.md` (229), `AUDIT_2026-12_RUNNING.md` (255/288), `GROUND_TRUTH.md` (266/299). Authoritative current value: **267 unique `*Screen` classes / 297 routes** (2026-12-22 working tree).
2. **`voice_notes` and `call_history`** were gutted in the working tree; several docs still describe their screens as present/complete.
3. **`shop` module** (7 screens) is undocumented in every existing inventory.
4. **`PROGRESS.md`** tracker lists 15 modules done, but 20 `audit_*.md` files exist.
5. **`storage.rules` is absent** from the repo root and `firebase.json` has no `storage` section (security gap — see GROUND_TRUTH).

See [`docs/DOCUMENTATION_AUDIT.md`](DOCUMENTATION_AUDIT.md) for the full per-file reconciliation status.
