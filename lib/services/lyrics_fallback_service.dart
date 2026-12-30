import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/audio_track.dart';

/// Raw response from an auxiliary lyrics provider. Parsing stays in
/// LyricsService so every source uses the same TTML/LRC/plain-text pipeline.
class LyricsFallbackResponse {
  const LyricsFallbackResponse({
    required this.source,
    required this.contacted,
    this.raw,
  });

  final String source;
  final bool contacted;
  final String? raw;

  bool get looksSynced =>
      raw != null &&
      (raw!.contains('<tt') ||
          RegExp(r'\[\d+:\d{2}(?:[.:]\d{1,3})?\]').hasMatch(raw!));
}

/// Parallel, short-timeout plain-text fallbacks. Genius is always called via
/// the configured backend; no Genius credential is accepted by this class.
class LyricsFallbackService {
  LyricsFallbackService({
    required http.Client client,
    String? geniusProxyUrl,
  }) : _client = client,
       _geniusProxyUrl =
           geniusProxyUrl ??
           const String.fromEnvironment('AUDENIC_LYRICS_PROXY_URL');

  final http.Client _client;
  final String _geniusProxyUrl;

  Future<List<LyricsFallbackResponse>> fetch(AudioTrack track) async {
    final responses = await Future.wait([
      _fetchLyricsOvh(track),
      _fetchGenius(track),
    ]);
    return responses;
  }

  Future<LyricsFallbackResponse> _fetchLyricsOvh(AudioTrack track) async {
    final artist = _primaryArtist(track.artist);
    final title = _cleanTitle(track.title);
    if (artist.isEmpty || title.isEmpty) {
      return const LyricsFallbackResponse(
        source: 'lyrics.ovh',
        contacted: false,
      );
    }
    final uri = Uri(
      scheme: 'https',
      host: 'api.lyrics.ovh',
      pathSegments: ['v1', artist, title],
    );
    try {
      final response = await _client
          .get(uri, headers: const {'User-Agent': 'Audenic-Music/1.0'})
          .timeout(const Duration(seconds: 5));
      final contacted = response.statusCode < 500 && response.statusCode != 429;
      if (response.statusCode != 200) {
        return LyricsFallbackResponse(
          source: 'lyrics.ovh',
          contacted: contacted,
        );
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['lyrics'] is String) {
        final raw = (decoded['lyrics'] as String).trim();
        if (raw.isNotEmpty) {
          return LyricsFallbackResponse(
            source: 'lyrics.ovh',
            contacted: true,
            raw: raw,
          );
        }
      }
      return const LyricsFallbackResponse(
        source: 'lyrics.ovh',
        contacted: true,
      );
    } catch (_) {
      return const LyricsFallbackResponse(
        source: 'lyrics.ovh',
        contacted: false,
      );
    }
  }

  Future<LyricsFallbackResponse> _fetchGenius(AudioTrack track) async {
    if (_geniusProxyUrl.trim().isEmpty) {
      return const LyricsFallbackResponse(
        source: 'Genius',
        contacted: false,
      );
    }
    final artist = _primaryArtist(track.artist);
    final title = _cleanTitle(track.title);
    if (artist.isEmpty || title.isEmpty) {
      return const LyricsFallbackResponse(
        source: 'Genius',
        contacted: false,
      );
    }

    try {
      final base = Uri.parse(_geniusProxyUrl.trim());
      final endpoint = base.path.endsWith('/api/lyrics')
          ? base
          : base.replace(
              path:
                  '${base.path}${base.path.endsWith('/') ? '' : '/'}api/lyrics',
            );
      final uri = endpoint.replace(
        queryParameters: {
          ...endpoint.queryParameters,
          'artist': artist,
          'title': title,
          if (track.durationMs > 0)
            'duration': (track.durationMs / 1000).round().toString(),
        },
      );
      final response = await _client
          .get(uri, headers: const {'User-Agent': 'Audenic-Music/1.0'})
          .timeout(const Duration(seconds: 6));
      final contacted = response.statusCode < 500 && response.statusCode != 429;
      if (response.statusCode != 200) {
        return LyricsFallbackResponse(
          source: 'Genius',
          contacted: contacted,
        );
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return const LyricsFallbackResponse(
          source: 'Genius',
          contacted: true,
        );
      }
      final raw = (decoded['syncedLyrics'] ?? decoded['lrc'] ?? decoded['lyrics'])
          as String?;
      final source = decoded['source'] is String
          ? decoded['source'] as String
          : 'Genius';
      if (raw == null || raw.trim().isEmpty) {
        return LyricsFallbackResponse(source: source, contacted: true);
      }
      return LyricsFallbackResponse(
        source: source,
        contacted: true,
        raw: raw.trim(),
      );
    } catch (_) {
      return const LyricsFallbackResponse(
        source: 'Genius',
        contacted: false,
      );
    }
  }

  static String _cleanTitle(String title) {
    var value = title
        .replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '')
        .trim();
    if (value.isEmpty) value = title.trim();
    return value;
  }

  static String _primaryArtist(String artist) {
    if (artist == 'Unknown Artist') return '';
    final first = artist
        .split(
          RegExp(
            r'\s*(?:;|/|,|&|\sx\s|\sfeat\.?\s|\sft\.?\s|\swith\s)\s*',
            caseSensitive: false,
          ),
        )
        .first
        .trim();
    return first.isEmpty ? artist.trim() : first;
  }
}
