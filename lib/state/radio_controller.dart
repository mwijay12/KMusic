import 'dart:async';
import 'dart:convert';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/radio_station.dart';
import '../services/radio_browser_service.dart';
import 'music_controller.dart';

enum RadioSection { featured, trending, favorites, recent }

/// Owns the online radio catalog, favorites/history, and live stream playback.
/// Kept separate from [MusicController] so local library playback stays simple;
/// the two coordinate through [MusicController.onLocalPlaybackStarted].
class RadioController extends ChangeNotifier {
  RadioController({
    required MusicController musicController,
    RadioBrowserService? browser,
    SharedPreferences? prefs,
    AudioPlayer? player,
  })  : _music = musicController,
        _browser = browser ?? RadioBrowserService(),
        _prefs = prefs,
        _player = player ?? AudioPlayer() {
    _bindPlayer();
    musicController.onLocalPlaybackStarted = stop;
    musicController.onShortsPlaybackStarted = stop;
  }

  static const _keyFavorites = 'audenic_radio_favorites';
  static const _keyRecent = 'audenic_radio_recent';
  static const _keyCachedStations = 'audenic_radio_cached_stations';
  static const _keyCachedTags = 'audenic_radio_cached_tags';
  static const _keyCachedCountries = 'audenic_radio_cached_countries';
  static const _keyLastStation = 'audenic_radio_last_station';

  final MusicController _music;
  final RadioBrowserService _browser;
  final AudioPlayer _player;
  SharedPreferences? _prefs;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<ProcessingState>? _stateSub;

  RadioSection _section = RadioSection.featured;
  List<RadioStation> _stations = const [];
  List<RadioTag> _tags = const [];
  List<RadioCountry> _countries = const [];
  List<RadioStation> _favorites = const [];
  List<RadioStation> _recent = const [];
  String _query = '';
  String? _tag;
  String? _countryCode;
  bool _loading = false;
  bool _loadingMore = false;
  bool _initialized = false;
  Future<void>? _initialization;
  String? _error;
  int _offset = 0;
  bool _hasMore = true;

  RadioStation? _currentStation;
  bool _isPlaying = false;
  bool _isBuffering = false;
  String? _playbackError;
  int _loadToken = 0;
  int _playbackToken = 0;
  bool _sessionConfigured = false;

  RadioSection get section => _section;
  List<RadioStation> get stations => _stations;
  List<RadioTag> get tags => _tags;
  List<RadioCountry> get countries => _countries;
  List<RadioStation> get favorites => _favorites;
  List<RadioStation> get recent => _recent;
  String get query => _query;
  String? get selectedTag => _tag;
  String? get selectedCountry => _countryCode;
  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get error => _error;
  RadioStation? get currentStation => _currentStation;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  String? get playbackError => _playbackError;
  bool get hasFilters =>
      _query.trim().isNotEmpty || _tag != null || _countryCode != null;

  void _bindPlayer() {
    _playingSub = _player.playingStream.listen((playing) {
      if (_currentStation == null) return;
      _isPlaying = playing;
      if (playing) _playbackError = null;
      notifyListeners();
    });
    _stateSub = _player.processingStateStream.listen((state) {
      _isBuffering = state == ProcessingState.loading ||
          state == ProcessingState.buffering;
      notifyListeners();
    });
  }

  Future<void> initialize() {
    if (_initialized) return Future.value();
    return _initialization ??= _loadInitialState();
  }

  Future<void> _loadInitialState() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      _favorites = _decodeStations(_prefs!.getString(_keyFavorites));
      _recent = _decodeStations(_prefs!.getString(_keyRecent));
      final cached = _decodeStations(_prefs!.getString(_keyCachedStations));
      if (cached.isNotEmpty) _stations = cached;
      _tags = _decodeTags(_prefs!.getString(_keyCachedTags));
      _countries = _decodeCountries(_prefs!.getString(_keyCachedCountries));
      _initialized = true;
      notifyListeners();
    } catch (_) {
      // Storage is optional; the online catalog can still load from network.
      _initialization = null;
    }
  }

  Future<void> _configureSession() async {
    if (_sessionConfigured) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(
        AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.allowBluetooth,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          androidAudioAttributes: const AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          androidWillPauseWhenDucked: false,
        ),
      );
      await session.setActive(true);
      _sessionConfigured = true;
    } catch (_) {}
  }

  static List<RadioStation> _decodeStations(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RadioStation.fromCache)
          .where((s) => s.hasValidStream)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static List<RadioTag> _decodeTags(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RadioTag.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static List<RadioCountry> _decodeCountries(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RadioCountry.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveStations(String key, List<RadioStation> list) async {
    try {
      await _prefs?.setString(
        key,
        jsonEncode(list.take(40).map((s) => s.toJson()).toList()),
      );
    } catch (_) {}
  }

  bool isFavorite(RadioStation station) =>
      _favorites.any((s) => s.id == station.id);

  Future<void> toggleFavorite(RadioStation station) async {
    final existing = _favorites.indexWhere((s) => s.id == station.id);
    if (existing >= 0) {
      _favorites = [
        ..._favorites.sublist(0, existing),
        ..._favorites.sublist(existing + 1),
      ];
    } else {
      _favorites = [station, ..._favorites].take(60).toList();
    }
    notifyListeners();
    await _saveStations(_keyFavorites, _favorites);
  }

  Future<void> _recordRecent(RadioStation station) async {
    _recent = [
      station,
      ..._recent.where((s) => s.id != station.id),
    ].take(12).toList();
    notifyListeners();
    await _saveStations(_keyRecent, _recent);
    await _saveStations(_keyLastStation, [station]);
    unawaited(_browser.registerClick(station.id));
  }

  Future<void> clearRecent() async {
    _recent = const [];
    notifyListeners();
    await _prefs?.remove(_keyRecent);
  }

  Future<void> setSection(RadioSection section) async {
    if (_section == section && !hasFilters) return;
    _section = section;
    _query = '';
    _tag = null;
    _countryCode = null;
    notifyListeners();
    await load();
  }

  Future<void> setQuery(String value) async {
    if (_query == value) return;
    _query = value;
    notifyListeners();
    await load();
  }

  Future<void> setTag(String? tag) async {
    final next = _tag == tag ? null : tag;
    _tag = next;
    if (next != null) _section = RadioSection.featured;
    notifyListeners();
    await load();
  }

  Future<void> setCountry(String? code) async {
    final next = _countryCode == code ? null : code;
    _countryCode = next;
    if (next != null) _section = RadioSection.featured;
    notifyListeners();
    await load();
  }

  Future<void> clearFilters() async {
    if (!hasFilters) return;
    _query = '';
    _tag = null;
    _countryCode = null;
    notifyListeners();
    await load();
  }

  Future<void> _loadFacets() async {
    final futures = <Future<void>>[
      if (_tags.isEmpty)
        _browser.tags().then((value) async {
          if (value.isNotEmpty) {
            _tags = value;
            await _prefs?.setString(
              _keyCachedTags,
              jsonEncode(value.take(40).map((t) => {'name': t.name, 'stationcount': t.stationCount}).toList()),
            );
          }
        }).catchError((_) {}),
      if (_countries.isEmpty)
        _browser.countries().then((value) async {
          if (value.isNotEmpty) {
            _countries = value;
            await _prefs?.setString(
              _keyCachedCountries,
              jsonEncode(value.take(80).map((c) => {'name': c.name, 'iso_3166_1': c.code, 'stationcount': c.stationCount}).toList()),
            );
          }
        }).catchError((_) {}),
    ];
    await Future.wait(futures);
  }

  Future<void> load() async {
    await initialize();
    final token = ++_loadToken;
    _loading = true;
    _loadingMore = false;
    _error = null;
    _offset = 0;
    _hasMore = true;
    notifyListeners();

    // Facets load independently so tags/countries never block station results.
    unawaited(_loadFacets());

    try {
      final List<RadioStation> result;
      if (_section == RadioSection.favorites && !hasFilters) {
        result = List.unmodifiable(_favorites);
        _hasMore = false;
      } else if (_section == RadioSection.recent && !hasFilters) {
        result = List.unmodifiable(_recent);
        _hasMore = false;
      } else if (hasFilters) {
        result = await _browser.search(
          query: _query,
          tag: _tag,
          countryCode: _countryCode,
          limit: 50,
        );
        _hasMore = result.length >= 50;
      } else {
        result = _section == RadioSection.trending
            ? await _browser.trending(limit: 50)
            : await _browser.topStations(limit: 50);
        _hasMore = result.length >= 50;
      }
      if (token != _loadToken) return;
      // Keep active station's live state in sync with fresh catalog data.
      _stations = result;
      _loading = false;
      notifyListeners();
      await _saveStations(_keyCachedStations, result.take(25).toList());
    } catch (e) {
      if (token != _loadToken) return;
      _loading = false;
      _error = e is RadioBrowserException
          ? e.message
          : 'Could not load online radio right now.';
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore || hasFilters) return;
    if (_section == RadioSection.favorites ||
        _section == RadioSection.recent) return;
    final token = _loadToken;
    _loadingMore = true;
    notifyListeners();
    try {
      final nextOffset = _offset + 50;
      final more = _section == RadioSection.trending
          ? await _browser.trending(limit: 50, offset: nextOffset)
          : await _browser.topStations(limit: 50, offset: nextOffset);
      if (token != _loadToken) return;
      _offset = nextOffset;
      final seen = _stations.map((s) => s.id).toSet();
      _stations = [..._stations, ...more.where((s) => seen.add(s.id))];
      _hasMore = more.length >= 50;
    } catch (_) {
      if (token == _loadToken) _hasMore = false;
    } finally {
      if (token == _loadToken) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> retry() => load();

  Future<void> playStation(RadioStation station) async {
    if (!station.hasValidStream) {
      _playbackError = 'This station has no playable stream.';
      notifyListeners();
      return;
    }
    final same = _currentStation?.id == station.id;
    if (same && _isPlaying) {
      await pause();
      return;
    }
    if (same && _isBuffering) return;
    if (same && !_isPlaying && _playbackError == null) {
      await _resume();
      return;
    }

    final token = ++_playbackToken;
    await _music.pauseLocalPlayback();
    await _configureSession();
    if (token != _playbackToken) return;
    _currentStation = station;
    _isPlaying = false;
    _isBuffering = true;
    _playbackError = null;
    notifyListeners();
    unawaited(_recordRecent(station));
    await _startStream(station, token: token);
  }

  Future<void> _startStream(
    RadioStation station, {
    bool resolveFirst = false,
    int? token,
  }) async {
    final request = token ?? _playbackToken;
    if (request != _playbackToken) return;
    String url = station.streamUrl;
    if (resolveFirst) {
      final resolved = await _browser.resolveStreamUrl(station.id);
      if (request != _playbackToken) return;
      if (resolved != null) url = resolved;
    }
    try {
      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse(url),
          headers: const {'User-Agent': 'Audenic/1.0'},
        ),
      );
      if (request != _playbackToken) return;
      await _player.play();
      if (request != _playbackToken) return;
      _isBuffering = false;
      _playbackError = null;
    } catch (_) {
      if (request != _playbackToken) return;
      _isBuffering = false;
      _isPlaying = false;
      if (!resolveFirst && station.id.isNotEmpty) {
        // Some stations list a stale direct URL; try the directory resolver.
        await _startStream(
          station,
          resolveFirst: true,
          token: request,
        );
        return;
      }
      _playbackError = 'This stream is unavailable right now. Try another station.';
    }
    notifyListeners();
  }

  Future<void> _resume() async {
    final token = ++_playbackToken;
    try {
      _isBuffering = true;
      notifyListeners();
      await _player.play();
    } catch (_) {
      if (token != _playbackToken) return;
      final station = _currentStation;
      if (station != null) await _startStream(station, token: token);
    } finally {
      if (token == _playbackToken) {
        _isBuffering = false;
        notifyListeners();
      }
    }
  }

  Future<void> pause() async {
    _playbackToken++;
    try {
      await _player.pause();
    } catch (_) {}
    _isPlaying = false;
    _isBuffering = false;
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    final station = _currentStation;
    if (station == null) return;
    if (_isPlaying) {
      await pause();
    } else if (_playbackError != null) {
      final token = ++_playbackToken;
      _isBuffering = true;
      _playbackError = null;
      notifyListeners();
      await _startStream(station, token: token);
    } else {
      await _resume();
    }
  }

  Future<void> stop() async {
    _playbackToken++;
    if (_currentStation == null && !_isPlaying && !_isBuffering) return;
    try {
      await _player.stop();
    } catch (_) {}
    _currentStation = null;
    _isPlaying = false;
    _isBuffering = false;
    _playbackError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _loadToken++;
    _playbackToken++;
    _music.onLocalPlaybackStarted = null;
    _music.onShortsPlaybackStarted = null;
    _playingSub?.cancel();
    _stateSub?.cancel();
    unawaited(_player.dispose());
    _browser.dispose();
    super.dispose();
  }
}
