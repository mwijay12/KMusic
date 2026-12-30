import 'dart:convert';
import 'dart:io';

import 'package:audenic/models/audio_track.dart';
import 'package:audenic/services/lyrics_fallback_service.dart';
import 'package:audenic/services/lyrics_service.dart';
import 'package:audenic/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

AudioTrack _track(Directory dir, {String id = 'fallback_song'}) => AudioTrack(
  id: id,
  filePath: '${dir.path}/$id.mp3',
  title: 'A Song (Live)',
  artist: 'First Artist; Second Artist',
  album: 'Album',
  durationMs: 200000,
  format: 'MP3',
  fileSizeBytes: 1024,
  folderPath: dir.path,
  dateAdded: DateTime(2026),
);

void main() {
  test('auxiliary providers run together and Genius stays behind its proxy', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      if (request.url.host == 'api.lyrics.ovh') {
        return http.Response(
          jsonEncode({'lyrics': 'Public provider line'}),
          200,
        );
      }
      if (request.url.host == 'lyrics.example.test') {
        expect(request.url.queryParameters['artist'], 'First Artist');
        expect(request.url.queryParameters['title'], 'A Song');
        return http.Response(
          jsonEncode({
            'syncedLyrics': '[00:02.00]Genius synced line\n',
            'source': 'Genius',
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });
    final service = LyricsFallbackService(
      client: client,
      geniusProxyUrl: 'https://lyrics.example.test',
    );
    final dir = await Directory.systemTemp.createTemp('audenic_fallback_');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final responses = await service.fetch(_track(dir));

    expect(responses, hasLength(2));
    expect(responses[0].raw, 'Public provider line');
    expect(responses[1].raw, '[00:02.00]Genius synced line\n');
    expect(responses[1].looksSynced, isTrue);
    expect(requests.map((uri) => uri.host).toSet(), {
      'api.lyrics.ovh',
      'lyrics.example.test',
    });
    expect(
      requests.singleWhere((uri) => uri.host == 'api.lyrics.ovh').pathSegments,
      ['v1', 'First Artist', 'A Song'],
    );
  });

  test('Genius plain text is cached with its source and reloads offline', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dir = await Directory.systemTemp.createTemp('audenic_genius_cache_');
    final storage = StorageService(prefs, dir);
    addTearDown(() async {
      await storage.waitForCleanup();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      if (request.url.host == 'lyrics.example.test') {
        return http.Response(
          jsonEncode({'lyrics': 'Backend lyric line', 'source': 'Genius'}),
          200,
        );
      }
      return http.Response('{}', 404);
    });
    final track = _track(dir);
    final service = LyricsService(
      storage,
      client: client,
      geniusProxyUrl: 'https://lyrics.example.test',
    );
    final document = await service.loadLyricsForTrack(track);
    expect(document?.source, 'Genius');
    expect(document?.lines.single.text, 'Backend lyric line');
    expect(requests, greaterThan(0));

    final cacheDir = await storage.lyricsCacheDir;
    expect(
      File(p.join(cacheDir.path, 'fallback_song.genius.txt')).existsSync(),
      isTrue,
    );

    var offlineRequests = 0;
    final offlineClient = MockClient((_) async {
      offlineRequests++;
      throw http.ClientException('offline');
    });
    final offlineService = LyricsService(
      storage,
      client: offlineClient,
      geniusProxyUrl: 'https://lyrics.example.test',
    );
    final cached = await offlineService.loadLyricsForTrack(track);
    expect(cached?.source, 'Genius');
    expect(cached?.lines.single.text, 'Backend lyric line');
    expect(offlineRequests, 0);
  });
}
