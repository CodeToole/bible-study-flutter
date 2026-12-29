import 'package:bible_study_app/models/teach_slide.dart';
import 'package:bible_study_app/services/media_url_service.dart';
import 'package:bible_study_app/services/storage_service.dart';
import 'package:bible_study_app/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MediaUrlService.resolveMediaUrl', () {
    const id = 'dQw4w9WgXcQ';

    test('parses standard youtube.com/watch?v= URL', () {
      final res = MediaUrlService.resolveMediaUrl(
        'https://www.youtube.com/watch?v=$id',
      );
      expect(res, isNotNull);
      expect(res!.kind, MediaKind.youtube);
      expect(res.youtubeId, id);
      expect(res.embedUrl, 'https://www.youtube.com/embed/$id?rel=0');
      expect(
        res.thumbnailUrl,
        'https://img.youtube.com/vi/$id/hqdefault.jpg',
      );
    });

    test('parses youtu.be short link with start time', () {
      final res = MediaUrlService.resolveMediaUrl(
        'https://youtu.be/$id?t=1m30s',
      );
      expect(res, isNotNull);
      expect(res!.kind, MediaKind.youtube);
      expect(res.embedUrl, 'https://www.youtube.com/embed/$id?rel=0&start=90');
    });

    test('parses shorts, live, embed, and /v/ URLs', () {
      for (final path in ['shorts', 'live', 'embed', 'v']) {
        final res = MediaUrlService.resolveMediaUrl(
          'https://www.youtube.com/$path/$id',
        );
        expect(res, isNotNull, reason: 'Failed for /$path/');
        expect(res!.kind, MediaKind.youtube);
        expect(res.youtubeId, id);
        expect(res.embedUrl, 'https://www.youtube.com/embed/$id?rel=0');
      }
    });

    test('parses mobile and youtube-nocookie hosts', () {
      final m = MediaUrlService.resolveMediaUrl(
        'https://m.youtube.com/watch?v=$id&t=90s',
      );
      expect(m!.kind, MediaKind.youtube);
      expect(m.embedUrl, 'https://www.youtube.com/embed/$id?rel=0&start=90');

      final nc = MediaUrlService.resolveMediaUrl(
        'https://www.youtube-nocookie.com/embed/$id?start=1h2m3s',
      );
      expect(nc!.kind, MediaKind.youtube);
      expect(nc.embedUrl, 'https://www.youtube.com/embed/$id?rel=0&start=3723');
    });

    test('parses numeric start seconds without unit', () {
      final res = MediaUrlService.resolveMediaUrl(
        'https://www.youtube.com/watch?v=$id&t=45',
      );
      expect(res!.embedUrl, 'https://www.youtube.com/embed/$id?rel=0&start=45');
    });

    test('resolves non-YouTube websites and adds https scheme when omitted', () {
      final bare = MediaUrlService.resolveMediaUrl('biblehub.com/john/3-16.htm');
      expect(bare, isNotNull);
      expect(bare!.kind, MediaKind.web);
      expect(bare.url, 'https://biblehub.com/john/3-16.htm');
      expect(bare.embedUrl, 'https://biblehub.com/john/3-16.htm');
      expect(bare.thumbnailUrl, isNull);

      final httpUrl = MediaUrlService.resolveMediaUrl('http://localhost:8080/notes');
      expect(httpUrl, isNotNull);
      expect(httpUrl!.kind, MediaKind.web);
    });

    test('rejects empty, non-http schemes, and invalid hosts', () {
      expect(MediaUrlService.resolveMediaUrl(''), isNull);
      expect(MediaUrlService.resolveMediaUrl('   '), isNull);
      expect(MediaUrlService.resolveMediaUrl('javascript:alert(1)'), isNull);
      expect(MediaUrlService.resolveMediaUrl('ftp://example.com/file'), isNull);
      expect(MediaUrlService.resolveMediaUrl('notadomain'), isNull);
    });
  });

  group('TeachSlide media persistence', () {
    test('round-trips media slide with URL in JSON', () {
      const slide = TeachSlide(
        id: 'm1',
        kind: TeachSlideKind.media,
        title: 'Sermon Clip',
        body: 'Watch together',
        url: 'https://youtu.be/dQw4w9WgXcQ?t=30',
      );
      final encoded = TeachSlide.encodeList([slide]);
      final decoded = TeachSlide.decodeList(encoded);
      expect(decoded.length, 1);
      expect(decoded.first.kind, TeachSlideKind.media);
      expect(decoded.first.title, 'Sermon Clip');
      expect(decoded.first.url, 'https://youtu.be/dQw4w9WgXcQ?t=30');
    });

    test('decodes legacy slides without url field cleanly', () {
      final legacy = TeachSlide.fromJson({
        'id': 's1',
        'kind': 'scripture',
        'title': 'John 3:16',
        'body': 'For God so loved the world...',
      });
      expect(legacy.url, '');
      expect(legacy.kind, TeachSlideKind.scripture);
    });
  });

  group('Firestore schema helpers', () {
    test('canonicalBookmarkId matches React firestore.rules format', () {
      expect(StorageService.canonicalBookmarkId(43, 3, 16, 18), '43_3_16_18');
      expect(StorageService.canonicalBookmarkId(43, 3, 18, 16), '43_3_16_18');
      expect(StorageService.canonicalBookmarkId(1, 1, 1, 1), '1_1_1_1');
    });

    test('all 24 highlight swatches round-trip cleanly by id', () {
      for (final swatch in AppTheme.highlightSwatches) {
        final id = StorageService.colorToSwatchId(swatch.color);
        expect(id, swatch.id);
        expect(StorageService.swatchIdToColor(id), swatch.color);
      }
    });
  });
}
