import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:video_player/video_player.dart';

import '../models/video_short.dart';

class VideoMetadata {
  const VideoMetadata({
    required this.width,
    required this.height,
    required this.durationMs,
  });

  final int width;
  final int height;
  final int durationMs;
}

typedef VideoMetadataProbe = Future<VideoMetadata?> Function(String path);

class _VideoProbeCacheEntry {
  const _VideoProbeCacheEntry({
    required this.sizeBytes,
    required this.modifiedUs,
    required this.video,
  });

  final int sizeBytes;
  final int modifiedUs;
  final VideoShort? video;
}

/// Discovers local video files without mixing them into the audio index.
/// Directory walking runs on a worker isolate; only changed files need a
/// metadata probe, which keeps repeat scans cheap on high-end phones.
class VideoShortScanner {
  VideoShortScanner({VideoMetadataProbe? probe})
    : _probe = probe ?? _probeVideo;

  final VideoMetadataProbe _probe;
  final Map<String, _VideoProbeCacheEntry> _probeCache = {};
  static const MethodChannel _channel = MethodChannel(
    'com.audenic.player/media_scanner',
  );
  static const int _probeConcurrency = 3;
  static const int _maxFilesPerScan = 1200;

  static const List<String> _defaultVideoSubdirs = [
    'Download',
    'Downloads',
    'Movies',
    'Videos',
    'Video',
    'DCIM/Camera',
  ];

  static const Set<String> _skippedDirectories = {
    'android',
    'lost+found',
    'system volume information',
  };

  Future<bool> hasVideoPermission() async {
    if (!Platform.isAndroid) return true;
    for (final permission in [
      Permission.videos,
      Permission.storage,
      Permission.manageExternalStorage,
    ]) {
      if ((await permission.status).isGranted) return true;
    }
    return false;
  }

  Future<bool> ensureVideoPermission() async {
    if (!Platform.isAndroid) return true;
    if (await hasVideoPermission()) return true;

    await Permission.videos.request();
    if (await hasVideoPermission()) return true;
    await Permission.storage.request();
    if (await hasVideoPermission()) return true;

    // Scanning shared video folders on Android 11+ may require all-files
    // access. Import through SAF remains available without this permission.
    return (await Permission.manageExternalStorage.request()).isGranted;
  }

  Future<List<String>> existingDefaultDirectories() async {
    if (!Platform.isAndroid) return [];
    final directories = <String>{};
    const root = '/storage/emulated/0';
    for (final subdir in _defaultVideoSubdirs) {
      final candidate = '$root/$subdir';
      if (await Directory(candidate).exists()) directories.add(candidate);
    }

    // Include mounted removable volumes when their video folders are visible.
    try {
      final external = await getExternalStorageDirectories();
      for (final dir in external ?? const <Directory>[]) {
        final path = dir.path;
        final androidIndex = path.indexOf('/Android/');
        if (androidIndex <= 0) continue;
        final volumeRoot = path.substring(0, androidIndex);
        for (final subdir in _defaultVideoSubdirs) {
          final candidate = '$volumeRoot/$subdir';
          if (await Directory(candidate).exists()) {
            directories.add(candidate);
          }
        }
      }
    } catch (_) {}
    return directories.toList();
  }

  Future<List<VideoShort>> scanDirectories(
    List<String> directoryPaths,
    List<VideoShort> indexed,
  ) async {
    final snapshots = await Isolate.run(
      () => _discoverSnapshots(directoryPaths),
    );
    return _scanSnapshots(snapshots, indexed);
  }

  Future<List<VideoShort>> importFiles() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: kSupportedVideoExtensions,
      androidOptions: const FilePickerAndroidOptions(),
    );
    if (picked.isEmpty) return [];

    final snapshots = <Map<String, Object?>>[];
    final seen = <String>{};
    for (final file in picked) {
      var path = file.path;
      if (Platform.isAndroid && file is AndroidPlatformFile) {
        final uri = file.safHandle?.uri;
        if (uri != null) {
          final resolved = await _channel.invokeMethod<String>(
            'resolveAudioPath',
            {'uri': uri.toString()},
          );
          if (resolved != null && await File(resolved).exists()) {
            path = resolved;
          }
        }
      }
      if (path == null ||
          !kSupportedVideoExtensions.contains(
            p.extension(path).toLowerCase().replaceFirst('.', ''),
          ) ||
          !seen.add(path)) {
        continue;
      }
      final snapshot = await _snapshotForFile(File(path));
      if (snapshot != null) snapshots.add(snapshot);
    }
    return _scanSnapshots(snapshots, const []);
  }

  Future<List<VideoShort>> _scanSnapshots(
    List<Map<String, Object?>> snapshots,
    List<VideoShort> indexed,
  ) async {
    final existingByPath = {for (final video in indexed) video.filePath: video};
    final result = <VideoShort>[];
    final pending = <Map<String, Object?>>[];

    for (final snapshot in snapshots) {
      final path = snapshot['path'] as String? ?? '';
      final previous = existingByPath[path];
      if (previous != null &&
          previous.fileSizeBytes == snapshot['size'] &&
          previous.scannedModifiedUs == snapshot['modifiedUs'] &&
          previous.width > 0 &&
          previous.height > 0) {
        if (previous.isVertical) result.add(previous);
        continue;
      }
      pending.add(snapshot);
    }

    for (var start = 0; start < pending.length; start += _probeConcurrency) {
      final next = start + _probeConcurrency;
      final end = next < pending.length ? next : pending.length;
      final batch = pending.sublist(start, end);
      final probed = await Future.wait(
        batch.map(_shortFromSnapshot),
      );
      result.addAll(probed.whereType<VideoShort>());
      // Yield between small batches so a large Downloads folder does not
      // monopolize the UI isolate.
      if (end < pending.length) await Future<void>.delayed(Duration.zero);
    }
    return result;
  }

  Future<VideoShort?> _shortFromSnapshot(
    Map<String, Object?> snapshot,
  ) async {
    final path = snapshot['path'] as String? ?? '';
    if (path.isEmpty) return null;
    final modifiedUs = (snapshot['modifiedUs'] as num?)?.toInt() ?? 0;
    final size = (snapshot['size'] as num?)?.toInt() ?? 0;
    final cached = _probeCache[path];
    if (cached != null &&
        cached.sizeBytes == size &&
        cached.modifiedUs == modifiedUs) {
      // A cached null means a valid landscape/square video was already
      // rejected, so repeat scans do not probe it again.
      return cached.video;
    }

    VideoMetadata? metadata;
    try {
      metadata = await _probe(path).timeout(const Duration(seconds: 6));
    } catch (_) {
      return null;
    }
    if (metadata == null || metadata.width <= 0 || metadata.height <= 0) {
      // Do not cache transient decoder/probe failures; a later scan may retry.
      return null;
    }

    // Square and landscape videos are intentionally excluded from Reels, but
    // their valid metadata is cached to keep subsequent scans inexpensive.
    final video = metadata.height <= metadata.width
        ? null
        : VideoShort(
            id: VideoShort.hashPath(path),
            filePath: path,
            title: p.basenameWithoutExtension(path),
            width: metadata.width,
            height: metadata.height,
            durationMs: metadata.durationMs,
            fileSizeBytes: size,
            scannedModifiedUs: modifiedUs,
            dateAdded: DateTime.fromMillisecondsSinceEpoch(modifiedUs ~/ 1000),
            folderPath: p.dirname(path),
          );
    _probeCache[path] = _VideoProbeCacheEntry(
      sizeBytes: size,
      modifiedUs: modifiedUs,
      video: video,
    );
    if (_probeCache.length > _maxFilesPerScan) {
      _probeCache.remove(_probeCache.keys.first);
    }
    return video;
  }

  static Future<Map<String, Object?>?> _snapshotForFile(File file) async {
    try {
      if (!await file.exists()) return null;
      final stat = await file.stat();
      if (stat.type != FileSystemEntityType.file) return null;
      return {
        'path': file.path,
        'size': stat.size,
        'modifiedUs': stat.modified.microsecondsSinceEpoch,
      };
    } catch (_) {
      return null;
    }
  }

  static List<Map<String, Object?>> _discoverSnapshots(
    List<String> directoryPaths,
  ) {
    final snapshots = <Map<String, Object?>>[];
    final seen = <String>{};

    void walk(Directory directory, int depth) {
      if (depth > 8) return;
      try {
        for (final entity in directory.listSync(followLinks: false)) {
          if (snapshots.length >= _maxFilesPerScan) return;
          if (entity is File) {
            final extension = p
                .extension(entity.path)
                .toLowerCase()
                .replaceFirst('.', '');
            if (!kSupportedVideoExtensions.contains(extension)) continue;
            final path = p.normalize(entity.path);
            if (!seen.add(path)) continue;
            try {
              final stat = entity.statSync();
              if (stat.type != FileSystemEntityType.file) continue;
              snapshots.add({
                'path': path,
                'size': stat.size,
                'modifiedUs': stat.modified.microsecondsSinceEpoch,
              });
            } catch (_) {}
          } else if (entity is Directory) {
            final name = p.basename(entity.path).toLowerCase();
            if (name.startsWith('.') || _skippedDirectories.contains(name)) {
              continue;
            }
            walk(entity, depth + 1);
          }
        }
      } catch (_) {
        // One unreadable folder must not hide the rest of the library.
      }
    }

    for (final path in directoryPaths) {
      final directory = Directory(path);
      if (directory.existsSync()) walk(directory, 0);
      if (snapshots.length >= _maxFilesPerScan) break;
    }
    return snapshots;
  }

  static Future<VideoMetadata?> _probeVideo(String path) async {
    if (Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
          'probeVideo',
          {'path': path},
        );
        if (raw != null) {
          return VideoMetadata(
            width: (raw['width'] as num?)?.toInt() ?? 0,
            height: (raw['height'] as num?)?.toInt() ?? 0,
            durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
          );
        }
      } on PlatformException {
        // Fall through to video_player for codecs unknown to the native probe.
      } on MissingPluginException {
        // Fall through for non-Android test hosts.
      }
    }

    final controller = VideoPlayerController.file(
      File(path),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await controller.initialize().timeout(const Duration(seconds: 8));
      final value = controller.value;
      if (!value.isInitialized || value.hasError) return null;
      return VideoMetadata(
        width: value.size.width.round(),
        height: value.size.height.round(),
        durationMs: value.duration.inMilliseconds,
      );
    } catch (_) {
      return null;
    } finally {
      try {
        await controller.dispose();
      } catch (_) {}
    }
  }
}
