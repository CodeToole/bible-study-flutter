import 'package:bible_study_app/models/teach_slide.dart';
import 'package:bible_study_app/models/verse.dart';
import 'package:bible_study_app/services/share_link_service.dart';
import 'package:bible_study_app/services/storage_service.dart';
import 'package:bible_study_app/theme/app_theme.dart';
import 'package:bible_study_app/widgets/verse_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Ported React Features', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.instance.init();
    });

    test('24 highlight colors match React palette', () {
      expect(AppTheme.highlightSwatches.length, 24);
      expect(StorageService.highlightPalette.length, 24);
      expect(AppTheme.highlightSwatches.first.id, 'yellow');
      expect(AppTheme.highlightSwatches.last.id, 'slate');
    });

    test('Red-letter tokenizer strips all markers and preserves red runs', () {
      const raw = '¶ And Jesus said, ‹I am [the] way, the truth, and the life:› Amen.';
      final spans = VerseTextWidget.tokenizeVerseText(
        raw,
        standardColor: Colors.white,
        redColor: AppTheme.redLetterDark,
      );

      final combined = spans
          .whereType<TextSpan>()
          .map((s) => s.text ?? '')
          .join();
      expect(combined, isNot(contains('‹')));
      expect(combined, isNot(contains('›')));
      expect(combined, isNot(contains('¶')));
      expect(combined, isNot(contains('[')));
      expect(combined, isNot(contains(']')));
      expect(combined, contains('I am the way, the truth, and the life:'));

      final redSpans = spans
          .whereType<TextSpan>()
          .where((s) => s.style?.color == AppTheme.redLetterDark)
          .toList();
      expect(redSpans, hasLength(1));
      expect(redSpans.first.text, 'I am the way, the truth, and the life:');
    });

    test('Bookmarks add, toggle, persist, and remove separately from highlights', () async {
      final storage = StorageService.instance;
      expect(storage.bookmarks, isEmpty);

      final added = await storage.toggleBookmarkRange(
        book: 20,
        bookName: 'Proverbs',
        chapter: 27,
        startVerse: 17,
        endVerse: 19,
      );
      expect(added, isTrue);
      expect(storage.bookmarks, hasLength(1));
      expect(storage.bookmarks.first.reference, 'Proverbs 27:17-19');
      expect(storage.isVerseBookmarked(20, 27, 17), isTrue);
      expect(storage.isVerseBookmarked(20, 27, 18), isTrue);
      expect(storage.isVerseBookmarked(20, 27, 20), isFalse);

      // Re-init confirms persistence
      await storage.init();
      expect(storage.bookmarks, hasLength(1));

      // Toggle off removes it
      final afterToggle = await storage.toggleBookmarkRange(
        book: 20,
        bookName: 'Proverbs',
        chapter: 27,
        startVerse: 17,
        endVerse: 19,
      );
      expect(afterToggle, isFalse);
      expect(storage.bookmarks, isEmpty);
    });

    test('ShareLinkService builds and parses USFM single-verse and range links', () {
      expect(ShareLinkService.usfmCodeForBook(1), 'GEN');
      expect(ShareLinkService.usfmCodeForBook(20), 'PRO');
      expect(ShareLinkService.usfmCodeForBook(66), 'REV');
      expect(ShareLinkService.bookNumberForUsfm('pro'), 20);

      final singleUrl = ShareLinkService.buildShareUrl(
        bookNumber: 20,
        chapter: 27,
        startVerse: 17,
        origin: 'https://bible-study-app-74105.web.app',
      );
      expect(singleUrl, 'https://bible-study-app-74105.web.app/bible/PRO.27.17');

      final rangeUrl = ShareLinkService.buildShareUrl(
        bookNumber: 20,
        chapter: 27,
        startVerse: 17,
        endVerse: 19,
        origin: 'https://bible-study-app-74105.web.app',
      );
      expect(rangeUrl, 'https://bible-study-app-74105.web.app/bible/PRO.27.17-19');

      final parsed = ShareLinkService.parseShareLink('/bible/PRO.27.17-19');
      expect(parsed.status, ShareLinkStatus.ok);
      expect(parsed.bookNumber, 20);
      expect(parsed.chapter, 27);
      expect(parsed.startVerse, 17);
      expect(parsed.endVerse, 19);

      final hashParsed = ShareLinkService.parseShareLink('#/bible/JHN.3.16');
      expect(hashParsed.status, ShareLinkStatus.ok);
      expect(hashParsed.bookNumber, 43);
      expect(hashParsed.chapter, 3);
      expect(hashParsed.startVerse, 16);

      final invalid = ShareLinkService.parseShareLink('/bible/BAD.1.1');
      expect(invalid.status, ShareLinkStatus.invalid);

      final formatted = ShareLinkService.formatShareText(
        verses: const [
          Verse(
            bookName: 'Proverbs',
            book: 20,
            chapter: 27,
            verse: 17,
            text: 'Iron sharpeneth iron; so a man sharpeneth the countenance of his friend.',
          ),
        ],
        shareUrl: singleUrl!,
      );
      expect(formatted, contains('Proverbs 27:17 (KJV)'));
      expect(formatted, contains(singleUrl));
    });

    test('Theme mode, Teach slides, and Guest JSON backup persist cleanly', () async {
      final storage = StorageService.instance;
      await storage.setThemeMode(ThemeMode.light);
      await storage.saveTeachSlides(const [
        TeachSlide(
          id: 's1',
          kind: TeachSlideKind.welcome,
          title: 'Sunday Study',
          body: 'Welcome!',
        ),
      ]);
      await storage.setHighlight(43, 3, 16, AppTheme.highlightSwatches.first.color);
      await storage.addBookmark(
        book: 43,
        bookName: 'John',
        chapter: 3,
        startVerse: 16,
        endVerse: 16,
      );

      final backup = storage.exportBackupJson();
      expect(backup, contains('Sunday Study'));

      // Reset storage and restore from backup JSON
      SharedPreferences.setMockInitialValues({});
      await storage.init();
      expect(storage.bookmarks, isEmpty);
      await storage.importBackupJson(backup);
      expect(storage.bookmarks, hasLength(1));
      expect(storage.teachSlides, hasLength(1));
      expect(storage.getHighlight(43, 3, 16), isNotNull);
    });
  });
}
