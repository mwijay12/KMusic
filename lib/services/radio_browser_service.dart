import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/radio_station.dart';

/// Client for the free, community-run Radio Browser API.
/// See https://api.radio-browser.info/ and https://www.radio-browser.info/.
/// Mirrors are discovered from the pool and rotated on failure.
class RadioBrowserService {
  RadioBrowserService({
    http.Client? client,
    Duration timeout = const Duration(seconds: 9),
    Duration cacheTtl = const Duration(minutes: 12),
  })  : _client = client ?? http.Client(),
        _timeout = timeout,
        _cacheTtl = cacheTtl;

  static const _userAgent = 'Audenic/1.0 (radio-browser.info client)';
  static const _poolHost = 'all.api.radio-browser.info';
  static const _fallbackMirrors = [
    'de1.api.radio-browser.info',
    'fi1.api.radio-browser.info',
    'at1.api.radio-browser.info',
    'nl1.api.radio-browser.info',
    'de2.api.radio-browser.info',
  ];
  static const _maxAttempts = 3;

  final http.Client _client;
  final Duration _timeout;
  final Duration _cacheTtl;
  final Map<String, ({Object? value, DateTime expires})> _cache = {};
  final Map<String, DateTime> _failedUntil = {};
  List<String>? _mirrors;
  Future<List<String>>? _discovery;
  String? _preferredMirror;

  static const _headers = {
    'User-Agent': _userAgent,
    'Accept': 'application/json',
  };

  String? get currentMirror => _preferredMirror;

  /// Discover healthy mirrors from the official pool, with a static fallback.
  Future<List<String>> _getMirrors() {
    final cached = _mirrors;
    if (cached != null && cached.isNotEmpty) return Future.value(cached);
    return _discovery ??= _discoverMirrors();
  }

  Future<List<String>> _discoverMirrors() async {
    final discovered = <String>[];
    try {
      final response = await _client
          .get(
            Uri.https(_poolHost, '/json/servers'),
            headers: _headers,
          )
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          final rng = Random();
          for (final item in decoded) {
            final name = item is Map ? item['name']?.toString().trim() : null;
            if (name != null &&
                name.endsWith('.api.radio-browser.info') &&
                !discovered.contains(name)) {
              discovered.add(name);
            }
          }
          discovered.shuffle(rng);
        }
      }
    } catch (_) {
      // Offline or pool unavailable — use known mirrors.
    }
    final list = <String>[...discovered];
    for (final mirror in _fallbackMirrors) {
      if (!list.contains(mirror)) list.add(mirror);
    }
    if (!list.contains(_poolHost)) list.add(_poolHost);
    _mirrors = list;
    _discovery = null;
    return list;
  }

  List<String> _candidateMirrors(List<String> all) {
    final now = DateTime.now();
    final healthy = <String>[];
    final cooling = <String>[];
    for (final host in all) {
      final until = _failedUntil[host];
      if (until != null && until.isAfter(now)) {
        cooling.add(host);
      } else {
        healthy.add(host);
      }
    }
    final ordered = <String>[];
    if (_preferredMirror != null && healthy.contains(_preferredMirror)) {
      ordered.add(_preferredMirror!);
    }
    for (final host in healthy) {
      if (!ordered.contains(host)) ordered.add(host);
    }
    ordered.addAll(cooling.where((h) => !ordered.contains(h)));
    return ordered.take(_maxAttempts).toList();
  }

  Future<http.Response> _getJsonResponse(
    String path, [
    Map<String, String> params = const {},
  ]) async {
    final mirrors = _candidateMirrors(await _getMirrors());
    Object? lastError;
    for (final host in mirrors) {
      try {
        final uri = Uri.https(host, path, params.isEmpty ? null : params);
        final response = await _client
            .get(uri, headers: _headers)
            .timeout(_timeout);
        if (response.statusCode == 200) {
          _preferredMirror = host;
          return response;
        }
        lastError = 'HTTP ${response.statusCode}';
      } catch (e) {
        lastError = e;
      }
      _failedUntil[host] = DateTime.now().add(const Duration(minutes: 2));
    }
    throw RadioBrowserException(
      'Could not reach the radio directory. Check your connection and try again.',
      lastError,
    );
  }

  Future<dynamic> _getJson(
    String path, [
    Map<String, String> params = const {},
    bool useCache = true,
  ]) async {
    final key = '$path?${params.entries.map((e) => '${e.key}=${e.value}').join('&')}';
    if (useCache) {
      final hit = _cache[key];
      if (hit != null && hit.expires.isAfter(DateTime.now())) return hit.value;
    }
    final response = await _getJsonResponse(path, params);
    final decoded = jsonDecode(response.body);
    if (useCache) {
      _cache[key] = (value: decoded, expires: DateTime.now().add(_cacheTtl));
      if (_cache.length > 80) _cache.clear();
    }
    return decoded;
  }

  static List<dynamic> _list(dynamic value) => value is List ? value : const [];

  static Map<String, String> _baseParams({int limit = 40, int offset = 0}) => {
        'hidebroken': 'true',
        'limit': '$limit',
        'offset': '$offset',
      };

  List<RadioStation> _parseStations(dynamic decoded) {
    final stations = <RadioStation>[];
    for (final entry in _list(decoded)) {
      if (entry is! Map) continue;
      final station = RadioStation.fromJson(Map<String, dynamic>.from(entry));
      if (station.id.isEmpty || !station.hasValidStream) continue;
      stations.add(station);
    }
    return stations;
  }

  /// Highest-voted stations worldwide — great first impression.
  Future<List<RadioStation>> topStations({int limit = 40, int offset = 0}) async {
    final decoded = await _getJson(
      '/json/stations/topvote/$limit',
      {'hidebroken': 'true', 'offset': '$offset'},
    );
    return _parseStations(decoded);
  }

  /// Most-listened stations right now.
  Future<List<RadioStation>> trending({int limit = 40, int offset = 0}) async {
    final decoded = await _getJson(
      '/json/stations/topclick/$limit',
      {'hidebroken': 'true', 'offset': '$offset'},
    );
    return _parseStations(decoded);
  }

  /// Recently started stations across the directory.
  Future<List<RadioStation>> latest({int limit = 30}) async {
    final decoded = await _getJson(
      '/json/stations/lastclick/$limit',
      {'hidebroken': 'true'},
    );
    return _parseStations(decoded);
  }

  Future<List<RadioStation>> search({
    String query = '',
    String? tag,
    String? countryCode,
    String order = 'votes',
    bool reverse = true,
    int limit = 50,
    int offset = 0,
  }) async {
    final params = _baseParams(limit: limit, offset: offset)
      ..['order'] = order
      ..['reverse'] = '$reverse';
    if (query.trim().isNotEmpty) params['name'] = query.trim();
    if (tag != null && tag.trim().isNotEmpty) params['tag'] = tag.trim();
    if (countryCode != null && countryCode.trim().isNotEmpty) {
      params['countrycode'] = countryCode.trim().toUpperCase();
    }
    final decoded = await _getJson('/json/stations/search', params, useCache: false);
    return _parseStations(decoded);
  }

  Future<List<RadioTag>> tags({int limit = 60}) async {
    final decoded = await _getJson('/json/tags', {
      'order': 'stationcount',
      'reverse': 'true',
      'hidebroken': 'true',
      'limit': '$limit',
    });
    final result = <RadioTag>[];
    final seen = <String>{};
    for (final entry in _list(decoded)) {
      if (entry is! Map) continue;
      final tag = RadioTag.fromJson(Map<String, dynamic>.from(entry));
      if (tag.name.isEmpty || tag.stationCount < 3 || !seen.add(tag.name.toLowerCase())) {
        continue;
      }
      result.add(tag);
    }
    return result;
  }

  Future<List<RadioCountry>> countries({int limit = 80}) async {
    final decoded = await _getJson('/json/countries', {
      'order': 'stationcount',
      'reverse': 'true',
      'hidebroken': 'true',
      'limit': '$limit',
    });
    final result = <RadioCountry>[];
    final seen = <String>{};
    for (final entry in _list(decoded)) {
      if (entry is! Map) continue;
      final country = RadioCountry.fromJson(Map<String, dynamic>.from(entry));
      if (country.code.length != 2 || country.name.isEmpty || !seen.add(country.code)) {
        continue;
      }
      result.add(country);
    }
    return result;
  }

  /// Resolves the final playable stream URL and registers a click.
  Future<String?> resolveStreamUrl(String stationId) async {
    if (stationId.isEmpty) return null;
    try {
      final response = await _getJsonResponse('/json/url/$stationId');
      final url = response.body.trim();
      if (url.startsWith('http://') || url.startsWith('https://')) return url;
    } catch (_) {
      // Fall back to the station's own URL.
    }
    return null;
  }

  /// Best-effort click counter so the community directory stays accurate.
  Future<void> registerClick(String stationId) async {
    if (stationId.isEmpty) return;
    try {
      await _getJsonResponse('/json/stations/click/$stationId')
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  void clearCache() => _cache.clear();

  void dispose() => _client.close();
}

class RadioBrowserException implements Exception {
  const RadioBrowserException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'RadioBrowserException: $message';
}
