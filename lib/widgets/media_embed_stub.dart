import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/media_url_service.dart';
import '../theme/app_theme.dart';

/// Cross-platform media card used on Windows ARM64, desktop, mobile, and tests.
/// Displays a large YouTube thumbnail (when available) and an "Open video" /
/// "Open website" button powered by url_launcher.
class MediaEmbedView extends StatelessWidget {
  final ResolvedMedia media;
  final String title;
  final bool isLiveStage;

  const MediaEmbedView({
    super.key,
    required this.media,
    required this.title,
    this.isLiveStage = false,
  });

  Future<void> _launch(BuildContext context) async {
    final uri = Uri.tryParse(media.url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open ${media.url}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final thumbUrl = media.thumbnailUrl;
    final isYouTube = media.kind == MediaKind.youtube;
    final displayTitle = title.trim().isNotEmpty
        ? title.trim()
        : (isYouTube ? 'YouTube Video' : 'Website');

    return Container(
      constraints: BoxConstraints(maxWidth: isLiveStage ? 860 : 560),
      padding: EdgeInsets.all(isLiveStage ? 28 : 16),
      decoration: BoxDecoration(
        color: AppTheme.navySurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.goldDark.withValues(alpha: 0.4),
          width: 1.4,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (thumbUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      thumbUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _fallbackBanner(isYouTube),
                    ),
                    Container(
                      color: Colors.black.withValues(alpha: 0.25),
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.navyBackground.withValues(alpha: 0.85),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.goldDark,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: AppTheme.goldDark,
                          size: 38,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            _fallbackBanner(isYouTube),
          SizedBox(height: isLiveStage ? 18 : 12),
          Text(
            displayTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: isLiveStage ? 24 : 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            media.url,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: isLiveStage ? 13 : 11.5,
            ),
          ),
          SizedBox(height: isLiveStage ? 18 : 12),
          FilledButton.icon(
            onPressed: () => _launch(context),
            icon: Icon(
              isYouTube ? Icons.play_circle_outline_rounded : Icons.open_in_new_rounded,
              size: 19,
            ),
            label: Text(isYouTube ? 'Open Video' : 'Open Website'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.goldDark,
              foregroundColor: AppTheme.navyBackground,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackBanner(bool isYouTube) {
    return Container(
      height: isLiveStage ? 220 : 120,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.navyContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isYouTube ? Icons.ondemand_video_rounded : Icons.public_rounded,
            color: AppTheme.goldDark,
            size: isLiveStage ? 56 : 36,
          ),
          const SizedBox(height: 8),
          Text(
            isYouTube ? 'YouTube Video' : 'Website Link',
            style: const TextStyle(
              color: AppTheme.goldDark,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
