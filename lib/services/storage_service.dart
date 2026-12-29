import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bookmark.dart';
import '../models/study_note.dart';
import '../models/teach_slide.dart';
import '../theme/app_theme.dart';

/// Persistent local storage service for highlights, bookmarks, study notes,
/// theme preferences, question answers, and Teach Mode slides.
/// Works 100% offline in Guest Mode with zero sign-in required.
class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  SharedPreferences? _prefs;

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

  /// Expanded 24-color highlight palette matching the React Bible Study App.
  static List<Color> get highlightPalette =>
      AppTheme.highlightSwatches.map((s) => s.color).toList(growable: false);

  static List<HighlightSwatch> get highlightSwatches =>
      AppTheme.highlightSwatches;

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
    _highlights[_verseKey(book, chapter, verse)] = color.toARGB32();
    await _saveHighlights();
  }

  Future<void> setHighlightsBatch(
    List<({int book, int chapter, int verse})> verses,
    Color color,
  ) async {
    final colorInt = color.toARGB32();
    for (final v in verses) {
      _highlights[_verseKey(v.book, v.chapter, v.verse)] = colorInt;
    }
    await _saveHighlights();
  }

  Future<void> removeHighlight(int book, int chapter, int verse) async {
    _highlights.remove(_verseKey(book, chapter, verse));
    await _saveHighlights();
  }

  Future<void> removeHighlightsBatch(
    List<({int book, int chapter, int verse})> verses,
  ) async {
    for (final v in verses) {
      _highlights.remove(_verseKey(v.book, v.chapter, v.verse));
    }
    await _saveHighlights();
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
    // Avoid exact duplicate bookmark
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
    final bm = Bookmark(
      id: 'bm_${DateTime.now().microsecondsSinceEpoch}',
      book: book,
      bookName: bookName,
      chapter: chapter,
      startVerse: s,
      endVerse: e,
      label: label,
      createdAt: DateTime.now(),
    );
    _bookmarks.insert(0, bm);
    await _saveBookmarks();
    return bm;
  }

  Future<void> removeBookmark(String id) async {
    _bookmarks.removeWhere((b) => b.id == id);
    await _saveBookmarks();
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
      _bookmarks.removeAt(existingIdx);
      await _saveBookmarks();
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
    final idx = _notes.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      _notes[idx] = note;
    } else {
      _notes.insert(0, note);
    }
    await _saveNotes();
  }

  /// Updates an existing note in-place, preserving its identity and createdAt,
  /// and stamping updatedAt to now. Throws ArgumentError if id is not found.
  Future<void> updateNote(StudyNote updated) async {
    final idx = _notes.indexWhere((n) => n.id == updated.id);
    if (idx < 0) {
      throw ArgumentError('Cannot update unknown StudyNote id: ${updated.id}');
    }
    final existing = _notes[idx];
    _notes[idx] = updated.copyWith(
      id: existing.id,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
    );
    await _saveNotes();
  }

  Future<void> deleteStudyNote(String id) async {
    _notes.removeWhere((n) => n.id == id);
    await _saveNotes();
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
      await _saveHighlights();
    }
    if (decoded['bookmarks'] is List) {
      final incoming = (decoded['bookmarks'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Bookmark.fromJson);
      for (final bm in incoming) {
        final exists = _bookmarks.any((b) => b.id == bm.id);
        if (!exists) _bookmarks.add(bm);
      }
      await _saveBookmarks();
    }
    if (decoded['notes'] is List) {
      final incoming = (decoded['notes'] as List)
          .whereType<Map<String, dynamic>>()
          .map(StudyNote.fromJson);
      for (final note in incoming) {
        final exists = _notes.any((n) => n.id == note.id);
        if (!exists) _notes.add(note);
      }
      await _saveNotes();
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
  }
}
