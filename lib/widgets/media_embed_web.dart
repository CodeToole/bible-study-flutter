import 'dart:ui_web' as ui_web;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:web/web.dart' as web;
import '../services/media_url_service.dart';
import '../theme/app_theme.dart';

/// Web media embed using an HTML iframe via HtmlElementView,
/// with an "Open in new tab" fallback button.
class MediaEmbedView extends StatefulWidget {
  final ResolvedMedia media;
  final String title;
  final bool isLiveStage;

  const MediaEmbedView({
    super.key,
    required this.media,
    required this.title,
    this.isLiveStage = false,
  });

  @override
  State<MediaEmbedView> createState() => _MediaEmbedViewState();
}

class _MediaEmbedViewState extends State<MediaEmbedView> {
  static int _nextViewId = 0;
  late String _viewType;

  @override
  void initState() {
    super.initState();
    _registerIframe();
  }

  @override
  void didUpdateWidget(covariant MediaEmbedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media.embedUrl != widget.media.embedUrl ||
        oldWidget.title != widget.title) {
      _registerIframe();
    }
  }

  void _registerIframe() {
    _viewType = 'bible-media-iframe-${_nextViewId++}';
    final embedUrl = widget.media.embedUrl;
    final label = widget.title.trim().isNotEmpty
        ? widget.title.trim()
        : (widget.media.kind == MediaKind.youtube
            ? 'YouTube video'
            : 'Website');
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final iframe = web.HTMLIFrameElement()
        ..src = embedUrl
        ..title = label
        ..allow =
            'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share'
        ..allowFullscreen = true
        ..referrerPolicy = 'strict-origin-when-cross-origin'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.borderRadius = '12px'
        ..style.backgroundColor = '#0A1024';
      return iframe;
    });
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(widget.media.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWeb = widget.media.kind == MediaKind.web;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: HtmlElementView(viewType: _viewType),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isWeb)
              Flexible(
                child: Text(
                  'Some websites block embedding. ',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 11.5,
                  ),
                ),
              ),
            TextButton.icon(
              onPressed: _openExternal,
              icon: const Icon(
                Icons.open_in_new_rounded,
                size: 15,
                color: AppTheme.goldDark,
              ),
              label: const Text(
                'Open in new tab',
                style: TextStyle(color: AppTheme.goldDark, fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
