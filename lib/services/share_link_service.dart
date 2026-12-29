import 'package:flutter/foundation.dart';
import '../models/verse.dart';
import 'bible_service.dart';

/// Standard USFM / Paratext 66-book codes, 1-indexed (1 = Genesis .. 66 = Revelation).
/// Matches the React Bible Study App (src/services/shareLinks.ts).
class ShareLinkService {
  ShareLinkService._();

  static const String defaultWebOrigin = 'https://bible-study-app-74105.web.app';
  static const String sharePathPrefix = '/bible/';

  static const List<String> usfmBookCodes = [
    'GEN', 'EXO', 'LEV', 'NUM', 'DEU', 'JOS', 'JDG', 'RUT', '1SA', '2SA',
    '1KI', '2KI', '1CH', '2CH', 'EZR', 'NEH', 'EST', 'JOB', 'PSA', 'PRO',
    'ECC', 'SNG', 'ISA', 'JER', 'LAM', 'EZK', 'DAN', 'HOS', 'JOL', 'AMO',
    'OBA', 'JON', 'MIC', 'NAM', 'HAB', 'ZEP', 'HAG', 'ZEC', 'MAL',
    'MAT', 'MRK', 'LUK', 'JHN', 'ACT', 'ROM', '1CO', '2CO', 'GAL', 'EPH',
    'PHP', 'COL', '1TH', '2TH', '1TI', '2TI', 'TIT', 'PHM', 'HEB', 'JAS',
    '1PE', '2PE', '1JN', '2JN', '3JN', 'JUD', 'REV',
  ];

  static String? usfmCodeForBook(int bookNumber) {
    if (bookNumber < 1 || bookNumber > usfmBookCodes.length) return null;
    return usfmBookCodes[bookNumber - 1];
  }

  static int? bookNumberForUsfm(String code) {
    final idx = usfmBookCodes.indexOf(code.trim().toUpperCase());
    return idx >= 0 ? idx + 1 : null;
  }

  /// Returns "PRO.27.17" or "PRO.27.17-19".
  static String? shareReferenceCode({
    required int bookNumber,
    required int chapter,
    required int startVerse,
    int? endVerse,
  }) {
    final code = usfmCodeForBook(bookNumber);
    if (code == null) return null;
    final e = endVerse ?? startVerse;
    final start = startVerse <= e ? startVerse : e;
    final end = startVerse <= e ? e : startVerse;
    return start == end
        ? '$code.$chapter.$start'
        : '$code.$chapter.$start-$end';
  }

  /// Builds a clean verse share URL, e.g. https://bible-study-app-74105.web.app/bible/PRO.27.17-19
  static String? buildShareUrl({
    required int bookNumber,
    required int chapter,
    required int startVerse,
    int? endVerse,
    String? origin,
  }) {
    final ref = shareReferenceCode(
      bookNumber: bookNumber,
      chapter: chapter,
      startVerse: startVerse,
      endVerse: endVerse,
    );
    if (ref == null) return null;
    final resolvedOrigin = origin ?? _resolveOrigin();
    return '$resolvedOrigin$sharePathPrefix$ref';
  }

  static String _resolveOrigin() {
    if (kIsWeb) {
      final base = Uri.base;
      if (base.hasScheme && base.host.isNotEmpty) {
        return base.origin;
      }
    }
    return defaultWebOrigin;
  }

  /// Formats clean verse text with reference, "(KJV)", and share link.
  static String formatShareText({
    required List<Verse> verses,
    required String shareUrl,
  }) {
    if (verses.isEmpty) return shareUrl;
    final sorted = [...verses]..sort((a, b) => a.verse.compareTo(b.verse));
    final first = sorted.first;
    final last = sorted.last;
    final ref = first.verse == last.verse
        ? '${first.bookName} ${first.chapter}:${first.verse}'
        : '${first.bookName} ${first.chapter}:${first.verse}-${last.verse}';

    final body = sorted.length == 1
        ? '"${first.plainText}"'
        : sorted.map((v) => '${v.verse} ${v.plainText}').join(' ');

    return '$body\n— $ref (KJV)\n$shareUrl';
  }

  static bool isShareLinkPath(String path) {
    final cleaned = path.startsWith('#') ? path.substring(1) : path;
    return RegExp(r'^/?bible(/|$)', caseSensitive: false).hasMatch(cleaned);
  }

  /// Parses "/bible/PRO.27.17" or "/bible/PRO.27.17-19" (also supports hash paths "#/bible/...").
  static ShareLinkParseResult parseShareLink(
    String pathOrFragment, {
    BibleService? bibleService,
  }) {
    final bible = bibleService ?? BibleService.instance;
    final cleaned = pathOrFragment.startsWith('#')
        ? pathOrFragment.substring(1)
        : pathOrFragment;
    if (!isShareLinkPath(cleaned)) {
      return const ShareLinkParseResult.none();
    }

    var raw = cleaned
        .replaceFirst(RegExp(r'^/?bible/?', caseSensitive: false), '')
        .replaceFirst(RegExp(r'/+$'), '');
    try {
      raw = Uri.decodeComponent(raw);
    } catch (_) {}

    final match = RegExp(r'^([1-3]?[A-Za-z]{2,3})\.(\d{1,3})\.(\d{1,3})(?:-(\d{1,3}))?$')
        .firstMatch(raw);
    if (match == null) {
      return const ShareLinkParseResult.invalid(
        'That Bible link is not valid. Links look like /bible/PRO.27.17 or /bible/PRO.27.17-19.',
      );
    }

    final code = match.group(1)!;
    final bookNumber = bookNumberForUsfm(code);
    if (bookNumber == null) {
      return ShareLinkParseResult.invalid(
        'That Bible link uses an unknown book code (${code.toUpperCase()}).',
      );
    }

    final chapterNumber = int.parse(match.group(2)!);
    final startVerse = int.parse(match.group(3)!);
    final endVerse = match.group(4) != null ? int.parse(match.group(4)!) : startVerse;

    if (bible.isLoaded) {
      final bookInfo = bible.getBook(bookNumber);
      final verses = bible.getVerses(bookNumber, chapterNumber);
      if (verses.isEmpty) {
        return ShareLinkParseResult.invalid(
          '${bookInfo?.name ?? code} does not have a chapter $chapterNumber.',
        );
      }
      final lastVerse = verses.last.verse;
      if (startVerse < 1 ||
          startVerse > lastVerse ||
          endVerse < 1 ||
          endVerse > lastVerse) {
        return ShareLinkParseResult.invalid(
          '${bookInfo?.name ?? code} $chapterNumber does not have that verse. It has verses 1–$lastVerse.',
        );
      }
    }

    return ShareLinkParseResult.ok(
      bookNumber: bookNumber,
      chapter: chapterNumber,
      startVerse: startVerse <= endVerse ? startVerse : endVerse,
      endVerse: startVerse <= endVerse ? endVerse : startVerse,
    );
  }
}

enum ShareLinkStatus { none, invalid, ok }

class ShareLinkParseResult {
  final ShareLinkStatus status;
  final String? errorMessage;
  final int? bookNumber;
  final int? chapter;
  final int? startVerse;
  final int? endVerse;

  const ShareLinkParseResult.none()
      : status = ShareLinkStatus.none,
        errorMessage = null,
        bookNumber = null,
        chapter = null,
        startVerse = null,
        endVerse = null;

  const ShareLinkParseResult.invalid(this.errorMessage)
      : status = ShareLinkStatus.invalid,
        bookNumber = null,
        chapter = null,
        startVerse = null,
        endVerse = null;

  const ShareLinkParseResult.ok({
    required this.bookNumber,
    required this.chapter,
    required this.startVerse,
    required this.endVerse,
  })  : status = ShareLinkStatus.ok,
        errorMessage = null;
}
