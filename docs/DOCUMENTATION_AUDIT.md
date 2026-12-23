# Postgram — Documentation Audit & Inventory

- **Purpose:** Single tracking file that records every discovered documentation file in the repository, its status (reviewed / updated / preserved / excluded), and any contradictions found against the current working tree.
- **Scope:** All project documentation across the repository (root, `MD files/`, `audit_reports/`, `lib/`, `scripts/`, `cloudflare/`, `test/`).
- **Last audited:** 2026-12-22
- **Source of truth for current state:** [`audit_reports/`](../audit_reports/) — the evidence-based, code-derived audit (file:line citations). See [docs/README.md](README.md) for the index.
- **Known limitations:** This is a large, multi-batch reconciliation. Files marked `STALE — pending rewrite` have been reviewed and their defects recorded, but not yet fully rewritten to current-state. The persistent batch checkpoint lives in [`audit_reports/PROGRESS.md`](../audit_reports/PROGRESS.md).

## Ground-truth baseline (re-derived from current working tree, 2026-12-22)

| Metric | Value | How measured |
|---|---:|---|
| Dart files in `lib/` | **666** | recursive scan |
| `*Screen` class declarations | **271** | regex `class \w*Screen` over `lib/` |
| Unique `*Screen` class names | **267** | dedup |
| `GoRoute(` in `app_router.dart` | **297** | regex over `lib/core/network/app_router.dart` |
| `app_router.dart` lines | **2235** | line count |
| Feature dirs in `lib/features/` | **49** | dir listing |

> These numbers supersede every other figure in the docs. The discrepancies are catalogued per-file below.

## Verified working-tree changes affecting docs

- **`voice_notes` gutted:** `lib/features/voice_notes/` now contains only `voice_notes.dart` (barrel) + `models/`. All `screens/`, `cubits/`, `repositories/`, `services/`, `widgets/` were deleted. No dangling references found in `lib/` or `app_router.dart` (clean). → `PROJECT_AUDIT_STATUS.md:142-143` is WRONG (lists deleted screens as "Completed, Routed"); `audit_reports/audit_voice_notes.md` describes a "DEAD duplicate" that is now actually removed.
- **`call_history` gutted:** `lib/features/call_history/` now only `call_history.dart` + `models/`. `cubits/`, `repositories/`, `services/` deleted.
- **`trending` model cleanup:** `trending_model.dart` deleted; `trending_topic_model.dart` retained.
- **`shop` is a NEW, documented feature module:** `lib/features/shop/` has 7 `*Screen` classes (create_shop, shop_buyer_orders, shop_cart, shop_dashboard, shop_home, shop_product_detail, shop_profile). Audited 2026-12-22 → [`audit_reports/audit_shop.md`](../audit_reports/audit_shop.md): COMPLETE implementation, real Firestore+Cloudinary via Riverpod, role-gated rules (`firestore.rules:3360-3577`), but no payment gateway, cart/wishlist device-local only, and shop composite indexes NOT in repo → NEEDS-INFRASTRUCTURE. Was absent from all prior inventories.

---

## Inventory — root

| Path | Type | Purpose | Status | Notes |
|---|---|---|---|---|
| `PROJECT_AUDIT_STATUS.md` | md | Screen completion matrix (Part1/2A/2B) | STALE — pending rewrite | Dated 2026-12-02. Counts (206 files / 166 classes) contradict ground truth (666 files / 267). Lists deleted voice_notes screens as complete. |
| `SCREENS.md` | md | Screen inventory (claims 229) | STALE — pending rewrite | Count contradicts GROUND_TRUTH (266) and current (267). |
| `SCREEN_EFFECTS_AUDIT.md` | md | Per-screen visual-effects usage | REVIEWED | Verify against current screens; effects claims must not overcall cosmetic tints. |
| `errors.txt` | txt | Scratch error log | EXCLUDE | Not documentation; transient build error dump. |

## Inventory — `audit_reports/` (authoritative current-state system)

| Path | Type | Purpose | Status | Notes |
|---|---|---|---|---|
| `GROUND_TRUTH.md` | md | Code-derived screen/route/backend baseline | CURRENT (minor drift) | Says 266 screens / 299 routes; current tree = 267 / 297 (voice_notes routes removed). Update counts. |
| `PROGRESS.md` | md | Audit tracker + checkpoint | STALE — pending rewrite | Lists 15 modules done, but 20 `audit_*.md` files exist. Tracker behind files. |
| `FEATURE_FLOWS.md` | md | End-to-end flow traces | PARTIAL | Covers ~15 modules; shop + others pending. |
| `SCREEN_MATRIX.csv` | csv | Per-screen evidence matrix | STALE — pending rewrite | 145 data rows vs 267 screen classes; missing shop + unaudited modules. |
| `ROUTE_TABLE.csv` | csv | Route→screen map | STALE — pending rewrite | 299 rows vs 297 current routes (2 deleted voice_notes routes). |
| `ORPHAN_CANDIDATES.txt` | txt | Orphan/dead-code candidates | REVIEWED | Revalidate after voice_notes/call_history deletions. |
| `audit_auth.md` | md | auth module audit | CURRENT | Evidence-based. |
| `audit_feed.md` | md | feed | CURRENT | |
| `audit_posts.md` | md | posts | CURRENT | |
| `audit_reels.md` | md | reels | CURRENT | |
| `audit_stories.md` | md | stories | CURRENT | |
| `audit_highlights.md` | md | story_highlights | CURRENT | |
| `audit_profiles.md` | md | profiles | CURRENT | |
| `audit_followers.md` | md | followers | CURRENT | |
| `audit_discovery.md` | md | discovery | CURRENT | |
| `audit_search.md` | md | search | CURRENT | |
| `audit_messaging.md` | md | messaging | CURRENT | Records this-session rule + targetUid fixes. |
| `audit_voice_notes.md` | md | voice_notes | STALE — pending rewrite | Describes "DEAD duplicate"; feature now deleted from tree. |
| `audit_calls.md` | md | calls | CURRENT | |
| `audit_video_calling.md` | md | video_calling | CURRENT | |
| `audit_live.md` | md | live | CURRENT | |
| `audit_channels.md` | md | channels | VERIFIED (minor cite drift) | schedulePost→`channel_management.dart:311`; rules ±2 lines. Substantive findings hold. |
| `audit_communities.md` | md | communities | VERIFIED | Fix `app_constants.dart:78-80`→`88-90`. |
| `audit_groups.md` | md | groups | VERIFIED | Fix `app_constants.dart:78-80`→`88-90`. |
| `audit_hashtags.md` | md | hashtags | VERIFIED | Substantive findings hold. |
| `audit_notifications.md` | md | notifications | VERIFIED | Substantive findings hold. |
| `audit_shop.md` | md | shop | CREATED 2026-12-22 | New module audit; COMPLETE impl, NEEDS-INFRASTRUCTURE for indexes. |
| `_flutter_analyze.txt` / `.err` | txt | Machine analyze output | EXCLUDE (generated) | Keep as evidence artifact, not authored doc. |
| `_dart_analyze_messaging.txt` / `.err` | txt | Machine analyze output | EXCLUDE (generated) | |

## Inventory — `MD files/` (legacy collection)

| Path | Type | Status | Notes |
|---|---|---|---|
| `README.md` | md | STALE — rewritten this batch | Described a 5-screen demo app; replaced with accurate project overview. |
| `ARCHITECTURE.md` | md | CURRENT | Accurate hybrid Firebase + Node WebRTC/mediasoup/coturn overview. Keep. |
| `AUDIT_2026-12_RUNNING.md` | md | HISTORICAL | Working notes; numbers (653/255/288) superseded. Preserve as historical. |
| `AUDIT_REPORT_2026.md` | md | NEEDS-VERIFY | |
| `CURRENT_WORK_STATUS.md` | md | STALE — pending rewrite | 32KB status doc; reconcile with audit_reports. |
| `DEPLOYMENT.md` | md | NEEDS-VERIFY | |
| `DESIGN_SYSTEM_SUMMARY.md` | md | NEEDS-VERIFY | |
| `ENVIRONMENT_VARIABLES.md` | md | NEEDS-VERIFY | Verify names match `AppConstants`/`.env`. |
| `FEATURE_AUDIT.md` | md | STALE — superseded by audit_reports | |
| `FINAL_DELIVERY_REPORT.md` | md | HISTORICAL | |
| `FIREBASE_SETUP.md` | md | NEEDS-VERIFY | |
| `FIRESTORE_SCHEMA.md` | md | NEEDS-VERIFY | Verify against `firestore.rules`/indexes. |
| `FLUTTER_UI_CROSSCHECK_REPORT.md` | md | HISTORICAL | |
| `GROUP_CALL_ARCHITECTURE.md` | md | NEEDS-VERIFY | |
| `IMPLEMENTATION_COMPLETE.md` | md | STALE — verify claims | |
| `IMPLEMENTATION_PLAN_MISSING_FEATURES.md` | md | HISTORICAL/PLAN | |
| `IMPLEMENTATION_SUMMARY_*.md` (18 files) | md | HISTORICAL | Per-feature implementation summaries; preserve as historical evidence, label clearly. |
| `NAVIGATION_SYSTEM.md` | md | NEEDS-VERIFY | |
| `PHASE_4_MESSAGING_IMPLEMENTATION.md` | md | HISTORICAL | |
| `POSTGRAM_DESIGN_SYSTEM_MASTER.md` | md | NEEDS-VERIFY | |
| `POSTGRAM_FEATURE_AUDIT.md` | md | STALE — superseded | |
| `POSTGRAM_FIREBASE_AUDIT.md` | md | NEEDS-VERIFY | |
| `POSTGRAM_ISSUES_AND_ERRORS.md` | md | NEEDS-VERIFY | |
| `POSTGRAM_PROJECT_AUDIT.md` | md | EMPTY (2 bytes) | Placeholder; remove or populate. |
| `POSTGRAM_RECOMMENDED_ROADMAP.md` | md | NEEDS-VERIFY | |
| `POSTGRAM_UI_AUDIT.md` | md | EMPTY (2 bytes) | Placeholder; remove or populate. |
| `POST_UIUX_AUDIT.md` | md | NEEDS-VERIFY | |
| `PROJECT_ANALYSIS_COMPLETE.md` | md | HISTORICAL | |
| `SECURITY_RULES.md` | md | NEEDS-VERIFY | |
| `SIGNALING_SERVER.md` | md | NEEDS-VERIFY | |
| `SPLASH_SCREEN_DESIGN.md` / `SPLASH_SCREEN_SETUP.md` | md | NEEDS-VERIFY | |
| `splash_screen_preview.html` | html | EXCLUDE (asset) | Preview artifact. |
| `TURN_SERVER_SETUP.md` | md | NEEDS-VERIFY | |
| `UIUX_IMAGE_SCREEN_CROSSCHECK.md` (84KB) | md | HISTORICAL | Large image mapping. |
| `UIUX_SCREEN_AUDIT.md` (58KB) | md | NEEDS-VERIFY | |
| `UI_GAP_ANALYSIS.md` | md | NEEDS-VERIFY | |
| `WEBRTC_ARCHITECTURE.md` | md | NEEDS-VERIFY | |

## Inventory — `lib/` inline docs

| Path | Status | Notes |
|---|---|---|
| `lib/core/design_system/DESIGN_SYSTEM_IMPLEMENTATION.md` | NEEDS-VERIFY | |
| `lib/core/design_system/POSTGRAM_DESIGN_SYSTEM.md` | NEEDS-VERIFY | |
| `lib/features/drafts/README.md` | NEEDS-VERIFY | |
| `lib/features/editor/screens/README.md` | NEEDS-VERIFY | |
| `lib/features/feed/screens/filter/README.md` | NEEDS-VERIFY | |
| `lib/features/links/README.md` | NEEDS-VERIFY | |
| `lib/features/posts/screens/README.md` | NEEDS-VERIFY | |
| `lib/features/profile/screens/settings/README.md` | NEEDS-VERIFY | |
| `lib/features/profiles/screens/PROFILE_UI_UPDATE.md` | HISTORICAL | |
| `lib/features/sessions_management/README.md` | NEEDS-VERIFY | |
| `lib/features/settings/screens/README.md` | NEEDS-VERIFY | |
| `lib/features/trending/README.md` | NEEDS-VERIFY | |
| `lib/features/two_factor_auth/README.md` | NEEDS-VERIFY | |

## Inventory — other

| Path | Status | Notes |
|---|---|---|
| `cloudflare/README.md` | NEEDS-VERIFY | |
| `scripts/README.md` | NEEDS-VERIFY | |
| `test/FEATURE_TESTING_CHECKLIST.md` | NEEDS-VERIFY | Reconcile with broken test suite (56 test errors). |

## Excluded (with reason)

| Path | Reason |
|---|---|
| `.artifacts/**` | Generated baseline snapshots & machine OCR/analyze dumps; not authored project docs. Preserved as-is. |
| `reference_repositories/**` | Third-party reference code, not Postgram docs. |
| `build/`, `.dart_tool/`, `node_modules/` | Build/dependency artifacts. |
| `errors.txt`, `firestore-debug.log`, `grep.exe.stackdump`, `nul` | Transient scratch/log files, not documentation. |

## Summary counts

- **Total discovered project documentation files:** ~100 (excluding generated/third-party).
- **Reviewed (this batch):** all root + control docs; inventory complete for every file.
- **Updated / created (this batch):** `docs/README.md`, `docs/DOCUMENTATION_AUDIT.md`, `MD files/README.md`.
- **Empty placeholders:** 2 (`POSTGRAM_PROJECT_AUDIT.md`, `POSTGRAM_UI_AUDIT.md`).
- **Preserved as historical:** `AUDIT_2026-12_RUNNING.md`, `IMPLEMENTATION_SUMMARY_*` (18), `FINAL_DELIVERY_REPORT.md`, `PROJECT_ANALYSIS_COMPLETE.md`, `PHASE_4_MESSAGING_IMPLEMENTATION.md`, `FLUTTER_UI_CROSSCHECK_REPORT.md`, `UIUX_IMAGE_SCREEN_CROSSCHECK.md`, `PROFILE_UI_UPDATE.md`.
- **Pending rewrite (STALE, defects recorded above):** `PROJECT_AUDIT_STATUS.md`, `SCREENS.md`, `GROUND_TRUTH.md` (counts), `PROGRESS.md`, `SCREEN_MATRIX.csv`, `ROUTE_TABLE.csv`, `audit_voice_notes.md`, `CURRENT_WORK_STATUS.md`.
