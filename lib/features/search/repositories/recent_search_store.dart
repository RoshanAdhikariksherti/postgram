import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/search_models.dart';

/// Local-only recent-search persistence. Firestore is not used for this data.
class RecentSearchStore {
  static const String _storageKey = 'postgram_recent_searches_v1';
  final Future<SharedPreferences> Function() _loadPreferences;
  Future<void> _writeQueue = Future<void>.value();

  RecentSearchStore({Future<SharedPreferences> Function()? loadPreferences})
      : _loadPreferences = loadPreferences ?? SharedPreferences.getInstance;

  Future<List<RecentSearch>> load() async {
    try {
      final preferences = await _loadPreferences();
      final raw = preferences.getString(_storageKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final searches = <RecentSearch>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final query = item['query']?.toString().trim() ?? '';
        final timestamp =
            DateTime.tryParse(item['timestamp']?.toString() ?? '');
        if (query.isNotEmpty && timestamp != null) {
          searches.add(RecentSearch(query: query, timestamp: timestamp));
        }
      }
      return searches.take(10).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<RecentSearch> searches) {
    final operation = _writeQueue.then((_) async {
      final preferences = await _loadPreferences();
      final encoded =
          jsonEncode(searches.map((search) => search.toJson()).toList());
      await preferences.setString(_storageKey, encoded);
    });
    _writeQueue = operation.catchError((Object _) {});
    return operation;
  }
}
