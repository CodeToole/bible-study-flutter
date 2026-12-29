import 'dart:convert';

enum TeachSlideKind {
  welcome,
  scripture,
  point,
  media,
  callToAction,
  blank,
}

/// A single presentation slide in Teach Mode.
class TeachSlide {
  final String id;
  final TeachSlideKind kind;
  final String title;
  final String body;
  final String reference;
  final String url;

  const TeachSlide({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.reference = '',
    this.url = '',
  });

  TeachSlide copyWith({
    String? id,
    TeachSlideKind? kind,
    String? title,
    String? body,
    String? reference,
    String? url,
  }) {
    return TeachSlide(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      body: body ?? this.body,
      reference: reference ?? this.reference,
      url: url ?? this.url,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'body': body,
        'reference': reference,
        if (url.isNotEmpty) 'url': url,
      };

  factory TeachSlide.fromJson(Map<String, dynamic> json) {
    final kindStr = (json['kind'] ?? 'point') as String;
    final kind = TeachSlideKind.values.firstWhere(
      (k) => k.name == kindStr,
      orElse: () => TeachSlideKind.point,
    );
    return TeachSlide(
      id: (json['id'] ?? '') as String,
      kind: kind,
      title: (json['title'] ?? '') as String,
      body: (json['body'] ?? '') as String,
      reference: (json['reference'] ?? '') as String,
      url: (json['url'] ?? '') as String,
    );
  }

  static String encodeList(List<TeachSlide> slides) =>
      jsonEncode(slides.map((s) => s.toJson()).toList());

  static List<TeachSlide> decodeList(String raw) {
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(TeachSlide.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }
}
