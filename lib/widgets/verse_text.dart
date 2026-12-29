import 'package:material_ui/material_ui.dart';
import '../models/verse.dart';
import '../theme/app_theme.dart';

/// Renders a Bible verse with clean KJV red-letter formatting for Christ's speech,
/// gold verse numbers, bookmark ribbon indicator, voice-reader active state,
/// and support for 24-color highlights and multi-selection in Dark & Light themes.
class VerseTextWidget extends StatelessWidget {
  final Verse verse;
  final bool showVerseNumber;
  final bool isSelected;
  final bool isBookmarked;
  final bool isSpeaking;
  final Color? highlightColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double fontSize;

  const VerseTextWidget({
    super.key,
    required this.verse,
    this.showVerseNumber = true,
    this.isSelected = false,
    this.isBookmarked = false,
    this.isSpeaking = false,
    this.highlightColor,
    this.onTap,
    this.onLongPress,
    this.fontSize = 16.5,
  });

  // Backwards-compatible palette constants
  static const Color goldVerseColor = AppTheme.goldDark;
  static const Color redLetterColor = AppTheme.redLetterDark;
  static const Color standardTextColor = Color(0xFFE8EDF7);
  static const Color italicBracketColor = Color(0xFFB6C2D9);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final goldColor = AppTheme.goldFor(brightness);
    final baseTextColor = isDark ? standardTextColor : AppTheme.lightInk;
    final redColor = AppTheme.redLetterFor(
      brightness,
      isHighlighted: highlightColor != null || isSelected,
    );

    final List<InlineSpan> spans = [];

    if (showVerseNumber) {
      spans.add(
        TextSpan(
          text: '${verse.verse} ',
          style: TextStyle(
            color: goldColor,
            fontWeight: FontWeight.bold,
            fontSize: fontSize * 0.88,
            letterSpacing: 0.4,
          ),
        ),
      );
    }

    spans.addAll(
      tokenizeVerseText(
        verse.text,
        baseFontSize: fontSize,
        standardColor: baseTextColor,
        redColor: redColor,
      ),
    );

    Color? backgroundColor;
    if (isSpeaking) {
      backgroundColor = goldColor.withValues(alpha: isDark ? 0.24 : 0.22);
    } else if (isSelected) {
      backgroundColor = goldColor.withValues(alpha: isDark ? 0.20 : 0.18);
    } else if (highlightColor != null) {
      backgroundColor = highlightColor!.withValues(alpha: isDark ? 0.28 : 0.34);
    }

    Border? border;
    if (isSpeaking) {
      border = Border.all(color: goldColor, width: 1.6);
    } else if (isSelected) {
      border = Border.all(color: goldColor.withValues(alpha: 0.7), width: 1.3);
    } else if (highlightColor != null) {
      border = Border(left: BorderSide(color: highlightColor!, width: 3.5));
    }

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      splashColor: goldColor.withValues(alpha: 0.15),
      highlightColor: goldColor.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(8),
          border: border,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: RichText(
                text: TextSpan(
                  children: spans,
                  style: TextStyle(
                    color: baseTextColor,
                    fontSize: fontSize,
                    height: 1.62,
                    fontFamily: 'Roboto',
                  ),
                ),
              ),
            ),
            if (isSpeaking)
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 3),
                child: Icon(
                  Icons.volume_up_rounded,
                  size: 16,
                  color: goldColor,
                ),
              ),
            if (isBookmarked)
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 3),
                child: Tooltip(
                  message: 'Bookmarked',
                  child: Icon(
                    Icons.bookmark_rounded,
                    size: 16,
                    color: goldColor,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Parses raw KJV verse text into clean TextSpans with red-letter runs for
  /// Jesus' words (‹...› / ‹...›) and removes all formatting markers
  /// (‹, ›, ¶, [, ]) so no raw markup is ever visible.
  static List<InlineSpan> tokenizeVerseText(
    String text, {
    double baseFontSize = 16.5,
    Color standardColor = standardTextColor,
    Color redColor = redLetterColor,
  }) {
    final List<InlineSpan> spans = [];
    final buffer = StringBuffer();
    bool inRed = false;

    void flush() {
      if (buffer.isEmpty) return;
      final segment = buffer.toString();
      buffer.clear();
      spans.add(
        TextSpan(
          text: segment,
          style: TextStyle(
            color: inRed ? redColor : standardColor,
            fontSize: baseFontSize,
          ),
        ),
      );
    }

    for (int i = 0; i < text.length; i++) {
      final ch = text[i];
      if (ch == '‹' || ch == '\u2039') {
        flush();
        inRed = true;
      } else if (ch == '›' || ch == '\u203a') {
        flush();
        inRed = false;
      } else if (ch == '¶' || ch == '\u00b6' || ch == '[' || ch == ']') {
        // Strip pilcrows and supplied-word brackets cleanly for modern KJV display
        continue;
      } else {
        buffer.write(ch);
      }
    }
    flush();

    return spans;
  }
}
