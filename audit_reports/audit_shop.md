# Postgram — `shop` Feature Module Audit

Scope: `lib/features/shop/**`, `lib/core/network/app_router.dart`, `firestore.rules`, `lib/core/config/app_constants.dart`, navigation entry points.
Method: static source review only (READ-ONLY). No files were modified.
Date: 2026-12-22.

## A. Purpose

A self-contained commerce platform ("Postgram Shop") independent of the `users/{uid}` and `market` entities. A user may own multiple shops (`shop_models.dart:64`), each either `digital` or `physical` (`shop_models.dart:105-106`). It provides: shop creation/lifecycle, a 4-tier ranked discovery feed (Following / Nearby-geo / Categories / Trending), product catalog with variants + media, a local shopping cart + wishlist, a manual order-request workflow, reviews, promotions/coupons, multi-shop staff roles, analytics, and an activity log.

## B. Screens & Routes (all 7 registered)

Registered in `app_router.dart:919-953` (imports `app_router.dart:79-85`):

| Route path | Screen class | File |
|---|---|---|
| `/shops` | `ShopHomeScreen` | `app_router.dart:920-921` → `screens/shop_home_screen.dart:16` |
| `/shops/create` | `CreateShopScreen` | `app_router.dart:924-925` → `screens/create_shop_screen.dart:14` |
| `/shops/cart` | `ShopCartScreen` | `app_router.dart:928-929` → `screens/shop_cart_screen.dart:11` |
| `/shops/orders` | `ShopBuyerOrdersScreen` | `app_router.dart:932-933` → `screens/shop_buyer_orders_screen.dart:11` |
| `/shops/:shopId` | `ShopProfileScreen` | `app_router.dart:936-939` → `screens/shop_profile_screen.dart:33` |
| `/shops/:shopId/dashboard` | `ShopDashboardScreen` | `app_router.dart:942-945` → `screens/shop_dashboard_screen.dart:19` |
| `/shops/:shopId/products/:productId` | `ShopProductDetailScreen` | `app_router.dart:948-952` → `screens/shop_product_detail_screen.dart:17` |

No route is orphaned from the router; all 7 have live builders.

## C. Per-Screen Characterization

### C1. `create_shop` — `create_shop_screen.dart` (554 lines)
- Purpose: 5-step wizard (Type → Identity → Branding → Location/Policies → Contact) to create a shop.
- Backend: Firestore `shops`, `shop_handles`, `shop_staff`, `shop_activity_log` via `ShopRepository.createShop` (`shop_repository.dart:79-214`); logo/cover images → Cloudinary via `MediaStorageService.uploadImageBytes` (`shop_repository.dart:122-137`). Handle availability check `isHandleAvailable` (`shop_repository.dart:44-49`, screen `:88-104`).
- Data: REAL Firestore/Riverpod. No mock.
- States: inline error banner (`:174-183`), submit spinner (`:204-210`), success toast + `context.go('/shops/{id}')` (`:153-158`). No dedicated loading/empty (form screen).
- Status: **COMPLETE** (statically verified).

### C2. `shop_buyer_orders` — `shop_buyer_orders_screen.dart` (218 lines)
- Purpose: buyer's order history, cancel, chat seller, visit shop.
- Backend: `myShopOrdersProvider` → `ShopOrderRepository.streamBuyerOrders` on `shop_orders` (`shop_order_repository.dart:42-51`); cancel via `updateOrderStatus` (`:173-214`); seller chat via messaging `chatRepository` (`:188-199`).
- Data: REAL.
- States: skeleton loading (`:22-31`), error + Retry (`:32-45`), empty + CTA (`:46-74`).
- Status: **COMPLETE**.

### C3. `shop_cart` — `shop_cart_screen.dart` (358 lines)
- Purpose: review cart, apply coupon, place orders.
- Backend: cart state is **local** `SharedPreferences` (`shop_commerce_providers.dart:37-156`, key `postgram_shop_cart_v1`), rehydrated from Firestore products (`:110-118`). Coupon validated against `shop_promotions` (`shop_order_repository.dart:140-160`). Checkout loops `placeOrder` per item → `shop_orders` + `notifications` (`:53-135`).
- Data: REAL (products/orders) + LOCAL persistence for cart.
- States: empty cart CTA (`:128-155`), checkout spinner (`:338-345`), coupon/checkout error toasts (`:60-63`, `:101-103`).
- Status: **COMPLETE** (note: no payment step — see H).

### C4. `shop_dashboard` — `shop_dashboard_screen.dart` (1662 lines)
- Purpose: owner control, 7 tabs: Overview, Products, Categories, Orders, Promotions, Staff, Settings.
- Backend: `shop_products`, `shop_categories`, `shop_posts`, `shop_orders`, `shop_promotions`, `shop_staff`, `shop_analytics/daily`, `shop_activity_log`, `shops`. Media via Cloudinary. QR via `qr_flutter` (`:1285`), share via `share_plus` (`:1298`).
- Data: REAL.
- States: top-level `shopAsync.when` loading/error/not-found (`:48-67`); per-tab `when`/`valueOrNull` with loading, error, empty ("No products yet." `:409`, "No custom categories yet." `:1039`, "No shop orders yet." `:1094`, "No activity recorded yet." `:287`).
- Status: **COMPLETE**.

### C5. `shop_home` — `shop_home_screen.dart` (740 lines)
- Purpose: discovery feed with tabs, search, category/radius filters, grid/list toggle, wishlist/cart entry.
- Backend: `ShopFeedRepository.fetchRankedFeed` (`shop_feed_repository.dart:100-324`) reads `shops`, `shop_products`, `shop_followers`, `shop_blocks`, `follows`. Cursor pagination + dedup + geo scoring.
- Data: REAL.
- States: skeleton (`:409-419`), error + Retry (`:421-451`), empty with create CTA (`:452-489`), load-more shimmer (`:588-596`), `RefreshIndicator` (`:491`).
- Status: **COMPLETE**.

### C6. `shop_product_detail` — `shop_product_detail_screen.dart` (654 lines)
- Purpose: product page: gallery, video, variants, qty, add-to-cart, order request, message seller, wishlist, share, report, owner→dashboard.
- Backend: `shopProductDetailProvider` on `shop_products` (`shop_providers.dart:81-85`), view counter `recordProductView` (`shop_product_repository.dart:328-336`), orders via `placeOrder`, chat via messaging.
- Data: REAL. Video player uses Cloudinary optimized URL (`:456`, `:1324`).
- States: loading skeleton (`:124-131`), error (`:132-135`), "Product not found" (`:137-141`), out-of-stock/low-stock (`:288-301`).
- Status: **COMPLETE**.

### C7. `shop_profile` — `shop_profile_screen.dart` (1812 lines)
- Purpose: public storefront: banner, stats, follow, message, QR/share, report/block, 5 tabs (Products, Posts, Videos, Reviews, About).
- Backend: `shops`, `shop_products`, `shop_posts`, `shop_reviews`, `shop_categories`; follow/block via `ShopRepository`; reviews via `ShopOrderRepository.addReview` (`shop_order_repository.dart:228-262`); social links launched via `url_launcher` (`:1698-1716`).
- Data: REAL.
- States: skeleton header (`:274-293`), error + Retry (`:294-311`), "shop no longer exists" (`:313-318`), closed/suspended banner (`:434-450`), per-tab loading/error/empty (`:899-901`, `:1129-1155`, `:1542-1555`, `:1613-1619`, `:1779-1797`).
- Status: **COMPLETE**.

## D. Data Model

`shop_models.dart` defines typed Firestore models with defensive `fromFirestore` parsers: `Shop`, `ShopCategory`, `ProductVariant`, `ShopProduct`, `ShopStaffMember`, `ShopReview`, `ShopPromotion`, `ShopPost`, `ShopOrder`(+history), `ShopActivityEntry`, `ShopDailyAnalytics`, plus `ShopRankingConfig` and global category list (`shop_models.dart:4-16`). Cart/Wishlist models live in `shop_commerce_providers.dart` (`CartItem` `:9-29`).

Firestore collections used (hardcoded in repositories, NOT centralized):
`shops`, `shop_handles`, `shop_followers`, `shop_staff`, `shop_blocks`, `shop_categories`, `shop_products`, `shop_posts`, `shop_orders`, `shop_reviews`, `shop_promotions`, `shop_analytics/{shopId}/daily`, `shop_activity_log`, plus shared `reports` and `notifications`.

## E. Security / Firestore Rules

`firestore.rules:3360-3577` defines a full, non-trivial shop rule set with helper functions `isShopOwner` / `hasShopStaffRole` / `isShopManager` / `isShopEditor` (`:3363-3381`). Collections are **protected, not open**:
- `shops`: read = any authenticated (`:3384`); create requires `ownerUid==auth` + field validation (`:3386-3395`); update owner/manager gated + counter-only diff allowance (`:3397-3408`); delete owner only (`:3410-3411`).
- `shop_products`: read = published OR editor (`:3436-3439`); create/update editor-gated with price/stock/status validation (`:3441-3463`); delete manager (`:3465-3466`).
- `shop_orders`: read = buyer/seller/manager (`:3520-3524`); create buyer-only, cannot self-order, status must be `requested` (`:3526-3535`); update restricted to specific transitions (`:3537-3549`); delete `false` (`:3551`).
- `shop_staff` owner-gated (`:3479-3488`); `shop_promotions` manager-gated (`:3502-3508`); `shop_reviews` author-gated (`:3490-3500`); `shop_blocks` blocker-gated (`:3568-3577`).

Security observations (not defects, but worth noting):
- Broad reads: `shops`, `shop_handles`, `shop_categories`, `shop_followers`, `shop_reviews`, `shop_promotions`, `shop_posts` are readable by **any authenticated user** (not owner-scoped) — acceptable for a public storefront but means no per-shop privacy.
- Counter write holes: any authenticated user can bump `shops.viewCount/clickCount/ratingAvg/ratingCount` (`:3405-3407`) and `shop_products.viewCount/clickCount/orderCount` (`:3460-3462`) via the `hasOnly` diff clause — enables rating/metric gaming from the client.
- `shop_analytics/{shopId}/daily` create/update is `if isAuthenticated()` (`:3556`) — any signed-in user can write another shop's analytics rollup.
- Client-side order transitions (`shop_order_repository.dart:165-171`) mirror the rules; rules are the actual enforcement point.

## F. Real-time

Reads use Firestore `.snapshots()` wrapped in `StreamProvider.autoDispose` (`shop_providers.dart:55-131`) — product lists, orders, reviews, staff, analytics, activity, follow state all stream live. `placeOrder`/`updateOrderStatus` push `notifications` docs (`shop_order_repository.dart:112-128`, `:196-210`). Cart/wishlist are NOT real-time (local prefs).

## G. Flows

- Discovery: `shop_home` → ranked feed → shop profile / product detail.
- Buy: product detail / home → cart → checkout → `shop_orders` (status `requested`) → seller accepts/declines/completes in dashboard Orders tab → buyer sees updates in `shop_buyer_orders`.
- Sell: create shop → dashboard → add products/categories/promotions/staff → manage incoming orders.
- Identity: `showMultiShopSwitcher` (`shop_widgets.dart:438-558`) toggles `activeShopIdProvider` between Personal and owned shops.

## H. Backend Dependencies Summary

- Firestore: 14 collections (see D).
- Cloudinary: all image/video uploads via `MediaStorageService` (`lib/core/services/storage/media_storage_service.dart`, provider enum `cloudinary` `:10`).
- Cloud Functions: **none shop-specific** — `functions/index.js` only mentions "shop" in a comment (`functions/index.js:588`). Orders, coupons, stock, and analytics are all **client-driven**; there is no server-side transaction, no inventory reservation, no payment/charge.
- REST: none.

## I. Limitations / Gaps

- **No payment gateway**: "orders" are manual request records; `totalUsd` is informational. Checkout does not charge anything (`shop_cart_screen.dart:69-107`, `shop_order_repository.dart:53-135`).
- **No stock decrement on order**: `placeOrder` increments `orderCount` but never reduces `product.stock` (`shop_order_repository.dart:104-106`); overselling is possible.
- **Cart is device-local** (SharedPreferences), not synced across devices or tied to an account (`shop_commerce_providers.dart:43-99`).
- **No Firestore composite indexes declared** for the `where + orderBy` queries (e.g. `shop_products` `shopId== + status== + createdAt` order, `shop_orders` `buyerUid== + createdAt`, `shops` `ownerUid== + createdAt`) — these will fail at runtime unless indexes exist in the target project. NEEDS-INFRASTRUCTURE.
- `app_constants.dart` contains **no shop collection names** (grep returned only unrelated TURN_URL comments at `:22`, `:33`); collection strings are hardcoded across repositories — a maintainability/consistency risk.
- Nearby ranking depends on user-supplied manual coordinates only; there is no device GPS permission flow in the module (location entered by hand, `shop_home_screen.dart:131-206`).

## J. Verification Evidence & Status

| Item | Label | Evidence |
|---|---|---|
| 7 routes registered | STATICALLY VERIFIED | `app_router.dart:919-953` |
| All screens use real Firestore/Riverpod | STATICALLY VERIFIED | `shop_providers.dart`, repositories; no mock/TODO/demo/fake strings found in `lib/features/shop` |
| Firestore rules protect shop collections | STATICALLY VERIFIED | `firestore.rules:3360-3577` |
| Cloudinary media backend | STATICALLY VERIFIED | `media_storage_service.dart:10,43-78` |
| No shop Cloud Functions / no payment | STATICALLY VERIFIED | `functions/index.js:588` (comment only); `shop_cart_screen.dart:69-107` |
| Shop reachable from nav (not orphaned) | STATICALLY VERIFIED | bottom-nav `responsive_shell.dart:57,104,551`; profile link `profile_screen.dart:265` |
| Composite-index queries run | NEEDS-INFRASTRUCTURE | index defs not in repo; runtime Firestore needed |
| End-to-end order/review/feed behavior | NEEDS-RUNTIME-TEST | requires live Firebase project |
| Rating/counter abuse via open diff rules | NEEDS-RUNTIME-TEST | `firestore.rules:3405-3407,3460-3462` |

**Overall module status: COMPLETE (implementation) / STATICALLY VERIFIED.** The shop module is fully implemented against real Firestore + Cloudinary with complete loading/error/empty handling on all 7 screens and a comprehensive rules file. It is **not** production-hardened: no payments, no atomic stock control, device-local cart, hardcoded collection names, and unverified Firestore indexes — so it should be treated as feature-complete but UNVERIFIED at runtime until tested against a live Firebase project with the required composite indexes deployed.
