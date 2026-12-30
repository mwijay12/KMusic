import 'package:path/path.dart' as p;

/// Video containers that can be opened by the local video player.
const List<String> kSupportedVideoExtensions = [
  'mp4',
  'm4v',
  'mov',
  'webm',
  'mkv',
];

/// A local vertical video discovered independently from the audio library.
class VideoShort {
  const VideoShort({
    required this.id,
    required this.filePath,
    required this.title,
    required this.width,
    required this.height,
    required this.durationMs,
    required this.fileSizeBytes,
    required this.scannedModifiedUs,
    required this.dateAdded,
    required this.folderPath,
  });

  final String id;
  final String filePath;
  final String title;
  final int width;
  final int height;
  final int durationMs;
  final int fileSizeBytes;
  final int scannedModifiedUs;
  final DateTime dateAdded;
  final String folderPath;

  bool get isVertical => width > 0 && height > width;
  double get aspectRatio => width > 0 && height > 0 ? width / height : 9 / 16;
  String get format => p.extension(filePath).replaceFirst('.', '').toUpperCase();

  String get durationLabel {
    if (durationMs <= 0) return '';
    final seconds = durationMs ~/ 1000;
    final minutes = seconds ~/ 60;
    final remainder = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remainder';
  }

  VideoShort copyWith({
    int? width,
    int? height,
    int? durationMs,
    int? fileSizeBytes,
    int? scannedModifiedUs,
    DateTime? dateAdded,
  }) => VideoShort(
    id: id,
    filePath: filePath,
    title: title,
    width: width ?? this.width,
    height: height ?? this.height,
    durationMs: durationMs ?? this.durationMs,
    fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    scannedModifiedUs: scannedModifiedUs ?? this.scannedModifiedUs,
    dateAdded: dateAdded ?? this.dateAdded,
    folderPath: folderPath,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'filePath': filePath,
    'title': title,
    'width': width,
    'height': height,
    'durationMs': durationMs,
    'fileSizeBytes': fileSizeBytes,
    'scannedModifiedUs': scannedModifiedUs,
    'dateAddedMs': dateAdded.millisecondsSinceEpoch,
    'folderPath': folderPath,
  };

  factory VideoShort.fromJson(Map<String, dynamic> json) {
    final path = json['filePath'] as String? ?? '';
    final modifiedUs = (json['scannedModifiedUs'] as num?)?.toInt() ?? 0;
    return VideoShort(
      id: json['id'] as String? ?? hashPath(path),
      filePath: path,
      title: json['title'] as String? ?? p.basenameWithoutExtension(path),
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
      scannedModifiedUs: modifiedUs,
      dateAdded: DateTime.fromMillisecondsSinceEpoch(
        (json['dateAddedMs'] as num?)?.toInt() ?? modifiedUs ~/ 1000,
      ),
      folderPath: json['folderPath'] as String? ?? p.dirname(path),
    );
  }

  static String hashPath(String input) {
    var hash = 0xcbf29ce484222325;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
