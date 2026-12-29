import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../models/verse.dart';
import '../services/share_link_service.dart';
import '../theme/app_theme.dart';

/// Modal dialog for sharing one or more selected verses with clean USFM links
/// (e.g. https://bible-study-app-74105.web.app/bible/PRO.27.17-19).
class ShareVerseDialog extends StatelessWidget {
  final List<Verse> verses;

  const ShareVerseDialog({super.key, required this.verses});

  static Future<void> show(BuildContext context, List<Verse> verses) {
    if (verses.isEmpty) return Future.value();
    return showDialog<void>(
      context: context,
      builder: (_) => ShareVerseDialog(verses: verses),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...verses]..sort((a, b) => a.verse.compareTo(b.verse));
    final first = sorted.first;
    final last = sorted.last;
    final ref = first.verse == last.verse
        ? '${first.bookName} ${first.chapter}:${first.verse}'
        : '${first.bookName} ${first.chapter}:${first.verse}-${last.verse}';

    final shareUrl = ShareLinkService.buildShareUrl(
          bookNumber: first.book,
          chapter: first.chapter,
          startVerse: first.verse,
          endVerse: last.verse,
        ) ??
        ShareLinkService.defaultWebOrigin;

    final formattedText = ShareLinkService.formatShareText(
      verses: sorted,
      shareUrl: shareUrl,
    );

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = AppTheme.goldFor(Theme.of(context).brightness);
    final surface = isDark ? AppTheme.navySurface : AppTheme.parchmentSurface;
    final container = isDark ? AppTheme.navyContainer : AppTheme.parchmentContainer;
    final textColor = isDark ? const Color(0xFFE8EDF7) : AppTheme.lightInk;

    return AlertDialog(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: gold.withValues(alpha: 0.35)),
      ),
      title: Row(
        children: [
          Icon(Icons.share_rounded, color: gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Share $ref',
              style: TextStyle(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close, color: textColor.withValues(alpha: 0.65), size: 20),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Formatted verse preview card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: container,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: gold.withValues(alpha: 0.28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sorted.length == 1
                          ? '"${first.plainText}"'
                          : sorted.map((v) => '${v.verse} ${v.plainText}').join(' '),
                      style: TextStyle(
                        color: textColor,
                        fontSize: 14.5,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '— $ref (KJV)',
                      style: TextStyle(
                        color: gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Clean link display
              Text(
                'Direct Verse Link',
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.7),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: container,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: gold.withValues(alpha: 0.2)),
                ),
                child: SelectableText(
                  shareUrl,
                  style: TextStyle(
                    color: gold,
                    fontSize: 12.5,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: shareUrl));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Verse link copied to clipboard'),
                  duration: Duration(seconds: 2),
                ),
              );
            }
          },
          icon: const Icon(Icons.link_rounded, size: 17),
          label: const Text('Copy Link'),
          style: OutlinedButton.styleFrom(
            foregroundColor: gold,
            side: BorderSide(color: gold.withValues(alpha: 0.5)),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: formattedText));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Verse text & link copied'),
                  duration: Duration(seconds: 2),
                ),
              );
            }
          },
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('Copy Text'),
          style: OutlinedButton.styleFrom(
            foregroundColor: textColor,
            side: BorderSide(color: textColor.withValues(alpha: 0.25)),
          ),
        ),
        FilledButton.icon(
          onPressed: () async {
            final box = context.findRenderObject() as RenderBox?;
            final origin =
                box != null ? (box.localToGlobal(Offset.zero) & box.size) : null;
            try {
              await SharePlus.instance.share(
                ShareParams(
                  text: formattedText,
                  subject: '$ref (KJV)',
                  sharePositionOrigin: origin,
                ),
              );
            } catch (_) {
              await Clipboard.setData(ClipboardData(text: formattedText));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied verse to clipboard')),
                );
              }
            }
          },
          icon: const Icon(Icons.ios_share_rounded, size: 17),
          label: const Text('Share'),
          style: FilledButton.styleFrom(
            backgroundColor: gold,
            foregroundColor: isDark ? AppTheme.navyBackground : Colors.white,
          ),
        ),
      ],
    );
  }
}
