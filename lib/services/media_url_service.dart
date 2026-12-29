/// Parses YouTube and website URLs for Teach Mode media slides.
/// Mirrors the React Bible Study App's src/services/mediaUrl.ts.
enum MediaKind { youtube, web }

class ResolvedMedia {
  /// The URL as entered (normalized to https when no scheme was given).
  final String url;

  /// URL to load in the stage iframe (YouTube links become embed URLs).
  final String embedUrl;

  final MediaKind kind;

  /// 11-character YouTube video id when [kind] == MediaKind.youtube.
  final String? youtubeId;

  const ResolvedMedia({
    required this.url,
    required this.embedUrl,
    required this.kind,
    this.youtubeId,
  });

  /// High-quality YouTube thumbnail URL for desktop/fallback preview cards.
  String? get thumbnailUrl => youtubeId != null
      ? 'https://img.youtube.com/vi/$youtubeId/hqdefault.jpg'
      : null;
}

class MediaUrlService {
  MediaUrlService._();

  static const String placeholderUrl = 'https://www.youtube.com/';

  static const Set<String> _youtubeHosts = {
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'youtube-nocookie.com',
    'www.youtube-nocookie.com',
  };

  static final RegExp _videoIdRe = RegExp(r'^[A-Za-z0-9_-]{11}$');
  static final RegExp _schemeRe = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:');
  static final RegExp _digitsOnlyRe = RegExp(r'^\d+$');
  static final RegExp _hmsRe = RegExp(r'^(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?$');

  /// Parse YouTube start times such as "90", "90s", "1m30s", "1h2m3s".
  static int? parseStartSeconds(String? value) {
    if (value == null) return null;
    final raw = value.trim().toLowerCase();
    if (raw.isEmpty) return null;
    if (_digitsOnlyRe.hasMatch(raw)) {
      return int.tryParse(raw);
    }
    final match = _hmsRe.firstMatch(raw);
    if (match == null) return null;
    final hStr = match.group(1);
    final mStr = match.group(2);
    final sStr = match.group(3);
    if (hStr == null && mStr == null && sStr == null) return null;
    final h = int.tryParse(hStr ?? '0') ?? 0;
    final m = int.tryParse(mStr ?? '0') ?? 0;
    final s = int.tryParse(sStr ?? '0') ?? 0;
    return h * 3600 + m * 60 + s;
  }

  static String? _extractYoutubeId(Uri parsed) {
    final host = parsed.host.toLowerCase();
    final parts = parsed.pathSegments.where((p) => p.isNotEmpty).toList();
    if (host == 'youtu.be' || host == 'www.youtu.be') {
      if (parts.isNotEmpty && _videoIdRe.hasMatch(parts[0])) {
        return parts[0];
      }
      return null;
    }
    if (!_youtubeHosts.contains(host)) return null;
    if (parts.isNotEmpty && parts[0] == 'watch') {
      final id = parsed.queryParameters['v'];
      if (id != null && _videoIdRe.hasMatch(id)) return id;
      return null;
    }
    if (parts.length >= 2 &&
        (parts[0] == 'shorts' ||
            parts[0] == 'live' ||
            parts[0] == 'embed' ||
            parts[0] == 'v')) {
      if (_videoIdRe.hasMatch(parts[1])) return parts[1];
    }
    return null;
  }

  /// Turn a teacher-entered address into something the stage can show.
  /// Returns null for empty input or anything that is not an http(s) URL.
  static ResolvedMedia? resolveMediaUrl(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;
    final withScheme =
        _schemeRe.hasMatch(trimmed) ? trimmed : 'https://$trimmed';
    final parsed = Uri.tryParse(withScheme);
    if (parsed == null) return null;
    if (parsed.scheme != 'https' && parsed.scheme != 'http') return null;
    final host = parsed.host.toLowerCase();
    if (host.isEmpty) return null;
    if (!host.contains('.') && host != 'localhost') return null;

    final id = _extractYoutubeId(parsed);
    if (id != null) {
      final startParam =
          parsed.queryParameters['t'] ?? parsed.queryParameters['start'];
      final start = parseStartSeconds(startParam);
      final queryParams = <String, String>{'rel': '0'};
      if (start != null && start > 0) {
        queryParams['start'] = '$start';
      }
      final embed = Uri.https(
        'www.youtube.com',
        '/embed/$id',
        queryParams,
      );
      return ResolvedMedia(
        url: parsed.toString(),
        embedUrl: embed.toString(),
        kind: MediaKind.youtube,
        youtubeId: id,
      );
    }

    return ResolvedMedia(
      url: parsed.toString(),
      embedUrl: parsed.toString(),
      kind: MediaKind.web,
    );
  }
}
