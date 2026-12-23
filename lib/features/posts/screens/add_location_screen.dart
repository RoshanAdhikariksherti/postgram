import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/theme/design_tokens.dart';

const String _recentKey = 'postgram_recent_locations';

class _Place {
  const _Place({
    required this.name,
    required this.category,
    required this.lat,
    required this.lon,
    required this.distanceKm,
  });

  final String name;
  final String category;
  final double lat;
  final double lon;
  final double distanceKm;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'category': category,
        'lat': lat,
        'lon': lon,
        'distanceKm': distanceKm,
      };

  static _Place? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final name = (map['name'] ?? '').toString();
    if (name.isEmpty) return null;
    return _Place(
      name: name,
      category: (map['category'] ?? 'Place').toString(),
      lat: (map['lat'] as num?)?.toDouble() ?? 0,
      lon: (map['lon'] as num?)?.toDouble() ?? 0,
      distanceKm: (map['distanceKm'] as num?)?.toDouble() ?? 0,
    );
  }

  String get distanceLabel => '${distanceKm.toStringAsFixed(1)} km';

  IconData get icon => switch (category) {
        'Landmark' => Icons.account_balance_rounded,
        'Restaurant' => Icons.restaurant_rounded,
        'Park' => Icons.park_rounded,
        'Shopping' => Icons.shopping_bag_rounded,
        'Transit' => Icons.train_rounded,
        _ => Icons.location_on_rounded,
      };

  Color tintOf(BuildContext context) => switch (category) {
        'Restaurant' => context.palette.caution,
        'Park' => context.palette.positive,
        'Transit' => context.palette.info,
        _ => context.palette.brand,
      };

  Color surfaceOf(BuildContext context) => switch (category) {
        'Restaurant' => context.palette.cautionSoft,
        'Park' => context.palette.positiveSoft,
        'Transit' => context.palette.infoSoft,
        'Shopping' || 'Landmark' => context.palette.brandSoft,
        _ => context.palette.border,
      };
}

class AddLocationScreen extends StatefulWidget {
  const AddLocationScreen({super.key});

  @override
  State<AddLocationScreen> createState() => _AddLocationScreenState();
}

class _AddLocationScreenState extends State<AddLocationScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _debounce;

  bool _loading = true;
  bool _searching = false;
  bool _showAll = false;
  String? _error;
  double? _lat;
  double? _lon;
  List<_Place> _nearby = [];
  List<_Place> _results = [];
  List<_Place> _recent = [];
  _Place? _selected;

  bool get _searchMode => _searchController.text.trim().length >= 2;
  List<_Place> get _places {
    if (_searchMode) return _results;
    if (_showAll) return _nearby;
    return _nearby.take(5).toList();
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onQueryChanged);
    _loadRecent();
    _bootstrap();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_recentKey) ?? [];
      final places = raw
          .map((entry) => _Place.fromJson(jsonDecode(entry)))
          .whereType<_Place>()
          .toList();
      if (!mounted) return;
      setState(() => _recent = places.take(6).toList());
    } catch (_) {
      // ignore malformed cache
    }
  }

  Future<void> _saveRecent(_Place place) async {
    final next = <_Place>[place, ..._recent.where((p) => p.name != place.name)]
        .take(6)
        .toList();
    setState(() => _recent = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _recentKey,
        next.map((p) => jsonEncode(p.toJson())).toList(),
      );
    } catch (_) {
      // cache is best-effort
    }
  }

  Future<void> _clearRecent() async {
    setState(() => _recent = []);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_recentKey);
    } catch (_) {
      // ignore
    }
  }

  void _onQueryChanged() {
    final query = _searchController.text.trim();
    _debounce?.cancel();
    if (query.length < 2) {
      setState(() {
        _results = [];
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(query));
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await http
          .get(Uri.parse('https://ipapi.co/json/'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        throw StateError('Location lookup failed');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final lat = (data['latitude'] as num?)?.toDouble();
      final lon = (data['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) {
        throw StateError('Location unavailable');
      }
      _lat = lat;
      _lon = lon;
      final places = await _fetchNearby(lat, lon);
      if (!mounted) return;
      setState(() {
        _nearby = places;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Location access is unavailable right now. Search a place instead.';
      });
    }
  }

  Future<List<_Place>> _fetchNearby(double lat, double lon) async {
    const body = '[out:json][timeout:20];('
        'node(around:3000,LAT,LON)[amenity~"restaurant|cafe|bar|fast_food"];'
        'node(around:3000,LAT,LON)[leisure~"park|garden"];'
        'node(around:3000,LAT,LON)[railway="station"];'
        'node(around:3000,LAT,LON)[shop~"mall|department_store|supermarket"];'
        'node(around:3000,LAT,LON)[tourism~"attraction|museum"];'
        ');out body 60;';
    final query = body
        .replaceAll('LAT', lat.toStringAsFixed(6))
        .replaceAll('LON', lon.toStringAsFixed(6));
    try {
      final response = await http.post(
        Uri.parse('https://overpass-api.de/api/interpreter'),
        body: {'data': query},
      ).timeout(const Duration(seconds: 18));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final elements = (data['elements'] as List?) ?? [];
      final places = <_Place>[];
      for (final entry in elements) {
        final item = entry as Map<String, dynamic>;
        final tags = (item['tags'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
        final name = (tags['name'] ?? '').toString();
        final placeLat = (item['lat'] as num?)?.toDouble();
        final placeLon = (item['lon'] as num?)?.toDouble();
        if (name.isEmpty || placeLat == null || placeLon == null) continue;
        if (places.any((p) => p.name == name)) continue;
        places.add(
          _Place(
            name: name,
            category: _categoryFor(tags),
            lat: placeLat,
            lon: placeLon,
            distanceKm: _distanceKm(lat, lon, placeLat, placeLon),
          ),
        );
      }
      places.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      return places.take(20).toList();
    } catch (_) {
      return [];
    }
  }

  String _categoryFor(Map<String, dynamic> tags) {
    final amenity = (tags['amenity'] ?? '').toString();
    final leisure = (tags['leisure'] ?? '').toString();
    final shop = (tags['shop'] ?? '').toString();
    if (leisure == 'park' || leisure == 'garden') return 'Park';
    if (tags['railway'] != null) return 'Transit';
    if (shop.isNotEmpty) return 'Shopping';
    if (amenity.isNotEmpty) return 'Restaurant';
    if (tags['tourism'] != null) return 'Landmark';
    return 'Place';
  }

  double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const earthRadius = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  Future<void> _search(String query) async {
    setState(() => _searching = true);
    try {
      final params = <String, String>{
        'format': 'json',
        'limit': '10',
        'addressdetails': '1',
        'q': query,
      };
      if (_lat != null && _lon != null) {
        params['viewbox'] =
            '${_lon! - 0.5},${_lat! + 0.5},${_lon! + 0.5},${_lat! - 0.5}';
      }
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', params);
      final response = await http.get(
        uri,
        headers: {'User-Agent': 'PostgramApp/1.0 (contact@postgram.app)'},
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw StateError('Search failed (${response.statusCode})');
      }
      final raw = jsonDecode(response.body) as List<dynamic>;
      final places = <_Place>[];
      for (final entry in raw) {
        final item = entry as Map<String, dynamic>;
        final display = (item['display_name'] ?? '').toString();
        final name = display.split(',').first.trim();
        final placeLat = double.tryParse((item['lat'] ?? '').toString());
        final placeLon = double.tryParse((item['lon'] ?? '').toString());
        if (name.isEmpty || placeLat == null || placeLon == null) continue;
        places.add(
          _Place(
            name: name,
            category: _categoryForNominatim(item),
            lat: placeLat,
            lon: placeLon,
            distanceKm: _lat == null || _lon == null
                ? 0
                : _distanceKm(_lat!, _lon!, placeLat, placeLon),
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _results = places;
        _searching = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _results = [];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Search failed: $error')),
      );
    }
  }

  String _categoryForNominatim(Map<String, dynamic> item) {
    final type = (item['type'] ?? '').toString();
    final klass = (item['class'] ?? '').toString();
    if (type == 'park' || type == 'garden') return 'Park';
    if (type.contains('station') || klass == 'railway') return 'Transit';
    if (klass == 'shop') return 'Shopping';
    if (klass == 'amenity') return 'Restaurant';
    if (klass == 'tourism') return 'Landmark';
    return 'Place';
  }

  void _select(_Place place) {
    setState(() => _selected = place);
  }

  Future<void> _confirm() async {
    final place = _selected;
    if (place == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('कृपया एउटा ठाउँ छान्नुहोस्')),
      );
      return;
    }
    await _saveRecent(place);
    if (!mounted) return;
    Navigator.of(context).pop(<String, dynamic>{
      'name': place.name,
      'category': place.category,
      'distance': place.distanceLabel,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                children: [
                  _searchField(),
                  const SizedBox(height: 14),
                  _accessBanner(),
                  const SizedBox(height: 18),
                  _sectionHeader(
                    _searchMode ? 'Search results' : 'Nearby locations',
                    action: _searchMode
                        ? null
                        : (_showAll ? 'Show less' : 'See all'),
                    onAction: _searchMode
                        ? null
                        : () => setState(() => _showAll = !_showAll),
                  ),
                  const SizedBox(height: 10),
                  _placesCard(),
                  const SizedBox(height: 18),
                  _mapCard(),
                  const SizedBox(height: 18),
                  _sectionHeader(
                    'Recently selected',
                    action: _recent.isEmpty ? null : 'Clear',
                    onAction: _recent.isEmpty ? null : _clearRecent,
                  ),
                  const SizedBox(height: 10),
                  _recentChips(),
                ],
              ),
            ),
            _confirmButton(),
            const PostgramNavHost(activeIndex: 2),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back, color: context.palette.textPrimary),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
          Expanded(
            child: Center(
              child: Text(
                'Add Location',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: context.palette.textPrimary,
                ),
              ),
            ),
          ),
          Text(
            'Postgram',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: context.palette.brand,
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 22, color: context.palette.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              style: TextStyle(fontSize: 15, color: context.palette.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search location',
                hintStyle: TextStyle(fontSize: 15, color: context.palette.textMuted),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: Icon(Icons.close, size: 20, color: context.palette.textMuted),
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
            ),
        ],
      ),
    );
  }

  Widget _accessBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: context.palette.brandSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.location_on, size: 18, color: context.palette.brand),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Location access is enabled',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: context.palette.brand,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You can search for places near you',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: context.palette.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title,
      {String? action, VoidCallback? onAction}) {
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: context.palette.textPrimary,
            ),
          ),
        ),
        const Spacer(),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              action,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.palette.brand,
              ),
            ),
          ),
      ],
    );
  }

  Widget _placesCard() {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator(color: context.palette.brand)),
      );
    }
    if (_searching) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator(color: context.palette.brand)),
      );
    }
    final places = _places;
    if (places.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.palette.border),
        ),
        child: Column(
          children: [
            Icon(Icons.location_off_outlined, size: 34, color: context.palette.textMuted),
            const SizedBox(height: 8),
            Text(
              _error ??
                  (_searchMode
                      ? 'कुनै ठाउँ भेटिएन। अरू नाम लेखेर खोज्नुहोस्।'
                      : 'नजिकका ठाउँ भेटिएन। माथि खोज्नुहोस्।'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: context.palette.textMuted),
            ),
          ],
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        children: [
          for (var index = 0; index < places.length; index++) ...[
            if (index > 0)
              Divider(height: 1, color: context.palette.border, indent: 16, endIndent: 16),
            _placeRow(places[index]),
          ],
        ],
      ),
    );
  }

  Widget _placeRow(_Place place) {
    final selected = _selected?.name == place.name;
    return InkWell(
      onTap: () => _select(place),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: place.surfaceOf(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(place.icon, size: 22, color: place.tintOf(context)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    place.distanceKm > 0
                        ? '${place.category} · ${place.distanceLabel}'
                        : place.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: context.palette.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              place.distanceLabel,
              style: TextStyle(fontSize: 12.5, color: context.palette.textMuted),
            ),
            const SizedBox(width: 10),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 22,
              color: selected ? context.palette.brand : context.palette.borderStrong,
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapCard() {
    final place = _selected ?? (_nearby.isNotEmpty ? _nearby.first : null);
    final lat = place?.lat ?? _lat;
    final lon = place?.lon ?? _lon;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 170,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (lat != null && lon != null)
              _mapTiles(lat, lon)
            else
              Container(color: context.palette.skeleton),
            if (lat != null && lon != null) ...[
              Align(
                alignment: const Alignment(0.02, -0.32),
                child: Icon(Icons.location_on, size: 42, color: context.palette.brand),
              ),
              if (place != null)
                Align(
                  alignment: const Alignment(0.42, -0.52),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: context.palette.surface,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: context.palette.shadow,
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Text(
                      place.name,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                ),
            ],
            Positioned(
              right: 12,
              bottom: 12,
              child: GestureDetector(
                onTap: _bootstrap,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.palette.surface,
                    shape: BoxShape.circle,
                  ),
                  child:
                      Icon(Icons.my_location, size: 20, color: context.palette.brand),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapTiles(double lat, double lon) {
    const zoom = 14;
    final n = math.pow(2, zoom).toDouble();
    final x = ((lon + 180) / 360 * n).floor();
    final latRad = lat * math.pi / 180;
    final y =
        ((1 - math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) /
                2 *
                n)
            .floor();
    String url(int dx, int dy) =>
        'https://tile.openstreetmap.org/$zoom/${x + dx}/${y + dy}.png';
    Widget tile(int dx, int dy) => Image.network(
          url(dx, dy),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) =>
              Container(color: context.palette.skeleton),
        );
    return Column(
      children: [
        Expanded(
            child: Row(children: [
          Expanded(child: tile(0, 0)),
          Expanded(child: tile(1, 0))
        ])),
        Expanded(
            child: Row(children: [
          Expanded(child: tile(0, 1)),
          Expanded(child: tile(1, 1))
        ])),
      ],
    );
  }

  Widget _recentChips() {
    if (_recent.isEmpty) {
      return Text(
        'अहिलेसम्म कुनै ठाउँ छानिएको छैन।',
        style: TextStyle(fontSize: 12.5, color: context.palette.textMuted),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final place in _recent)
          GestureDetector(
            onTap: () => _select(place),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.palette.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on_outlined,
                      size: 14, color: context.palette.textMuted),
                  const SizedBox(width: 6),
                  Text(
                    '${place.name} · ${place.distanceLabel}',
                    style: TextStyle(fontSize: 12.5, color: context.palette.textPrimary),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _confirmButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton.icon(
          onPressed: _confirm,
          style: ElevatedButton.styleFrom(
            backgroundColor: context.palette.brand,
            foregroundColor: context.palette.onBrand,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          ),
          icon: const Icon(Icons.check, size: 20),
          label: const Text(
            'Confirm Location',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
