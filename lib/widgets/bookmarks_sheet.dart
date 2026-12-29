import 'package:material_ui/material_ui.dart';
import '../models/bookmark.dart';
import '../services/bible_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

/// Modal bottom sheet displaying saved Scripture bookmarks (separate from highlights & notes).
class BookmarksSheet extends StatefulWidget {
  final void Function(Bookmark bookmark) onJumpToBookmark;
  final VoidCallback? onChanged;

  const BookmarksSheet({
    super.key,
    required this.onJumpToBookmark,
    this.onChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required void Function(Bookmark bookmark) onJumpToBookmark,
    VoidCallback? onChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BookmarksSheet(
        onJumpToBookmark: onJumpToBookmark,
        onChanged: onChanged,
      ),
    );
  }

  @override
  State<BookmarksSheet> createState() => _BookmarksSheetState();
}

class _BookmarksSheetState extends State<BookmarksSheet> {
  Future<void> _deleteBookmark(Bookmark bm) async {
    await StorageService.instance.removeBookmark(bm.id);
    widget.onChanged?.call();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = StorageService.instance.bookmarks;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = AppTheme.goldFor(Theme.of(context).brightness);
    final surface = isDark ? AppTheme.navySurface : AppTheme.parchmentSurface;
    final container = isDark ? AppTheme.navyContainer : AppTheme.parchmentContainer;
    final textColor = isDark ? const Color(0xFFE8EDF7) : AppTheme.lightInk;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.88,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: gold.withValues(alpha: 0.35))),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Icon(Icons.bookmarks_rounded, color: gold, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bookmarks (${bookmarks.length})',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: textColor.withValues(alpha: 0.65)),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: gold.withValues(alpha: 0.18)),
              Expanded(
                child: bookmarks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bookmark_border_rounded,
                                size: 48,
                                color: gold.withValues(alpha: 0.45),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'No bookmarks yet',
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tap any verse in the reader and choose Bookmark to save your place.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: textColor.withValues(alpha: 0.65),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.all(14),
                        itemCount: bookmarks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final bm = bookmarks[idx];
                          final verses = BibleService.instance.getVerseRange(
                            bm.book,
                            bm.chapter,
                            bm.startVerse,
                            bm.endVerse,
                          );
                          final preview = verses.isNotEmpty
                              ? verses.map((v) => v.plainText).join(' ')
                              : '';

                          return Material(
                            color: container,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                Navigator.of(context).pop();
                                widget.onJumpToBookmark(bm);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.bookmark_rounded, color: gold, size: 20),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            bm.reference,
                                            style: TextStyle(
                                              color: gold,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                          if (preview.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              preview,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: textColor.withValues(alpha: 0.8),
                                                fontSize: 13,
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove bookmark',
                                      onPressed: () => _deleteBookmark(bm),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        color: textColor.withValues(alpha: 0.55),
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
