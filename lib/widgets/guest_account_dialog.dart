import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

/// Optional sign-in / Guest Mode status dialog.
/// Guests can read, highlight, bookmark, take notes, listen, share, and teach
/// completely offline without signing in, and can copy/restore a JSON backup.
class GuestAccountDialog extends StatelessWidget {
  final VoidCallback? onDataRestored;

  const GuestAccountDialog({super.key, this.onDataRestored});

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onDataRestored,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => GuestAccountDialog(onDataRestored: onDataRestored),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = StorageService.instance;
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
          Icon(Icons.person_outline_rounded, color: gold, size: 22),
          const SizedBox(width: 10),
          Text(
            'Guest Mode (Local)',
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'You are reading in Guest Mode — no sign-in is required. '
              'Your highlights, bookmarks, study notes, and Teach Mode slides are saved locally on this device.',
              style: TextStyle(
                color: textColor.withValues(alpha: 0.82),
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: container,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: gold.withValues(alpha: 0.2)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _statTile('Highlights', storage.highlightCount, gold, textColor),
                  _statTile('Bookmarks', storage.bookmarks.length, gold, textColor),
                  _statTile('Notes', storage.notes.length, gold, textColor),
                  _statTile('Slides', storage.teachSlides.length, gold, textColor),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Cloud account sync is optional and lives in the web React edition. '
              'You can copy a local JSON backup below to move your study data between devices.',
              style: TextStyle(
                color: textColor.withValues(alpha: 0.65),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: () async {
            final json = storage.exportBackupJson();
            await Clipboard.setData(ClipboardData(text: json));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Study backup JSON copied to clipboard')),
              );
            }
          },
          icon: const Icon(Icons.download_rounded, size: 17),
          label: const Text('Copy Backup'),
          style: OutlinedButton.styleFrom(
            foregroundColor: gold,
            side: BorderSide(color: gold.withValues(alpha: 0.45)),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final data = await Clipboard.getData(Clipboard.kTextPlain);
            final raw = data?.text ?? '';
            if (raw.trim().isEmpty) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Clipboard is empty')),
                );
              }
              return;
            }
            try {
              await storage.importBackupJson(raw);
              onDataRestored?.call();
              if (context.mounted) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Study backup restored')),
                );
              }
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Clipboard does not contain valid backup JSON')),
                );
              }
            }
          },
          icon: const Icon(Icons.upload_rounded, size: 17),
          label: const Text('Restore'),
          style: OutlinedButton.styleFrom(
            foregroundColor: textColor,
            side: BorderSide(color: textColor.withValues(alpha: 0.25)),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Close', style: TextStyle(color: gold)),
        ),
      ],
    );
  }

  Widget _statTile(String label, int count, Color gold, Color textColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: TextStyle(
            color: gold,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.7),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
