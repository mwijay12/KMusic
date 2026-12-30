import 'dart:io';

import 'package:audenic/models/video_short.dart';
import 'package:audenic/services/storage_service.dart';
import 'package:audenic/services/video_short_scanner.dart';
import 'package:audenic/state/shorts_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeScanner extends VideoShortScanner {
  _FakeScanner(this.directory, this.result) : super(probe: (_) async => null);

  final String directory;
  final List<VideoShort> result;

  @override
  Future<List<String>> existingDefaultDirectories() async => [directory];

  @override
  Future<List<VideoShort>> scanDirectories(
    List<String> directoryPaths,
    List<VideoShort> indexed,
  ) async => result;
}

void main() {
  test('video model keeps only genuinely vertical videos', () {
    VideoShort make(int width, int height) => VideoShort(
      id: '$width-$height',
      filePath: '/storage/emulated/0/Movies/$width-$height.mp4',
      title: 'Clip',
      width: width,
      height: height,
      durationMs: 65000,
      fileSizeBytes: 100,
      scannedModifiedUs: 1,
      dateAdded: DateTime(2026),
      folderPath: '/storage/emulated/0/Movies',
    );
    expect(make(1080, 1920).isVertical, isTrue);
    expect(make(1920, 1080).isVertical, isFalse);
    expect(make(1080, 1080).isVertical, isFalse);
    expect(make(1080, 1920).durationLabel, '1:05');
    expect(
      VideoShort.fromJson(make(1080, 1920).toJson()).filePath,
      make(1080, 1920).filePath,
    );
  });

  test('directory scanner filters landscape and reuses unchanged metadata', () async {
    final dir = await Directory.systemTemp.createTemp('audenic_shorts_scan_');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    for (final name in ['vertical.MP4', 'landscape.mp4', 'notes.txt']) {
      await File('${dir.path}/$name').writeAsBytes([1, 2, 3]);
    }
    final probes = <String>[];
    final scanner = VideoShortScanner(
      probe: (path) async {
        probes.add(path);
        final vertical = path.toLowerCase().contains('vertical');
        return VideoMetadata(
          width: vertical ? 1080 : 1920,
          height: vertical ? 1920 : 1080,
          durationMs: 12000,
        );
      },
    );
    final first = await scanner.scanDirectories([dir.path], const []);
    expect(first, hasLength(1));
    expect(first.single.filePath, endsWith('vertical.MP4'));
    expect(first.single.isVertical, isTrue);
    expect(probes, hasLength(2));

    final second = await scanner.scanDirectories([dir.path], first);
    expect(second.single.id, first.single.id);
    expect(probes, hasLength(2));
  });

  test('ShortsController scans, persists, reloads, and removes local videos', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dir = await Directory.systemTemp.createTemp('audenic_shorts_store_');
    final storage = StorageService(prefs, dir);
    final video = VideoShort(
      id: VideoShort.hashPath('${dir.path}/vertical.mp4'),
      filePath: '${dir.path}/vertical.mp4',
      title: 'vertical',
      width: 1080,
      height: 1920,
      durationMs: 1000,
      fileSizeBytes: 10,
      scannedModifiedUs: 1,
      dateAdded: DateTime(2026),
      folderPath: dir.path,
    );
    final controller = ShortsController(
      storage: storage,
      scanner: _FakeScanner(dir.path, [video]),
    );
    addTearDown(() async {
      controller.dispose();
      await storage.waitForCleanup();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    await controller.initialize();
    expect(await controller.scanDeviceVideos(), 1);
    expect(controller.videos.single.id, video.id);

    final reloaded = ShortsController(
      storage: storage,
      scanner: _FakeScanner(dir.path, const []),
    );
    addTearDown(reloaded.dispose);
    await reloaded.initialize();
    expect(reloaded.videos.single.filePath, video.filePath);

    await reloaded.removeVideo(reloaded.videos.single);
    expect(reloaded.videos, isEmpty);
    final afterRemoval = ShortsController(
      storage: storage,
      scanner: _FakeScanner(dir.path, const []),
    );
    addTearDown(afterRemoval.dispose);
    await afterRemoval.initialize();
    expect(afterRemoval.videos, isEmpty);
  });
}
