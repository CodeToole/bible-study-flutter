import 'package:material_ui/material_ui.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

/// Persistent bottom selection toolbar for multi-verse highlighting (24 colors),
/// bookmarking, sharing, voice reading, copying, and sending to Study Notes.
class HighlightBottomSheet extends StatefulWidget {
  final int selectedCount;
  final String? selectionLabel;
  final bool isBookmarked;
  final ValueChanged<Color> onColorSelected;
  final VoidCallback onClearHighlight;
  final VoidCallback onCancelSelection;
  final VoidCallback? onSendToNotes;
  final VoidCallback? onToggleBookmark;
  final VoidCallback? onShare;
  final VoidCallback? onReadAloud;
  final VoidCallback? onCopy;

  const HighlightBottomSheet({
    super.key,
    required this.selectedCount,
    this.selectionLabel,
    this.isBookmarked = false,
    required this.onColorSelected,
    required this.onClearHighlight,
    required this.onCancelSelection,
    this.onSendToNotes,
    this.onToggleBookmark,
    this.onShare,
    this.onReadAloud,
    this.onCopy,
  });

  @override
  State<HighlightBottomSheet> createState() => _HighlightBottomSheetState();
}

class _HighlightBottomSheetState extends State<HighlightBottomSheet> {
  bool _showAllColors = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final gold = AppTheme.goldFor(brightness);
    final surface = isDark ? AppTheme.navySurface : AppTheme.parchmentSurface;
    final container = isDark ? AppTheme.navyContainer : AppTheme.parchmentContainer;
    final textColor = isDark ? const Color(0xFFE8EDF7) : AppTheme.lightInk;
    final swatches = StorageService.highlightSwatches;

    final headerText = widget.selectionLabel ??
        (widget.selectedCount == 1
            ? '1 verse selected'
            : '${widget.selectedCount} verses selected');

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: surface,
        border: Border(
          top: BorderSide(color: gold.withValues(alpha: 0.45), width: 1.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row: reference + expand palette + cancel
            Row(
              children: [
                Icon(Icons.touch_app_rounded, color: gold, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    headerText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _showAllColors = !_showAllColors),
                  icon: Icon(
                    _showAllColors ? Icons.unfold_less : Icons.palette_outlined,
                    size: 15,
                  ),
                  label: Text(
                    _showAllColors ? 'Compact' : 'All 24',
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: gold,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                IconButton(
                  tooltip: 'Clear selection',
                  onPressed: widget.onCancelSelection,
                  icon: Icon(Icons.close, size: 19, color: textColor.withValues(alpha: 0.7)),
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Quick actions row (Bookmark, Share, Listen, Notes, Copy)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (widget.onToggleBookmark != null)
                    _actionChip(
                      icon: widget.isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      label: widget.isBookmarked ? 'Bookmarked' : 'Bookmark',
                      highlighted: widget.isBookmarked,
                      gold: gold,
                      container: container,
                      textColor: textColor,
                      onTap: widget.onToggleBookmark!,
                    ),
                  if (widget.onShare != null) ...[
                    const SizedBox(width: 6),
                    _actionChip(
                      icon: Icons.share_rounded,
                      label: 'Share',
                      gold: gold,
                      container: container,
                      textColor: textColor,
                      onTap: widget.onShare!,
                    ),
                  ],
                  if (widget.onReadAloud != null) ...[
                    const SizedBox(width: 6),
                    _actionChip(
                      icon: Icons.volume_up_rounded,
                      label: 'Listen',
                      gold: gold,
                      container: container,
                      textColor: textColor,
                      onTap: widget.onReadAloud!,
                    ),
                  ],
                  if (widget.onSendToNotes != null) ...[
                    const SizedBox(width: 6),
                    _actionChip(
                      icon: Icons.note_add_rounded,
                      label: 'To Notes',
                      gold: gold,
                      container: container,
                      textColor: textColor,
                      onTap: widget.onSendToNotes!,
                    ),
                  ],
                  if (widget.onCopy != null) ...[
                    const SizedBox(width: 6),
                    _actionChip(
                      icon: Icons.copy_rounded,
                      label: 'Copy',
                      gold: gold,
                      container: container,
                      textColor: textColor,
                      onTap: widget.onCopy!,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 24 Highlight Color Swatches (scroll row or expanded wrap grid)
            if (_showAllColors)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final swatch in swatches)
                    _buildColorChip(swatch.color, swatch.label, textColor),
                  _buildClearChip(container, textColor),
                ],
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (final swatch in swatches)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: _buildColorChip(swatch.color, swatch.label, textColor),
                      ),
                    _buildClearChip(container, textColor),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _actionChip({
    required IconData icon,
    required String label,
    required Color gold,
    required Color container,
    required Color textColor,
    required VoidCallback onTap,
    bool highlighted = false,
  }) {
    return Material(
      color: highlighted ? gold.withValues(alpha: 0.22) : container,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: highlighted ? gold : gold.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: gold),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: highlighted ? gold : textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildColorChip(Color color, String label, Color textColor) {
    return Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => widget.onColorSelected(color),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.75),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.72),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClearChip(Color container, Color textColor) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: widget.onClearHighlight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: container,
                shape: BoxShape.circle,
                border: Border.all(color: textColor.withValues(alpha: 0.3), width: 1),
              ),
              child: Icon(
                Icons.format_color_reset,
                color: textColor.withValues(alpha: 0.8),
                size: 15,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Clear',
              style: TextStyle(
                color: textColor.withValues(alpha: 0.72),
                fontSize: 9.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
