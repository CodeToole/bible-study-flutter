import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/bookmark.dart';
import '../models/book.dart';
import '../models/verse.dart';
import '../services/bible_service.dart';
import '../services/share_link_service.dart';
import '../services/auth_sync_service.dart';
import '../services/firebase_bridge.dart';
import '../services/storage_service.dart';
import '../services/voice_reader_service.dart';
import '../theme/app_theme.dart';
import '../widgets/bible_navigator_dialog.dart';
import '../widgets/bookmarks_sheet.dart';
import '../widgets/guest_account_dialog.dart';
import '../widgets/highlight_bottom_sheet.dart';
import '../widgets/scripture_search_dialog.dart';
import '../widgets/share_verse_dialog.dart';
import '../widgets/verse_text.dart';

/// Main scripture reading interface with red-letter KJV text, 24 highlight colors,
/// bookmarks, verse sharing with clean USFM links, voice reader (TTS),
/// dark/light navy+gold theme, and mobile/desktop multi-verse drag selection.
class ReaderScreen extends StatefulWidget {
  final int initialBookId;
  final int initialChapter;
  final ValueChanged<List<Verse>>? onSendToNotes;
  final VoidCallback? onToggleTheme;

  const ReaderScreen({
    super.key,
    this.initialBookId = 1,
    this.initialChapter = 1,
    this.onSendToNotes,
    this.onToggleTheme,
  });

  @override
  State<ReaderScreen> createState() => ReaderScreenState();
}

class ReaderScreenState extends State<ReaderScreen> {
  late int _currentBookId;
  late int _currentChapter;
  final ScrollController _scrollController = ScrollController();

  // Multi-verse selection state
  final Set<int> _selectedVerseNumbers = {};
  double _fontSize = 17.0;

  // Long-press drag selection state (preserves normal scrolling when inactive)
  bool _isDragSelecting = false;
  int? _dragAnchorVerse;
  final Map<int, GlobalKey> _verseKeys = {};

  // Voice reader bar visibility
  bool _showVoiceBar = false;

  void _onStorageDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    StorageService.instance.dataVersion.addListener(_onStorageDataChanged);
    _currentBookId = widget.initialBookId;
    _currentChapter = widget.initialChapter;
    VoiceReaderService.instance.activeVerse.addListener(_onSpeakingVerseChanged);
    VoiceReaderService.instance.playbackState.addListener(_onVoiceStateChanged);
  }

  @override
  void dispose() {
    StorageService.instance.dataVersion.removeListener(_onStorageDataChanged);
    VoiceReaderService.instance.activeVerse.removeListener(_onSpeakingVerseChanged);
    VoiceReaderService.instance.playbackState.removeListener(_onVoiceStateChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _onVoiceStateChanged() {
    if (!mounted) return;
    if (VoiceReaderService.instance.isActive && !_showVoiceBar) {
      setState(() => _showVoiceBar = true);
    } else {
      setState(() {});
    }
  }

  void _onSpeakingVerseChanged() {
    if (!mounted) return;
    final speaking = VoiceReaderService.instance.activeVerse.value;
    if (speaking != null &&
        speaking.book == _currentBookId &&
        speaking.chapter == _currentChapter) {
      _scrollToVerseNumber(speaking.verse);
    }
    setState(() {});
  }

  void jumpTo(int bookId, int chapter) {
    setState(() {
      _currentBookId = bookId;
      _currentChapter = chapter;
      _selectedVerseNumbers.clear();
      _verseKeys.clear();
      _isDragSelecting = false;
      _dragAnchorVerse = null;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void jumpToVerse(Verse verse) {
    jumpToRange(verse.book, verse.chapter, verse.verse, verse.verse);
  }

  void jumpToRange(int bookId, int chapter, int startVerse, int endVerse) {
    final s = startVerse <= endVerse ? startVerse : endVerse;
    final e = startVerse <= endVerse ? endVerse : startVerse;
    setState(() {
      _currentBookId = bookId;
      _currentChapter = chapter;
      _verseKeys.clear();
      _selectedVerseNumbers
        ..clear()
        ..addAll([for (int v = s; v <= e; v++) v]);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToVerseNumber(s);
    });
  }

  void _scrollToVerseNumber(int verseNum) {
    if (!_scrollController.hasClients) return;
    final key = _verseKeys[verseNum];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: 0.2,
      );
      return;
    }
    final verses = BibleService.instance.getVerses(_currentBookId, _currentChapter);
    final idx = verses.indexWhere((v) => v.verse == verseNum);
    if (idx >= 0) {
      final target = (idx * 68.0).clamp(0.0, _scrollController.position.maxScrollExtent);
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openSearchDialog() {
    ScriptureSearchDialog.show(
      context,
      onVerseSelected: (selectedVerse) => jumpToVerse(selectedVerse),
    );
  }

  void _openBookmarksSheet() {
    BookmarksSheet.show(
      context,
      onJumpToBookmark: (Bookmark bm) {
        jumpToRange(bm.book, bm.chapter, bm.startVerse, bm.endVerse);
      },
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _openGuestDialog() {
    GuestAccountDialog.show(
      context,
      onDataRestored: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _nextChapter() {
    final next = BibleService.instance.nextChapter(_currentBookId, _currentChapter);
    jumpTo(next.book, next.chapter);
  }

  void _previousChapter() {
    final prev = BibleService.instance.previousChapter(_currentBookId, _currentChapter);
    jumpTo(prev.book, prev.chapter);
  }

  void _openNavigatorDialog() {
    BibleNavigatorDialog.show(
      context,
      currentBookId: _currentBookId,
      currentChapter: _currentChapter,
      onSelect: (BookInfo book, int chapter) => jumpTo(book.id, chapter),
    );
  }

  void _toggleVerseSelection(int verseNum) {
    setState(() {
      if (_selectedVerseNumbers.contains(verseNum)) {
        _selectedVerseNumbers.remove(verseNum);
      } else {
        _selectedVerseNumbers.add(verseNum);
      }
    });
  }

  void _startLongPressSelection(int verseNum) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedVerseNumbers.isNotEmpty && !_selectedVerseNumbers.contains(verseNum)) {
        // Extend continuous range from existing selection anchor to long-pressed verse
        final existing = _selectedVerseNumbers.toList()..sort();
        final anchor = existing.first;
        final s = anchor <= verseNum ? anchor : verseNum;
        final e = anchor <= verseNum ? verseNum : anchor;
        _selectedVerseNumbers
          ..clear()
          ..addAll([for (int v = s; v <= e; v++) v]);
        _dragAnchorVerse = anchor;
      } else {
        _selectedVerseNumbers
          ..clear()
          ..add(verseNum);
        _dragAnchorVerse = verseNum;
      }
      _isDragSelecting = true;
    });
  }

  void _updateDragSelection(Offset globalPosition) {
    if (!_isDragSelecting || _dragAnchorVerse == null) return;
    int? hitVerse;
    for (final entry in _verseKeys.entries) {
      final ctx = entry.value.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final bottom = topLeft.dy + box.size.height;
      if (globalPosition.dy >= topLeft.dy && globalPosition.dy <= bottom) {
        hitVerse = entry.key;
        break;
      }
    }
    if (hitVerse != null) {
      final anchor = _dragAnchorVerse!;
      final s = anchor <= hitVerse ? anchor : hitVerse;
      final e = anchor <= hitVerse ? hitVerse : anchor;
      setState(() {
        _selectedVerseNumbers
          ..clear()
          ..addAll([for (int v = s; v <= e; v++) v]);
      });
    }
  }

  void _endDragSelection() {
    if (_isDragSelecting) {
      setState(() {
        _isDragSelecting = false;
        _dragAnchorVerse = null;
      });
    }
  }

  List<Verse> _selectedVersesList(List<Verse> chapterVerses) {
    return chapterVerses
        .where((v) => _selectedVerseNumbers.contains(v.verse))
        .toList()
      ..sort((a, b) => a.verse.compareTo(b.verse));
  }

  String _selectionReferenceLabel(String bookName) {
    if (_selectedVerseNumbers.isEmpty) return '';
    final sorted = _selectedVerseNumbers.toList()..sort();
    if (sorted.length == 1) {
      return '$bookName $_currentChapter:${sorted.first}';
    }
    final isContiguous = sorted.last - sorted.first + 1 == sorted.length;
    if (isContiguous) {
      return '$bookName $_currentChapter:${sorted.first}-${sorted.last}';
    }
    return '$bookName $_currentChapter (${sorted.length} verses)';
  }

  bool _isSelectionBookmarked() {
    if (_selectedVerseNumbers.isEmpty) return false;
    final sorted = _selectedVerseNumbers.toList()..sort();
    return StorageService.instance.bookmarks.any(
      (b) =>
          b.book == _currentBookId &&
          b.chapter == _currentChapter &&
          b.startVerse == sorted.first &&
          b.endVerse == sorted.last,
    );
  }

  Future<void> _toggleSelectedBookmark(String bookName) async {
    if (_selectedVerseNumbers.isEmpty) return;
    final sorted = _selectedVerseNumbers.toList()..sort();
    final added = await StorageService.instance.toggleBookmarkRange(
      book: _currentBookId,
      bookName: bookName,
      chapter: _currentChapter,
      startVerse: sorted.first,
      endVerse: sorted.last,
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? 'Bookmarked ${_selectionReferenceLabel(bookName)}'
              : 'Removed bookmark',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _applyHighlightColor(Color color) async {
    final list = _selectedVerseNumbers
        .map((v) => (book: _currentBookId, chapter: _currentChapter, verse: v))
        .toList();
    await StorageService.instance.setHighlightsBatch(list, color);
    setState(() => _selectedVerseNumbers.clear());
  }

  Future<void> _clearSelectedHighlights() async {
    final list = _selectedVerseNumbers
        .map((v) => (book: _currentBookId, chapter: _currentChapter, verse: v))
        .toList();
    await StorageService.instance.removeHighlightsBatch(list);
    setState(() => _selectedVerseNumbers.clear());
  }

  Future<void> _copySelectedVerses(List<Verse> chapterVerses) async {
    final selected = _selectedVersesList(chapterVerses);
    if (selected.isEmpty) return;
    final url = ShareLinkService.buildShareUrl(
          bookNumber: selected.first.book,
          chapter: selected.first.chapter,
          startVerse: selected.first.verse,
          endVerse: selected.last.verse,
        ) ??
        ShareLinkService.defaultWebOrigin;
    final text = ShareLinkService.formatShareText(verses: selected, shareUrl: url);
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verse text & link copied'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _shareSelectedVerses(List<Verse> chapterVerses) {
    final selected = _selectedVersesList(chapterVerses);
    if (selected.isEmpty) return;
    ShareVerseDialog.show(context, selected);
  }

  void _readSelectedAloud(List<Verse> chapterVerses) {
    final selected = _selectedVersesList(chapterVerses);
    if (selected.isEmpty) return;
    setState(() => _showVoiceBar = true);
    VoiceReaderService.instance.speakVerses(selected);
  }

  void _readChapterAloud(List<Verse> chapterVerses) {
    if (chapterVerses.isEmpty) return;
    setState(() => _showVoiceBar = true);
    VoiceReaderService.instance.speakVerses(chapterVerses);
  }

  void _readHighlightedAloud(List<Verse> chapterVerses) {
    final highlighted = chapterVerses
        .where((v) =>
            StorageService.instance.getHighlight(v.book, v.chapter, v.verse) !=
            null)
        .toList();
    if (highlighted.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No highlighted verses in this chapter yet'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() => _showVoiceBar = true);
    VoiceReaderService.instance.speakVerses(highlighted);
  }

  @override
  Widget build(BuildContext context) {
    final bible = BibleService.instance;
    final storage = StorageService.instance;
    final bookInfo = bible.getBook(_currentBookId);
    final bookName = bookInfo?.name ?? 'Genesis';
    final verses = bible.getVerses(_currentBookId, _currentChapter);

    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final gold = AppTheme.goldFor(brightness);
    final surface = isDark ? AppTheme.navySurface : AppTheme.parchmentSurface;
    final container = isDark ? AppTheme.navyContainer : AppTheme.parchmentContainer;
    final textColor = isDark ? const Color(0xFFE8EDF7) : AppTheme.lightInk;
    final bookmarkCount = storage.bookmarks.length;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        titleSpacing: 8,
        title: Row(
          children: [
            IconButton(
              icon: Icon(Icons.chevron_left, color: textColor.withValues(alpha: 0.78)),
              tooltip: 'Previous Chapter',
              onPressed: _previousChapter,
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: GestureDetector(
                onTap: _openNavigatorDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: container,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: gold.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          '$bookName $_currentChapter',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_drop_down, color: gold, size: 20),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              icon: Icon(Icons.chevron_right, color: textColor.withValues(alpha: 0.78)),
              tooltip: 'Next Chapter',
              onPressed: _nextChapter,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _showVoiceBar ? Icons.volume_up_rounded : Icons.headphones_rounded,
              color: _showVoiceBar ? gold : textColor.withValues(alpha: 0.8),
            ),
            tooltip: 'Voice Reader',
            onPressed: () {
              setState(() => _showVoiceBar = !_showVoiceBar);
            },
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(Icons.bookmarks_outlined, color: gold),
                tooltip: 'Bookmarks',
                onPressed: _openBookmarksSheet,
              ),
              if (bookmarkCount > 0)
                Positioned(
                  right: 6,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: gold,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$bookmarkCount',
                      style: TextStyle(
                        color: isDark ? AppTheme.navyBackground : Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: Icon(Icons.search, color: gold),
            tooltip: 'Search Scripture',
            onPressed: _openSearchDialog,
          ),
          if (widget.onToggleTheme != null)
            IconButton(
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: gold,
              ),
              tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
              onPressed: widget.onToggleTheme,
            ),
          ValueListenableBuilder<CloudUser?>(
            valueListenable: AuthSyncService.instance.userNotifier,
            builder: (context, user, _) {
              if (user != null) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    avatar: CircleAvatar(
                      backgroundColor: gold.withValues(alpha: 0.25),
                      child: Text(
                        (user.displayName.isNotEmpty
                                ? user.displayName[0]
                                : user.email.isNotEmpty
                                    ? user.email[0]
                                    : 'G')
                            .toUpperCase(),
                        style: TextStyle(color: gold, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    label: Text(
                      user.displayName.isNotEmpty ? user.displayName.split(' ').first : 'Synced',
                      style: TextStyle(color: textColor, fontSize: 11.5),
                    ),
                    backgroundColor: container,
                    side: BorderSide(color: gold.withValues(alpha: 0.35)),
                    visualDensity: VisualDensity.compact,
                    onPressed: _openGuestDialog,
                  ),
                );
              }
              if (AuthSyncService.instance.isSupported) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: OutlinedButton.icon(
                    onPressed: _openGuestDialog,
                    icon: Icon(Icons.login_rounded, size: 15, color: gold),
                    label: Text('Sign in', style: TextStyle(color: gold, fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: gold.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                );
              }
              return IconButton(
                icon: Icon(Icons.person_outline_rounded, color: textColor.withValues(alpha: 0.8)),
                tooltip: 'Guest Mode & Backup',
                onPressed: _openGuestDialog,
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Optional Voice Reader control bar
          if (_showVoiceBar)
            _buildVoiceReaderBar(verses, surface, container, gold, textColor, isDark),

          // Main Scripture List (with long-press drag multi-verse selection)
          Expanded(
            child: verses.isEmpty
                ? Center(
                    child: Text(
                      'No verses found for this chapter.',
                      style: TextStyle(color: textColor.withValues(alpha: 0.6)),
                    ),
                  )
                : Listener(
                    onPointerMove: (event) {
                      if (_isDragSelecting) {
                        _updateDragSelection(event.position);
                      }
                    },
                    onPointerUp: (_) => _endDragSelection(),
                    onPointerCancel: (_) => _endDragSelection(),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 820),
                        child: ListView.builder(
                          controller: _scrollController,
                          physics: _isDragSelecting
                              ? const NeverScrollableScrollPhysics()
                              : const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 120),
                          itemCount: verses.length + 1,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16, left: 10, right: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '$bookName $_currentChapter',
                                            style: TextStyle(
                                              color: gold,
                                              fontSize: 26,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                        // Quick A- / A+ font size controls
                                        IconButton(
                                          tooltip: 'Smaller text',
                                          onPressed: _fontSize > 13
                                              ? () => setState(() => _fontSize -= 1.5)
                                              : null,
                                          icon: Icon(Icons.text_decrease_rounded,
                                              size: 18, color: textColor.withValues(alpha: 0.7)),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        IconButton(
                                          tooltip: 'Larger text',
                                          onPressed: _fontSize < 26
                                              ? () => setState(() => _fontSize += 1.5)
                                              : null,
                                          icon: Icon(Icons.text_increase_rounded,
                                              size: 18, color: textColor.withValues(alpha: 0.7)),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'King James Version • Tap to select, or long-press & drag for range',
                                      style: TextStyle(
                                        color: textColor.withValues(alpha: 0.55),
                                        fontSize: 12,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Divider(color: gold.withValues(alpha: 0.25), height: 1),
                                  ],
                                ),
                              );
                            }

                            final verse = verses[index - 1];
                            final key = _verseKeys.putIfAbsent(verse.verse, () => GlobalKey());
                            final isSelected = _selectedVerseNumbers.contains(verse.verse);
                            final highlightColor = storage.getHighlight(
                              verse.book,
                              verse.chapter,
                              verse.verse,
                            );
                            final isBookmarked = storage.isVerseBookmarked(
                              verse.book,
                              verse.chapter,
                              verse.verse,
                            );
                            final speakingVerse = VoiceReaderService.instance.activeVerse.value;
                            final isSpeaking = speakingVerse != null &&
                                speakingVerse.book == verse.book &&
                                speakingVerse.chapter == verse.chapter &&
                                speakingVerse.verse == verse.verse;

                            return Padding(
                              key: key,
                              padding: const EdgeInsets.only(bottom: 4),
                              child: VerseTextWidget(
                                verse: verse,
                                fontSize: _fontSize,
                                isSelected: isSelected,
                                isBookmarked: isBookmarked,
                                isSpeaking: isSpeaking,
                                highlightColor: highlightColor,
                                onTap: () => _toggleVerseSelection(verse.verse),
                                onLongPress: () => _startLongPressSelection(verse.verse),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
          ),

          // Multi-verse Selection Toolbar (24 highlight colors, Bookmark, Share, Listen, Notes)
          if (_selectedVerseNumbers.isNotEmpty)
            HighlightBottomSheet(
              selectedCount: _selectedVerseNumbers.length,
              selectionLabel: _selectionReferenceLabel(bookName),
              isBookmarked: _isSelectionBookmarked(),
              onColorSelected: _applyHighlightColor,
              onClearHighlight: _clearSelectedHighlights,
              onCancelSelection: () => setState(() => _selectedVerseNumbers.clear()),
              onToggleBookmark: () => _toggleSelectedBookmark(bookName),
              onShare: () => _shareSelectedVerses(verses),
              onReadAloud: () => _readSelectedAloud(verses),
              onCopy: () => _copySelectedVerses(verses),
              onSendToNotes: widget.onSendToNotes == null
                  ? null
                  : () {
                      final selected = _selectedVersesList(verses);
                      widget.onSendToNotes!(selected);
                      setState(() => _selectedVerseNumbers.clear());
                    },
            ),
        ],
      ),
    );
  }

  Widget _buildVoiceReaderBar(
    List<Verse> chapterVerses,
    Color surface,
    Color container,
    Color gold,
    Color textColor,
    bool isDark,
  ) {
    final voice = VoiceReaderService.instance;
    final state = voice.playbackState.value;
    final active = voice.activeVerse.value;
    final rate = voice.speechRate.value;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: surface,
        border: Border(bottom: BorderSide(color: gold.withValues(alpha: 0.28))),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.record_voice_over_rounded, color: gold, size: 18),
              const SizedBox(width: 8),
              if (state == VoicePlaybackState.stopped) ...[
                FilledButton.tonalIcon(
                  onPressed: () => _readChapterAloud(chapterVerses),
                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                  label: const Text('Read Chapter', style: TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(
                    backgroundColor: gold.withValues(alpha: 0.2),
                    foregroundColor: gold,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                  ),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: () => _readHighlightedAloud(chapterVerses),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    side: BorderSide(color: gold.withValues(alpha: 0.35)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Highlights', style: TextStyle(fontSize: 12)),
                ),
              ] else ...[
                IconButton(
                  tooltip: state == VoicePlaybackState.playing ? 'Pause' : 'Resume',
                  onPressed: () => voice.togglePlayPause(),
                  icon: Icon(
                    state == VoicePlaybackState.playing
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_filled_rounded,
                    color: gold,
                    size: 28,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Stop',
                  onPressed: () => voice.stop(),
                  icon: Icon(Icons.stop_circle_outlined,
                      color: textColor.withValues(alpha: 0.75), size: 24),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 8),
                Text(
                  active != null ? 'Reading ${active.reference}' : 'Reading...',
                  style: TextStyle(
                    color: gold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          // Speed selector
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Speed:',
                style: TextStyle(color: textColor.withValues(alpha: 0.65), fontSize: 11.5),
              ),
              const SizedBox(width: 6),
              for (final s in VoiceReaderService.speedOptions)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => voice.setSpeed(s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: rate == s ? gold : container,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${s}x',
                        style: TextStyle(
                          color: rate == s
                              ? (isDark ? AppTheme.navyBackground : Colors.white)
                              : textColor.withValues(alpha: 0.8),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
