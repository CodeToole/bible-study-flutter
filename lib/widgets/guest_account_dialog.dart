import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../services/auth_sync_service.dart';
import '../services/firebase_bridge.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

/// Account & Sync dialog: supports optional Google Sign-In with Cloud Firestore
/// sync (on Web) while keeping Guest Mode + JSON backup/restore as the default.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.navySurface : AppTheme.parchmentSurface;
    final cardBg = isDark ? AppTheme.navyContainer : AppTheme.parchmentContainer;
    final gold = isDark ? AppTheme.goldDark : AppTheme.goldLight;
    final textColor = isDark ? Colors.white : AppTheme.lightInk;
    final storage = StorageService.instance;
    final auth = AuthSyncService.instance;

    return ValueListenableBuilder<CloudUser?>(
      valueListenable: auth.userNotifier,
      builder: (context, user, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: auth.busyNotifier,
          builder: (context, busy, _) {
            return ValueListenableBuilder<String?>(
              valueListenable: auth.errorNotifier,
              builder: (context, error, _) {
                return ValueListenableBuilder<String?>(
                  valueListenable: auth.statusNotifier,
                  builder: (context, status, _) {
                    return AlertDialog(
                      backgroundColor: bg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: gold.withValues(alpha: 0.35)),
                      ),
                      title: Row(
                        children: [
                          Icon(
                            user != null
                                ? Icons.verified_user_outlined
                                : Icons.person_outline_rounded,
                            color: gold,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              user != null ? 'Google Account' : 'Guest Mode',
                              style: TextStyle(
                                color: gold,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      content: SizedBox(
                        width: 440,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (user != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: gold.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor:
                                            gold.withValues(alpha: 0.2),
                                        foregroundColor: gold,
                                        child: Text(
                                          (user.displayName.isNotEmpty
                                                  ? user.displayName[0]
                                                  : user.email.isNotEmpty
                                                      ? user.email[0]
                                                      : 'G')
                                              .toUpperCase(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              user.displayName.isNotEmpty
                                                  ? user.displayName
                                                  : 'Signed-in Reader',
                                              style: TextStyle(
                                                color: textColor,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                            if (user.email.isNotEmpty)
                                              Text(
                                                user.email,
                                                style: TextStyle(
                                                  color: textColor.withValues(
                                                    alpha: 0.72,
                                                  ),
                                                  fontSize: 12,
                                                ),
                                              ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Cloud Firestore sync active (shared with React web app)',
                                              style: TextStyle(
                                                color: gold,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: busy
                                            ? null
                                            : () async {
                                                await auth.refreshFromCloud();
                                                onDataRestored?.call();
                                              },
                                        icon: const Icon(
                                          Icons.sync_rounded,
                                          size: 17,
                                        ),
                                        label: const Text('Sync Now'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: gold,
                                          side: BorderSide(
                                            color: gold.withValues(alpha: 0.45),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: busy
                                            ? null
                                            : () async {
                                                await auth.signOut();
                                                onDataRestored?.call();
                                              },
                                        icon: const Icon(
                                          Icons.logout_rounded,
                                          size: 17,
                                        ),
                                        label: const Text('Sign Out'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: textColor,
                                          side: BorderSide(
                                            color: textColor.withValues(
                                              alpha: 0.25,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                Text(
                                  'You are reading in Guest Mode. All highlights, bookmarks, notes, and Teach Mode slides save automatically on this device with no sign-in required.',
                                  style: TextStyle(
                                    color: textColor.withValues(alpha: 0.88),
                                    fontSize: 13.5,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (auth.isSupported) ...[
                                  FilledButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () async {
                                            final ok =
                                                await auth.signInWithGoogle();
                                            if (ok) {
                                              onDataRestored?.call();
                                            }
                                          },
                                    icon: busy
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.login_rounded,
                                            size: 18,
                                          ),
                                    label: Text(
                                      busy
                                          ? 'Signing in...'
                                          : 'Continue with Google',
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: gold,
                                      foregroundColor: isDark
                                          ? AppTheme.navyBackground
                                          : Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Sign in to sync highlights, bookmarks, and study notes with your account. Local guest items merge automatically.',
                                    style: TextStyle(
                                      color: textColor.withValues(alpha: 0.65),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ] else ...[
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: gold.withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.info_outline_rounded,
                                          color: gold,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            auth.unsupportedMessage,
                                            style: TextStyle(
                                              color: textColor.withValues(
                                                alpha: 0.85,
                                              ),
                                              fontSize: 12,
                                              height: 1.35,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                              if (status != null && status.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  status,
                                  style: TextStyle(
                                    color: gold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (error != null && error.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  error,
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _statTile(
                                      'Highlights',
                                      storage.highlightCount,
                                      gold,
                                      textColor,
                                    ),
                                    _statTile(
                                      'Bookmarks',
                                      storage.bookmarks.length,
                                      gold,
                                      textColor,
                                    ),
                                    _statTile(
                                      'Notes',
                                      storage.notes.length,
                                      gold,
                                      textColor,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'You can also copy a JSON backup of your study data or restore one from your clipboard.',
                                style: TextStyle(
                                  color: textColor.withValues(alpha: 0.68),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      actions: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final backup = storage.exportBackupJson();
                            await Clipboard.setData(
                              ClipboardData(text: backup),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Study backup JSON copied to clipboard',
                                  ),
                                ),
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
                            final data = await Clipboard.getData(
                              Clipboard.kTextPlain,
                            );
                            final raw = data?.text ?? '';
                            if (raw.trim().isEmpty) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Clipboard is empty'),
                                  ),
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
                                  const SnackBar(
                                    content: Text('Study backup restored'),
                                  ),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Clipboard does not contain valid backup JSON',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.upload_rounded, size: 17),
                          label: const Text('Restore'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textColor,
                            side: BorderSide(
                              color: textColor.withValues(alpha: 0.25),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text('Close', style: TextStyle(color: gold)),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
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
