```dart
// =============================================================================
// PHASE 1 — DART CLIENT DIFF (DESIGN ONLY; not applied to repo)
// Files: lib/core/config/app_constants.dart
//        lib/features/live/repositories/live_stream_repository.dart
//        lib/features/live/screens/live_stream_viewer_screen.dart
// Grounding: repository :1-14,46-54,179-209,486-500,626-646;
//            viewer screen :100,103-127,145-166,189-216,326-334,463-484,717-728;
//            app_constants :8-10,24-26.
// =============================================================================
```

## 1. `app_constants.dart` — additions

```dart
  // existing :8-10  defaultSignalingUrl ...

  /// Phase 1 rollback switch: route live join/leave/gift/heartbeat to the Node
  /// server endpoints instead of Cloud Functions. Default OFF (CF branch kept).
  static const bool useLiveServerEndpoints = bool.fromEnvironment(
      'USE_LIVE_SERVER_ENDPOINTS', defaultValue: false);

  /// http(s) base for the live endpoints, derived from the ws(s) signaling URL
  /// using the SAME rewrite already proven in sendLiveGoLivePush (:187-190).
  static String get liveApiBaseUrl {
    final raw = defaultSignalingUrl.trim();
    if (raw.isEmpty) return '';
    return raw
        .replaceFirst('wss://', 'https://')
        .replaceFirst('ws://', 'http://')
        .replaceAll(RegExp(r'/+$'), '');
  }
```

## 2. `live_stream_repository.dart`

`dart:async`, `dart:convert`, `http`, `FirebaseAuth`, `AppConstants`, `_uuid` already present (`:1-14,54`) — no new deps.

### 2a. New exception (top-level, after `LiveViewer` ~`:34`)

```dart
/// Mirrors the old FirebaseFunctionsException surface so UI error handling is
/// unchanged. toString() returns the server message so the existing
/// 'Gift could not be sent: $error' snackbar (:725) stays readable.
class LiveApiException implements Exception {
  final String code;
  final String message;
  const LiveApiException(this.code, this.message);
  @override
  String toString() => message;
}
```

### 2b. New helper (inside class, near `sendLiveGoLivePush` ~`:209`)

```dart
  /// POST to the live server; decodes JSON or throws [LiveApiException] whose
  /// `code` mirrors the Functions error code the UI already handles.
  Future<Map<String, dynamic>> _livePost(
    String path,
    Map<String, dynamic> body,
  ) async {
    final base = AppConstants.liveApiBaseUrl;
    if (base.isEmpty) {
      throw const LiveApiException('unavailable', 'Live server is not configured.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const LiveApiException('unauthenticated', 'Sign in first.');
    }
    final token = await user.getIdToken();
    final response = await http
        .post(
          Uri.parse('$base/api/live/$path'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : (jsonDecode(response.body) as Map).cast<String, dynamic>();
    if (response.statusCode >= 400) {
      final err = decoded['error'];
      final code = err is Map ? '${err['code'] ?? 'internal'}' : 'internal';
      final message = err is Map
          ? '${err['message'] ?? 'Live request failed.'}'
          : 'Live request failed.';
      throw LiveApiException(code, message);
    }
    return decoded;
  }
```

### 2c. `joinStream` (:486-491)

```dart
  Future<void> joinStream(String streamId) async {
    if (streamId.isEmpty) return;
    if (AppConstants.useLiveServerEndpoints) {
      await _livePost('join', {'streamId': streamId});
      return;
    }
    await _functions.httpsCallable('joinLiveStream').call<Map<String, dynamic>>({
      'streamId': streamId,
    });
  }
```

### 2d. `leaveStream` (:495-500)

```dart
  Future<void> leaveStream(String streamId) async {
    if (streamId.isEmpty) return;
    if (AppConstants.useLiveServerEndpoints) {
      await _livePost('leave', {'streamId': streamId});
      return;
    }
    await _functions.httpsCallable('leaveLiveStream').call<Map<String, dynamic>>({
      'streamId': streamId,
    });
  }
```

### 2e. NEW `heartbeatLive` (after `leaveStream`)

```dart
  /// Refreshes the viewer's lastSeenAt so the 5-min stale reaper (cleanup.ts)
  /// never drops an actively-watching viewer. Best-effort at the call site.
  Future<void> heartbeatLive(String streamId) async {
    if (streamId.isEmpty) return;
    if (AppConstants.useLiveServerEndpoints) {
      await _livePost('heartbeat', {'streamId': streamId});
      return;
    }
    await _functions.httpsCallable('heartbeatLiveViewer').call<Map<String, dynamic>>({
      'streamId': streamId,
    });
  }
```

### 2f. `sendGift` (:626-646) — stays awaited, same return map

```dart
  Future<Map<String, dynamic>> sendGift({
    required String streamId,
    required String giftId,
    String? idempotencyKey,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in to send a live gift.');
    }
    final key = (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey.trim()
        : _uuid.v4();
    if (AppConstants.useLiveServerEndpoints) {
      return await _livePost('gift', {
        'streamId': streamId,
        'giftId': giftId,
        'idempotencyKey': key,
      });
    }
    final result = await _functions
        .httpsCallable('sendLiveGift')
        .call<Map<String, dynamic>>({
      'streamId': streamId,
      'giftId': giftId,
      'idempotencyKey': key,
    });
    return Map<String, dynamic>.from(result.data);
  }
```

## 3. `live_stream_viewer_screen.dart` — heartbeat timer

### 3a. field (near :100)
```dart
  Timer? _viewerCountTimer;
+ Timer? _heartbeatTimer;
```

### 3b. start/stop methods (near :145)
```dart
  void _startHeartbeat(String id) {
    if (!AppConstants.useLiveServerEndpoints) return;
    _heartbeatTimer?.cancel();
    // 90s < the 5-min STALE_VIEWER_MS cutoff (cleanup.ts) -> active viewers are
    // never reaped; a closed viewer stops beating and is reaped within 5 min.
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 90), (_) {
      if (mounted && _joined && !_isOwnStream && widget.isActive) {
        unawaited(
          _repo?.heartbeatLive(id).catchError((_) {}) ?? Future<void>.value(),
        );
      }
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }
```

### 3c. start after a successful viewer join (end of `_joinAndOpen`, after :214-216)
```dart
      } else {
        await _openMedia(streamId, generation: generation);
      }
+     // Viewers only: the host keeps presence via stream heartbeatAt, not a
+     // viewers/{uid} doc, so don't heartbeat for our own broadcast.
+     if (!_isOwnStream && widget.isActive && generation == _joinGeneration) {
+       _startHeartbeat(streamId);
+     }
```

### 3d. stop on leave (`_leaveCurrentStream` :145-166)
```dart
   void _leaveCurrentStream(String id) {
     _joinGeneration++;
     _connectTimeout?.cancel();
+    _stopHeartbeat();
     _remoteSub?.cancel();
```

### 3e. stop on dispose (:463-469)
```dart
   void dispose() {
     WidgetsBinding.instance.removeObserver(this);
     _joinGeneration++;
     _connectTimeout?.cancel();
     _viewerCountTimer?.cancel();
+    _heartbeatTimer?.cancel();
```

### 3f. pause/resume on lifecycle (`didChangeAppLifecycleState` :326-334)
```dart
   void didChangeAppLifecycleState(AppLifecycleState state) {
     if (state == AppLifecycleState.resumed &&
         _joined && !_streamEnded && !_isOwnStream) {
       final id = widget.streamId;
-      if (id != null) unawaited(_retryMedia(id));
+      if (id != null) {
+        unawaited(_retryMedia(id));
+        _startHeartbeat(id);
+      }
+    } else if (state == AppLifecycleState.paused ||
+        state == AppLifecycleState.inactive) {
+      _stopHeartbeat(); // a backgrounded viewer must not keep itself counted
     }
   }
```

### 3g. import
`live_stream_viewer_screen.dart` must import `app_constants.dart`; add
`import 'package:postgram/core/config/app_constants.dart';` if absent.

---

## Why each choice (design rationale)

1. **`toString() => message`** on `LiveApiException` — the gift snackbar does `'Gift could not be sent: $error'` (`:725`); with the old `FirebaseFunctionsException` it printed the message; keeping `toString` = message preserves identical UX after the port.
2. **Rollback branch kept** (`else _functions.httpsCallable(...)`) behind `useLiveServerEndpoints` — one-flag revert; CFs aren't deployed on Spark so OFF just means "inert as today". Delete this branch after soak (no dead code rule).
3. **join/leave/heartbeat best-effort** — call sites already wrap in `.catchError((_) {})` (`:155,174,474`); heartbeat is `unawaited`. A single failed HTTP beat must never break the watch UX.
4. **`sendGift` stays awaited + returns the map** — UI animates from the authoritative `duplicate/points/balanceAfter` the server returns; shape unchanged, so gift burst/counter (`:717-728`, `:1242`) need no edits.
5. **Heartbeat 90s, viewers-only** — host presence is `heartbeatAt` on the stream doc (`live_webrtc_service.dart:103-119`), not a `viewers/{uid}` doc; `_isOwnStream` guard prevents the host self-heartbeating and inflating its own count.
6. **Lifecycle stop** — backgrounded/inactive viewer stops beating so the reaper counts only foreground watchers; matches the existing `_retryMedia` resume path.
7. **No new imports / deps** — reuses `http`, `dart:convert`, `FirebaseAuth`, `_uuid`, `AppConstants` already in the repository.
8. **Source-of-truth intact** — none of this writes `viewerCount` from the client; the server (admin) writes it and the existing Firestore snapshot (`live_stream_viewer_screen.dart:1144`) reflects it. No polling added.

## Test-surface note
`live_tab_direct_join_test.dart` / `live_summary_and_scheduled_start_test.dart` currently exercise `joinStream`/`leaveStream`. After the port they must either (a) set `useLiveServerEndpoints=false` to keep hitting the CF stub, or (b) inject a fake `http.Client`/repository seam and assert the HTTP path + `LiveApiException` mapping. Prefer adding a repository constructor seam (`http.Client?`) so the flag path is unit-testable without network.
