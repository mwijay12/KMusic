import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/video_short.dart';
import '../services/storage_service.dart';
import '../services/video_short_scanner.dart';

/// Owns the local vertical-video index separately from audio playback state.
class ShortsController extends ChangeNotifier {
  ShortsController({
    required StorageService storage,
    VideoShortScanner? scanner,
  }) : _storage = storage,
       _scanner = scanner ?? VideoShortScanner();

  final StorageService _storage;
  final VideoShortScanner _scanner;

  List<VideoShort> _videos = const [];
  bool _initialized = false;
  bool _isScanning = false;
  bool _isImporting = false;
  String? _errorMessage;

  List<VideoShort> get videos => List.unmodifiable(_videos);
  bool get isInitialized => _initialized;
  bool get isScanning => _isScanning;
  bool get isImporting => _isImporting;
  bool get isBusy => _isScanning || _isImporting;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    if (_initialized) return;
    _videos = await _storage.loadShorts();
    _initialized = true;
    notifyListeners();
  }

  /// Scans only when permission was already granted. This is suitable for
  /// opening the Shorts tab without unexpectedly displaying a permission dialog.
  Future<void> refreshIfNeeded() async {
    await initialize();
    if (_videos.isNotEmpty || isBusy) return;
    if (!await _scanner.hasVideoPermission()) return;
    await scanDeviceVideos(silent: true);
  }

  Future<int> scanDeviceVideos({bool silent = false}) async {
    if (isBusy) return 0;
    if (silent) {
      if (!await _scanner.hasVideoPermission()) return 0;
    } else if (!await _scanner.ensureVideoPermission()) {
      _errorMessage = 'Video storage permission is required to scan folders.';
      notifyListeners();
      return -1;
    }

    _isScanning = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final directories = await _scanner.existingDefaultDirectories();
      if (directories.isEmpty) {
        _isScanning = false;
        notifyListeners();
        return 0;
      }
      final scanned = await _scanner.scanDirectories(directories, _videos);
      final oldPaths = _videos.map((video) => video.filePath).toSet();
      final scannedPaths = scanned.map((video) => video.filePath).toSet();
      _videos = _videos
          .where(
            (video) =>
                scannedPaths.contains(video.filePath) ||
                !directories.any(
                  (directory) =>
                      p.equals(directory, video.filePath) ||
                      p.isWithin(directory, video.filePath),
                ),
          )
          .toList()
        ..addAll(scanned);
      _sortAndFilter();
      await _storage.saveShorts(_videos);
      _isScanning = false;
      notifyListeners();
      return scanned.where((video) => !oldPaths.contains(video.filePath)).length;
    } catch (_) {
      _isScanning = false;
      _errorMessage = 'Could not scan vertical videos.';
      notifyListeners();
      return -1;
    }
  }

  Future<int> importVideos() async {
    if (isBusy) return 0;
    _isImporting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final imported = await _scanner.importFiles();
      if (imported.isEmpty) {
        _isImporting = false;
        notifyListeners();
        return 0;
      }
      final byPath = {for (final video in _videos) video.filePath: video};
      var added = 0;
      for (final video in imported) {
        if (!byPath.containsKey(video.filePath)) added++;
        byPath[video.filePath] = video;
      }
      _videos = byPath.values.toList();
      _sortAndFilter();
      await _storage.saveShorts(_videos);
      _isImporting = false;
      notifyListeners();
      return added;
    } catch (_) {
      _isImporting = false;
      _errorMessage = 'Could not import vertical videos.';
      notifyListeners();
      return -1;
    }
  }

  Future<void> removeVideo(VideoShort video) async {
    _videos = _videos.where((item) => item.id != video.id).toList();
    await _storage.saveShorts(_videos);
    notifyListeners();
  }

  void _sortAndFilter() {
    _videos = _videos.where((video) => video.isVertical).toList()
      ..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
  }
}
