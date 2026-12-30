/// Models for the open Radio Browser directory (https://www.radio-browser.info/)
/// used by Audenic's Explore Online free radio.
class RadioStation {
  const RadioStation({
    required this.id,
    required this.name,
    required this.streamUrl,
    this.homepage,
    this.favicon,
    this.tags = const [],
    this.country,
    this.countryCode,
    this.state,
    this.language,
    this.bitrate = 0,
    this.codec,
    this.votes = 0,
    this.clickCount = 0,
    this.isHttps = false,
    this.lastCheckOk = true,
  });

  final String id;
  final String name;
  final String streamUrl;
  final String? homepage;
  final String? favicon;
  final List<String> tags;
  final String? country;
  final String? countryCode;
  final String? state;
  final String? language;
  final int bitrate;
  final String? codec;
  final int votes;
  final int clickCount;
  final bool isHttps;
  final bool lastCheckOk;

  static String _text(Object? value) {
    if (value == null) return '';
    return value
        .toString()
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static int _int(Object? value) =>
      int.tryParse(_text(value).replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;

  static bool _bool(Object? value) {
    if (value is bool) return value;
    return _text(value) == 'true';
  }

  static List<String> _tags(Object? value) {
    final raw = _text(value);
    if (raw.isEmpty) return const [];
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.length <= 28)
        .take(6)
        .toList();
  }

  factory RadioStation.fromJson(Map<String, dynamic> json) {
    final id = _text(json['stationuuid']);
    final resolved = _text(json['url_resolved']);
    final direct = _text(json['url']);
    final url = resolved.isNotEmpty ? resolved : direct;
    return RadioStation(
      id: id,
      name: _text(json['name']).isEmpty ? 'Unknown station' : _text(json['name']),
      streamUrl: url,
      homepage: _text(json['homepage']).isEmpty ? null : _text(json['homepage']),
      favicon: _text(json['favicon']).isEmpty ? null : _text(json['favicon']),
      tags: _tags(json['tags']),
      country: _text(json['country']).isEmpty ? null : _text(json['country']),
      countryCode: _text(json['countrycode']).isEmpty
          ? null
          : _text(json['countrycode']).toUpperCase(),
      state: _text(json['state']).isEmpty ? null : _text(json['state']),
      language: _text(json['language']).isEmpty ? null : _text(json['language']),
      bitrate: _int(json['bitrate']),
      codec: _text(json['codec']).isEmpty ? null : _text(json['codec']),
      votes: _int(json['votes']),
      clickCount: _int(json['clickcount']),
      isHttps: _bool(json['is_https']) || url.startsWith('https://'),
      lastCheckOk: json.containsKey('lastcheckok')
          ? _bool(json['lastcheckok'])
          : true,
    );
  }

  Map<String, dynamic> toJson() => {
        'stationuuid': id,
        'name': name,
        'url': streamUrl,
        'url_resolved': streamUrl,
        'homepage': homepage,
        'favicon': favicon,
        'tags': tags.join(','),
        'country': country,
        'countrycode': countryCode,
        'state': state,
        'language': language,
        'bitrate': bitrate,
        'codec': codec,
        'votes': votes,
        'clickcount': clickCount,
        'is_https': isHttps,
        'lastcheckok': lastCheckOk,
      };

  factory RadioStation.fromCache(Map<String, dynamic> json) =>
      RadioStation.fromJson(json);

  bool get hasValidStream =>
      streamUrl.startsWith('http://') || streamUrl.startsWith('https://');

  String get displayName => name.length > 44 ? '${name.substring(0, 43)}…' : name;

  String get genreLabel {
    if (tags.isEmpty) return 'Live radio';
    final clean = tags
        .where((t) => t.toLowerCase() != 'streaming' && t.length > 1)
        .take(2)
        .join(' · ');
    return clean.isEmpty ? 'Live radio' : clean;
  }

  String get locationLabel {
    final parts = [
      if (state != null && state!.isNotEmpty) state,
      country,
    ].whereType<String>().toList();
    return parts.join(', ');
  }

  String? get qualityLabel {
    if (bitrate > 0) return '$bitrate kbps';
    return codec;
  }

  String get initials {
    final words = name
        .replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'FM';
    if (words.length == 1) {
      final word = words.first;
      return word.substring(0, word.length > 2 ? 2 : 1).toUpperCase();
    }
    final first = words[0];
    final second = words[1];
    final a = first.length > 1 ? first[1] : first[0];
    final b = second[0];
    return '$a$b'.toUpperCase();
  }

  RadioStation copyWith({
    String? id,
    String? name,
    String? streamUrl,
    String? homepage,
    String? favicon,
    List<String>? tags,
    String? country,
    String? countryCode,
    String? state,
    String? language,
    int? bitrate,
    String? codec,
    int? votes,
    int? clickCount,
    bool? isHttps,
    bool? lastCheckOk,
  }) =>
      RadioStation(
        id: id ?? this.id,
        name: name ?? this.name,
        streamUrl: streamUrl ?? this.streamUrl,
        homepage: homepage ?? this.homepage,
        favicon: favicon ?? this.favicon,
        tags: tags ?? this.tags,
        country: country ?? this.country,
        countryCode: countryCode ?? this.countryCode,
        state: state ?? this.state,
        language: language ?? this.language,
        bitrate: bitrate ?? this.bitrate,
        codec: codec ?? this.codec,
        votes: votes ?? this.votes,
        clickCount: clickCount ?? this.clickCount,
        isHttps: isHttps ?? this.isHttps,
        lastCheckOk: lastCheckOk ?? this.lastCheckOk,
      );

  @override
  bool operator ==(Object other) =>
      other is RadioStation && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

class RadioTag {
  const RadioTag({required this.name, required this.stationCount});

  final String name;
  final int stationCount;

  factory RadioTag.fromJson(Map<String, dynamic> json) {
    final name = RadioStation._text(json['name']);
    return RadioTag(
      name: name,
      stationCount: RadioStation._int(json['stationcount']),
    );
  }
}

class RadioCountry {
  const RadioCountry({
    required this.name,
    required this.code,
    required this.stationCount,
  });

  final String name;
  final String code;
  final int stationCount;

  factory RadioCountry.fromJson(Map<String, dynamic> json) => RadioCountry(
        name: RadioStation._text(json['name']),
        code: RadioStation._text(json['iso_3166_1']).toUpperCase(),
        stationCount: RadioStation._int(json['stationcount']),
      );
}
