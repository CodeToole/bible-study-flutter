import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bookmark.dart';
import '../models/study_note.dart';
import '../models/teach_slide.dart';
import '../theme/app_theme.dart';
import 'bible_service.dart';
import 'firebase_bridge.dart';

/// Persistent local storage service for highlights, bookmarks, study notes,
/// theme preferences, question answers, and Teach Mode slides.
/// Works 100% offline in Guest Mode, and syncs to Cloud Firestore when signed in.
class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  SharedPreferences? _prefs;

  /// Increments whenever cloud sync or backup restore updates stored data.
  final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);

  // Legacy highlight color constants kept for backwards compatibility
  static const Color colorGold = Color(0xFFFFC107);
  static const Color colorEmerald = Color(0xFF00E676);
  static const Color colorSkyBlue = Color(0xFF40C4FF);
  static const Color colorPink = Color(0xFFFF4081);
  static const Color colorPurple = Color(0xFFAA00FF);
  static const Color colorOrange = Color(0xFFFF6D00);
  static const Color colorTeal = Color(0xFF00BFA5);
  static const Color colorLime = Color(0xFFC6FF00);
  static const Color colorIndigo = Color(0xFF536DFE);
  static const Color colorAmber = Color(0xFFFFAB00);

  // Preserve original storage keys so existing user highlights/notes migrate seamlessly
  static const String _highlightsKey = 'bsa_verse_highlights';
  static const String _notesKey = 'bsa_study_notes';
  static const String _questionsKey = 'bsa_study_questions';
  static const String _bookmarksKey = 'bible_bookmarks_v1';
  static const String _themeModeKey = 'bible_theme_mode_v1';
  static const String _teachSlidesKey = 'bible_teach_slides_v1';
  static const String _teachFullConsoleKey = 'bible_teach_full_console_v1';

  // In-memory caches
  final Map<String, int> _highlights = {};
  final List<StudyNote> _notes = [];
  final Map<String, String> _questionAnswers = {};
  final List<Bookmark> _bookmarks = [];
  final List<TeachSlide> _teachSlides = [];
  ThemeMode _themeMode = ThemeMode.dark;
  bool _teachFullConsole = false;

  // Cloud sync state (active only when signed in on a supported platform)
  String? _cloudUid;
  final Map<String, Set<String>> _cloudHighlightDocIds = {};

  bool get isCloudMode => _cloudUid != null;

  /// Expanded 24-color highlight palette matching the React Bible Study App.
  static List<Color> get highlightPalette =>
      AppTheme.highlightSwatches.map((s) => s.color).toList(growable: false);

  static List<HighlightSwatch> get highlightSwatches =>
      AppTheme.highlightSwatches;

  static String canonicalBookmarkId(
    int bookNumber,
    int chapter,
    int startVerse,
    int endVerse,
  ) {
    final s = startVerse <= endVerse ? startVerse : endVerse;
    final e = startVerse <= endVerse ? endVerse : startVerse;
    return '${bookNumber}_${chapter}_${s}_$e';
  }

  static String formatCloudReference(
    String bookName,
    int chapter,
    int startVerse,
    int endVerse,
  ) {
    final s = startVerse <= endVerse ? startVerse : endVerse;
    final e = startVerse <= endVerse ? endVerse : startVerse;
    return s == e ? '$bookName $chapter:$s' : '$bookName $chapter:$s–$e';
  }

  /// Map a Color to the nearest React HIGHLIGHT_COLORS swatch id.
  static String colorToSwatchId(Color color) {
    final target = color.toARGB32();
    for (final s in AppTheme.highlightSwatches) {
      if (s.color.toARGB32() == target) return s.id;
    }
    final r1 = (target >> 16) & 0xFF;
    final g1 = (target >> 8) & 0xFF;
    final b1 = target & 0xFF;
    String bestId = 'yellow';
    int bestDist = 1 << 30;
    for (final s in AppTheme.highlightSwatches) {
      final c = s.color.toARGB32();
      final dr = r1 - ((c >> 16) & 0xFF);
      final dg = g1 - ((c >> 8) & 0xFF);
      final db = b1 - (c & 0xFF);
      final dist = dr * dr + dg * dg + db * db;
      if (dist < bestDist) {
        bestDist = dist;
        bestId = s.id;
      }
    }
    return bestId;
  }

  /// Map a React HIGHLIGHT_COLORS swatch id to its Flutter Color.
  static Color swatchIdToColor(String id) {
    for (final s in AppTheme.highlightSwatches) {
      if (s.id == id) return s.color;
    }
    return AppTheme.highlightSwatches.first.color;
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _loadHighlights();
    _loadNotes();
    _loadQuestionAnswers();
    _loadBookmarks();
    _loadThemeMode();
    _loadTeachSlides();
    _teachFullConsole = _prefs?.getBool(_teachFullConsoleKey) ?? false;
  }

  void _notifyChanged() {
    dataVersion.value = dataVersion.value + 1;
  }

  void _loadHighlights() {
    _highlights.clear();
    final raw = _prefs?.getString(_highlightsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          if (entry.value is num) {
            _highlights[entry.key] = (entry.value as num).toInt();
          }
        }
      } catch (_) {}
    }
  }

  void _loadNotes() {
    _notes.clear();
    final raw = _prefs?.getString(_notesKey);
    if (raw != null && raw.isNotEmpty) {
      _notes.addAll(StudyNote.decodeList(raw));
    }
  }

  void _loadQuestionAnswers() {
    _questionAnswers.clear();
    final raw = _prefs?.getString(_questionsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          _questionAnswers[entry.key] = entry.value.toString();
        }
      } catch (_) {}
    }
  }

  void _loadBookmarks() {
    _bookmarks.clear();
    final raw = _prefs?.getString(_bookmarksKey);
    if (raw != null && raw.isNotEmpty) {
      _bookmarks.addAll(Bookmark.decodeList(raw));
    }
  }

  void _loadThemeMode() {
    final saved = _prefs?.getString(_themeModeKey);
    _themeMode = saved == 'light' ? ThemeMode.light : ThemeMode.dark;
  }

  void _loadTeachSlides() {
    _teachSlides.clear();
    final raw = _prefs?.getString(_teachSlidesKey);
    if (raw != null && raw.isNotEmpty) {
      _teachSlides.addAll(TeachSlide.decodeList(raw));
    }
  }

  // --- Cloud Sync Helpers ---

  /// Build guest bookmarks, highlights, and study notes in React's Firestore schema.
  Map<String, dynamic> buildGuestMergePayload() {
    final bmList = _bookmarks
        .map((b) => {
              'bookNumber': b.book,
              'bookName': b.bookName,
              'chapter': b.chapter,
              'startVerse': b.startVerse <= b.endVerse ? b.startVerse : b.endVerse,
              'endVerse': b.startVerse <= b.endVerse ? b.endVerse : b.startVerse,
              'reference': formatCloudReference(
                b.bookName,
                b.chapter,
                b.startVerse,
                b.endVerse,
              ),
            })
        .toList();

    final hlList = _groupHighlightsIntoCloudRanges(_highlights);

    final cmList = _notes
        .map((n) => {
              'title': n.title,
              'content': n.content,
              'parsedReferences': n.parsedReferences,
            })
        .toList();

    return {
      'bookmarks': bmList,
      'highlights': hlList,
      'commentaries': cmList,
    };
  }

  List<Map<String, dynamic>> _groupHighlightsIntoCloudRanges(
    Map<String, int> map,
  ) {
    final parsed = <({int book, int chapter, int verse, String color})>[];
    for (final entry in map.entries) {
      final parts = entry.key.split(':');
      if (parts.length != 3) continue;
      final b = int.tryParse(parts[0]);
      final c = int.tryParse(parts[1]);
      final v = int.tryParse(parts[2]);
      if (b == null || c == null || v == null) continue;
      parsed.add((
        book: b,
        chapter: c,
        verse: v,
        color: colorToSwatchId(Color(entry.value)),
      ));
    }
    parsed.sort((a, b) {
      if (a.book != b.book) return a.book.compareTo(b.book);
      if (a.chapter != b.chapter) return a.chapter.compareTo(b.chapter);
      return a.verse.compareTo(b.verse);
    });

    final ranges = <Map<String, dynamic>>[];
    int i = 0;
    while (i < parsed.length) {
      final first = parsed[i];
      int endVerse = first.verse;
      while (i + 1 < parsed.length &&
          parsed[i + 1].book == first.book &&
          parsed[i + 1].chapter == first.chapter &&
          parsed[i + 1].color == first.color &&
          parsed[i + 1].verse == endVerse + 1) {
        i++;
        endVerse = parsed[i].verse;
      }
      final bookName =
          BibleService.instance.getBook(first.book)?.name ?? 'Book ${first.book}';
      ranges.add({
        'bookNumber': first.book,
        'bookName': bookName,
        'chapter': first.chapter,
        'startVerse': first.verse,
        'endVerse': endVerse,
        'reference': formatCloudReference(
          bookName,
          first.chapter,
          first.verse,
          endVerse,
        ),
        'color': first.color,
      });
      i++;
    }
    return ranges;
  }

  /// Clear local guest copies ONLY after a successful merge into Firestore.
  Future<void> clearGuestDataAfterCloudMerge() async {
    await _prefs?.remove(_bookmarksKey);
    await _prefs?.remove(_highlightsKey);
    await _prefs?.remove(_notesKey);
  }

  /// Hydrate in-memory state from a Cloud Firestore snapshot.
  void applyCloudSnapshot(String uid, Map<String, dynamic> snapshot) {
    _cloudUid = uid;
    _bookmarks.clear();
    _highlights.clear();
    _cloudHighlightDocIds.clear();
    _notes.clear();

    final rawBookmarks = snapshot['bookmarks'] as List<dynamic>? ?? const [];
    for (final item in rawBookmarks.whereType<Map<String, dynamic>>()) {
      final bookNum = (item['bookNumber'] as num?)?.toInt() ?? 1;
      final ch = (item['chapter'] as num?)?.toInt() ?? 1;
      final s = (item['startVerse'] as num?)?.toInt() ?? 1;
      final e = (item['endVerse'] as num?)?.toInt() ?? s;
      _bookmarks.add(Bookmark(
        id: (item['id'] ?? canonicalBookmarkId(bookNum, ch, s, e)).toString(),
        book: bookNum,
        bookName: (item['bookName'] ?? '').toString(),
        chapter: ch,
        startVerse: s,
        endVerse: e,
        createdAt: DateTime.tryParse((item['createdAt'] ?? '').toString()) ??
            DateTime.now(),
      ));
    }
    _bookmarks.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final rawHighlights = snapshot['highlights'] as List<dynamic>? ?? const [];
    for (final item in rawHighlights.whereType<Map<String, dynamic>>()) {
      final docId = (item['id'] ?? '').toString();
      final bookNum = (item['bookNumber'] as num?)?.toInt() ?? 1;
      final ch = (item['chapter'] as num?)?.toInt() ?? 1;
      final s = (item['startVerse'] as num?)?.toInt() ?? 1;
      final e = (item['endVerse'] as num?)?.toInt() ?? s;
      final color = swatchIdToColor((item['color'] ?? 'yellow').toString());
      final argb = color.toARGB32();
      final lo = s <= e ? s : e;
      final hi = s <= e ? e : s;
      for (int v = lo; v <= hi; v++) {
        final key = _verseKey(bookNum, ch, v);
        _highlights[key] = argb;
        if (docId.isNotEmpty) {
          _cloudHighlightDocIds.putIfAbsent(key, () => <String>{}).add(docId);
        }
      }
    }

    final rawNotes = snapshot['commentaries'] as List<dynamic>? ?? const [];
    for (final item in rawNotes.whereType<Map<String, dynamic>>()) {
      final refs = (item['parsedReferences'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();
      _notes.add(StudyNote(
        id: (item['id'] ?? '').toString(),
        title: (item['title'] ?? 'Untitled Note').toString(),
        content: (item['content'] ?? '').toString(),
        parsedReferences: refs,
        createdAt: DateTime.tryParse((item['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        updatedAt: item['updatedAt'] != null
            ? DateTime.tryParse(item['updatedAt'].toString())
            : null,
      ));
    }
    _notes.sort((a, b) {
      final at = a.updatedAt ?? a.createdAt;
      final bt = b.updatedAt ?? b.createdAt;
      return bt.compareTo(at);
    });

    _notifyChanged();
  }

  /// Return to local guest storage when the user signs out.
  void restoreGuestMode() {
    _cloudUid = null;
    _cloudHighlightDocIds.clear();
    _loadHighlights();
    _loadNotes();
    _loadBookmarks();
    _notifyChanged();
  }

  // --- Theme Mode API ---

  ThemeMode get themeMode => _themeMode;

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _prefs?.setString(
      _themeModeKey,
      mode == ThemeMode.light ? 'light' : 'dark',
    );
  }

  // --- Highlights API ---

  String _verseKey(int book, int chapter, int verse) => '$book:$chapter:$verse';

  Color? getHighlight(int book, int chapter, int verse) {
    final value = _highlights[_verseKey(book, chapter, verse)];
    return value != null ? Color(value) : null;
  }

  Future<void> setHighlight(
    int book,
    int chapter,
    int verse,
    Color color,
  ) async {
    await setHighlightsBatch(
      [(book: book, chapter: chapter, verse: verse)],
      color,
    );
  }

  Future<void> setHighlightsBatch(
    List<({int book, int chapter, int verse})> verses,
    Color color,
  ) async {
    if (verses.isEmpty) return;
    final colorInt = color.toARGB32();
    for (final v in verses) {
      _highlights[_verseKey(v.book, v.chapter, v.verse)] = colorInt;
    }
    final uid = _cloudUid;
    if (uid != null && FirebaseBridge.isSupported) {
      final subset = <String, int>{};
      for (final v in verses) {
        subset[_verseKey(v.book, v.chapter, v.verse)] = colorInt;
      }
      final ranges = _groupHighlightsIntoCloudRanges(subset);
      for (final r in ranges) {
        final docId = await FirebaseBridge.saveHighlight(uid, r);
        if (docId.isNotEmpty) {
          final b = r['bookNumber'] as int;
          final c = r['chapter'] as int;
          final s = r['startVerse'] as int;
          final e = r['endVerse'] as int;
          for (int v = s; v <= e; v++) {
            _cloudHighlightDocIds
                .putIfAbsent(_verseKey(b, c, v), () => <String>{})
                .add(docId);
          }
        }
      }
    } else {
      await _saveHighlights();
    }
  }

  Future<void> removeHighlight(int book, int chapter, int verse) async {
    await removeHighlightsBatch([(book: book, chapter: chapter, verse: verse)]);
  }

  Future<void> removeHighlightsBatch(
    List<({int book, int chapter, int verse})> verses,
  ) async {
    final docIdsToDelete = <String>{};
    for (final v in verses) {
      final key = _verseKey(v.book, v.chapter, v.verse);
      _highlights.remove(key);
      final ids = _cloudHighlightDocIds.remove(key);
      if (ids != null) docIdsToDelete.addAll(ids);
    }
    final uid = _cloudUid;
    if (uid != null && FirebaseBridge.isSupported) {
      for (final docId in docIdsToDelete) {
        await FirebaseBridge.deleteHighlight(uid, docId);
      }
    } else {
      await _saveHighlights();
    }
  }

  Future<void> _saveHighlights() async {
    await _prefs?.setString(_highlightsKey, jsonEncode(_highlights));
  }

  int get highlightCount => _highlights.length;

  // --- Bookmarks API ---

  List<Bookmark> get bookmarks => List.unmodifiable(_bookmarks);

  bool isVerseBookmarked(int book, int chapter, int verse) {
    return _bookmarks.any((b) => b.containsVerse(book, chapter, verse));
  }

  Bookmark? getBookmarkForVerse(int book, int chapter, int verse) {
    for (final b in _bookmarks) {
      if (b.containsVerse(book, chapter, verse)) return b;
    }
    return null;
  }

  Future<Bookmark> addBookmark({
    required int book,
    required String bookName,
    required int chapter,
    required int startVerse,
    required int endVerse,
    String label = '',
  }) async {
    final s = startVerse <= endVerse ? startVerse : endVerse;
    final e = startVerse <= endVerse ? endVerse : startVerse;
    final existingIdx = _bookmarks.indexWhere(
      (b) =>
          b.book == book &&
          b.chapter == chapter &&
          b.startVerse == s &&
          b.endVerse == e,
    );
    if (existingIdx != -1) {
      return _bookmarks[existingIdx];
    }
    final docId = canonicalBookmarkId(book, chapter, s, e);
    final bm = Bookmark(
      id: docId,
      book: book,
      bookName: bookName,
      chapter: chapter,
      startVerse: s,
      endVerse: e,
      label: label,
      createdAt: DateTime.now(),
    );
    _bookmarks.insert(0, bm);
    final uid = _cloudUid;
    if (uid != null && FirebaseBridge.isSupported) {
      await FirebaseBridge.saveBookmark(uid, {
        'bookNumber': book,
        'bookName': bookName,
        'chapter': chapter,
        'startVerse': s,
        'endVerse': e,
        'reference': formatCloudReference(bookName, chapter, s, e),
      });
    } else {
      await _saveBookmarks();
    }
    return bm;
  }

  Future<void> removeBookmark(String id) async {
    _bookmarks.removeWhere((b) => b.id == id);
    final uid = _cloudUid;
    if (uid != null && FirebaseBridge.isSupported) {
      await FirebaseBridge.deleteBookmark(uid, id);
    } else {
      await _saveBookmarks();
    }
  }

  /// Toggles bookmark for a verse range: removes if an overlapping/exact bookmark exists, otherwise adds.
  /// Returns true if added, false if removed.
  Future<bool> toggleBookmarkRange({
    required int book,
    required String bookName,
    required int chapter,
    required int startVerse,
    required int endVerse,
  }) async {
    final s = startVerse <= endVerse ? startVerse : endVerse;
    final e = startVerse <= endVerse ? endVerse : startVerse;
    final existingIdx = _bookmarks.indexWhere(
      (b) =>
          b.book == book &&
          b.chapter == chapter &&
          b.startVerse == s &&
          b.endVerse == e,
    );
    if (existingIdx != -1) {
      final removed = _bookmarks.removeAt(existingIdx);
      final uid = _cloudUid;
      if (uid != null && FirebaseBridge.isSupported) {
        await FirebaseBridge.deleteBookmark(uid, removed.id);
      } else {
        await _saveBookmarks();
      }
      return false;
    }
    await addBookmark(
      book: book,
      bookName: bookName,
      chapter: chapter,
      startVerse: s,
      endVerse: e,
    );
    return true;
  }

  Future<void> _saveBookmarks() async {
    await _prefs?.setString(_bookmarksKey, Bookmark.encodeList(_bookmarks));
  }

  // --- Study Notes API ---

  List<StudyNote> get notes => List.unmodifiable(_notes);

  Future<void> saveNote(StudyNote note) async {
    final uid = _cloudUid;
    StudyNote savedNote = note;
    if (uid != null && FirebaseBridge.isSupported) {
      final isExisting = _notes.any((n) => n.id == note.id);
      final cloudId = await FirebaseBridge.saveCommentary(uid, {
        if (isExisting) 'cloudId': note.id,
        'title': note.title,
        'content': note.content,
        'parsedReferences': note.parsedReferences,
      });
      if (cloudId.isNotEmpty && cloudId != note.id) {
        savedNote = note.copyWith(id: cloudId);
      }
    }
    final idx = _notes.indexWhere((n) => n.id == savedNote.id);
    if (idx >= 0) {
      _notes[idx] = savedNote;
    } else {
      _notes.insert(0, savedNote);
    }
    if (uid == null) {
      await _saveNotes();
    }
  }

  /// Updates an existing note in-place, preserving its identity and createdAt,
  /// and stamping updatedAt to now. Throws ArgumentError if id is not found.
  Future<void> updateNote(StudyNote updated) async {
    final idx = _notes.indexWhere((n) => n.id == updated.id);
    if (idx < 0) {
      throw ArgumentError('Cannot update unknown StudyNote id: ${updated.id}');
    }
    final existing = _notes[idx];
    final next = updated.copyWith(
      id: existing.id,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
    );
    _notes[idx] = next;
    final uid = _cloudUid;
    if (uid != null && FirebaseBridge.isSupported) {
      await FirebaseBridge.saveCommentary(uid, {
        'cloudId': next.id,
        'title': next.title,
        'content': next.content,
        'parsedReferences': next.parsedReferences,
      });
    } else {
      await _saveNotes();
    }
  }

  Future<void> deleteStudyNote(String id) async {
    _notes.removeWhere((n) => n.id == id);
    final uid = _cloudUid;
    if (uid != null && FirebaseBridge.isSupported) {
      await FirebaseBridge.deleteCommentary(uid, id);
    } else {
      await _saveNotes();
    }
  }

  Future<void> deleteNote(String id) => deleteStudyNote(id);

  Future<void> _saveNotes() async {
    await _prefs?.setString(_notesKey, StudyNote.encodeList(_notes));
  }

  // --- Study Questions Answers API ---

  String getQuestionAnswer(String questionId) =>
      _questionAnswers[questionId] ?? '';

  Future<void> saveQuestionAnswer(String questionId, String answer) async {
    _questionAnswers[questionId] = answer;
    await _prefs?.setString(_questionsKey, jsonEncode(_questionAnswers));
  }

  // --- Teach Mode API ---

  List<TeachSlide> get teachSlides => List.unmodifiable(_teachSlides);
  bool get teachFullConsole => _teachFullConsole;

  Future<void> saveTeachSlides(List<TeachSlide> slides) async {
    _teachSlides
      ..clear()
      ..addAll(slides);
    await _prefs?.setString(
      _teachSlidesKey,
      TeachSlide.encodeList(_teachSlides),
    );
  }

  Future<void> setTeachFullConsole(bool value) async {
    _teachFullConsole = value;
    await _prefs?.setBool(_teachFullConsoleKey, value);
  }

  // --- Guest Backup / Restore API ---

  String exportBackupJson() {
    return jsonEncode({
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'highlights': _highlights,
      'bookmarks': _bookmarks.map((b) => b.toJson()).toList(),
      'notes': _notes.map((n) => n.toJson()).toList(),
      'teachSlides': _teachSlides.map((s) => s.toJson()).toList(),
    });
  }

  Future<void> importBackupJson(String raw) async {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    if (decoded['highlights'] is Map<String, dynamic>) {
      for (final entry in (decoded['highlights'] as Map<String, dynamic>).entries) {
        if (entry.value is num) {
          _highlights[entry.key] = (entry.value as num).toInt();
        }
      }
      if (!isCloudMode) await _saveHighlights();
    }
    if (decoded['bookmarks'] is List) {
      final incoming = (decoded['bookmarks'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Bookmark.fromJson);
      for (final bm in incoming) {
        final exists = _bookmarks.any((b) => b.id == bm.id);
        if (!exists) _bookmarks.add(bm);
      }
      if (!isCloudMode) await _saveBookmarks();
    }
    if (decoded['notes'] is List) {
      final incoming = (decoded['notes'] as List)
          .whereType<Map<String, dynamic>>()
          .map(StudyNote.fromJson);
      for (final note in incoming) {
        final exists = _notes.any((n) => n.id == note.id);
        if (!exists) _notes.add(note);
      }
      if (!isCloudMode) await _saveNotes();
    }
    if (decoded['teachSlides'] is List) {
      final incoming = (decoded['teachSlides'] as List)
          .whereType<Map<String, dynamic>>()
          .map(TeachSlide.fromJson)
          .toList();
      if (incoming.isNotEmpty) {
        await saveTeachSlides(incoming);
      }
    }
    _notifyChanged();
  }
}
