import 'dart:convert';

/// Represents a saved Scripture bookmark (separate from highlights and notes).
/// Supports a single verse or a continuous verse range within a chapter.
class Bookmark {
  final String id;
  final int book;
  final String bookName;
  final int chapter;
  final int startVerse;
  final int endVerse;
  final String label;
  final DateTime createdAt;

  const Bookmark({
    required this.id,
    required this.book,
    required this.bookName,
    required this.chapter,
    required this.startVerse,
    required this.endVerse,
    this.label = '',
    required this.createdAt,
  });

  /// Canonical human-readable reference, e.g. "Proverbs 27:17" or "Proverbs 27:17-19".
  String get reference {
    final s = startVerse <= endVerse ? startVerse : endVerse;
    final e = startVerse <= endVerse ? endVerse : startVerse;
    return s == e ? '$bookName $chapter:$s' : '$bookName $chapter:$s-$e';
  }

  bool containsVerse(int b, int ch, int v) {
    if (b != book || ch != chapter) return false;
    final s = startVerse <= endVerse ? startVerse : endVerse;
    final e = startVerse <= endVerse ? endVerse : startVerse;
    return v >= s && v <= e;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'book': book,
        'bookName': bookName,
        'chapter': chapter,
        'startVerse': startVerse,
        'endVerse': endVerse,
        'label': label,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Bookmark.fromJson(Map<String, dynamic> json) {
    final start = (json['startVerse'] as num?)?.toInt() ?? 1;
    final end = (json['endVerse'] as num?)?.toInt() ?? start;
    return Bookmark(
      id: (json['id'] ?? '') as String,
      book: (json['book'] as num?)?.toInt() ?? 1,
      bookName: (json['bookName'] ?? '') as String,
      chapter: (json['chapter'] as num?)?.toInt() ?? 1,
      startVerse: start,
      endVerse: end,
      label: (json['label'] ?? '') as String,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
          DateTime.now(),
    );
  }

  static String encodeList(List<Bookmark> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<Bookmark> decodeList(String raw) {
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(Bookmark.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }
}
