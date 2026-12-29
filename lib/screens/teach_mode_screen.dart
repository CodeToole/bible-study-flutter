import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import '../models/teach_slide.dart';
import '../services/scripture_parser.dart';
import '../services/media_url_service.dart';
import '../services/storage_service.dart';
import '../widgets/media_embed_view.dart';
import '../theme/app_theme.dart';

enum PresentationTheme { navyGold, deepBlack, warmParchment }

/// Teach Mode: EasyWorship-inspired slide schedule, quick templates,
/// KJV Scripture quick-add, Simple/Full Console progressive disclosure,
/// and Fullscreen Go Live audience view with keyboard controls.
class TeachModeScreen extends StatefulWidget {
  const TeachModeScreen({super.key});

  @override
  State<TeachModeScreen> createState() => _TeachModeScreenState();
}

class _TeachModeScreenState extends State<TeachModeScreen> {
  final List<TeachSlide> _slides = [];
  int _selectedIndex = 0;
  bool _fullConsole = false;
  bool _blackout = false;
  bool _clearText = false;
  PresentationTheme _presTheme = PresentationTheme.navyGold;

  final TextEditingController _scriptureRefController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fullConsole = StorageService.instance.teachFullConsole;
    final saved = StorageService.instance.teachSlides;
    if (saved.isNotEmpty) {
      _slides.addAll(saved);
    } else {
      _slides.addAll([
        const TeachSlide(
          id: 'welcome_default',
          kind: TeachSlideKind.welcome,
          title: 'Welcome to Bible Study',
          body: 'Open your Bible or follow along on screen.',
        ),
        const TeachSlide(
          id: 'scripture_default',
          kind: TeachSlideKind.scripture,
          title: 'Proverbs 27:17 (KJV)',
          reference: 'Proverbs 27:17',
          body: 'Iron sharpeneth iron; so a man sharpeneth the countenance of his friend.',
        ),
      ]);
    }
    _syncEditorToSelected();
  }

  @override
  void dispose() {
    _scriptureRefController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _syncEditorToSelected() {
    if (_slides.isEmpty) {
      _titleController.clear();
      _bodyController.clear();
      _urlController.clear();
      return;
    }
    _selectedIndex = _selectedIndex.clamp(0, _slides.length - 1);
    final slide = _slides[_selectedIndex];
    _titleController.text = slide.title;
    _bodyController.text = slide.body;
    _urlController.text = slide.url;
  }

  Future<void> _persistSlides() async {
    await StorageService.instance.saveTeachSlides(_slides);
  }

  void _addTemplate(TeachSlideKind kind) {
    final id = 'slide_${DateTime.now().microsecondsSinceEpoch}';
    final TeachSlide slide = switch (kind) {
      TeachSlideKind.welcome => TeachSlide(
          id: id,
          kind: kind,
          title: 'Welcome',
          body: 'We are glad you are here today.',
        ),
      TeachSlideKind.scripture => TeachSlide(
          id: id,
          kind: kind,
          title: 'John 3:16 (KJV)',
          reference: 'John 3:16',
          body:
              'For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life.',
        ),
      TeachSlideKind.media => TeachSlide(
          id: id,
          kind: kind,
          title: 'Video or website',
          body: 'Paste a YouTube or website link to show on stage.',
          url: MediaUrlService.placeholderUrl,
        ),
      TeachSlideKind.point => TeachSlide(
          id: id,
          kind: kind,
          title: 'Key Point',
          body: 'Write your main teaching point here.',
        ),
      TeachSlideKind.callToAction => TeachSlide(
          id: id,
          kind: kind,
          title: 'Reflection & Prayer',
          body: 'How will you apply this passage this week?',
        ),
      TeachSlideKind.blank => TeachSlide(
          id: id,
          kind: kind,
          title: 'Blank Slide',
          body: '',
        ),
    };
    setState(() {
      _slides.add(slide);
      _selectedIndex = _slides.length - 1;
      _syncEditorToSelected();
    });
    _persistSlides();
  }

  void _addScriptureFromInput() {
    final input = _scriptureRefController.text.trim();
    if (input.isEmpty) return;
    final parsed = ScriptureParser.parse(input);
    if (parsed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No valid Scripture reference found (e.g. "John 3:16" or "Proverbs 27:17-19").'),
        ),
      );
      return;
    }

    setState(() {
      for (final ref in parsed) {
        final body = ref.verses.length == 1
            ? ref.verses.first.plainText
            : ref.verses.map((v) => '${v.verse} ${v.plainText}').join(' ');
        _slides.add(
          TeachSlide(
            id: 'scr_${DateTime.now().microsecondsSinceEpoch}_${_slides.length}',
            kind: TeachSlideKind.scripture,
            title: '${ref.referenceLabel} (KJV)',
            reference: ref.referenceLabel,
            body: body,
          ),
        );
      }
      _selectedIndex = _slides.length - 1;
      _scriptureRefController.clear();
      _syncEditorToSelected();
    });
    _persistSlides();
  }

  void _updateCurrentSlide() {
    if (_slides.isEmpty) return;
    setState(() {
      _slides[_selectedIndex] = _slides[_selectedIndex].copyWith(
        title: _titleController.text,
        body: _bodyController.text,
        url: _urlController.text.trim(),
      );
    });
    _persistSlides();
  }

  void _deleteSlide(int index) {
    setState(() {
      _slides.removeAt(index);
      if (_selectedIndex >= _slides.length) {
        _selectedIndex = _slides.isEmpty ? 0 : _slides.length - 1;
      }
      _syncEditorToSelected();
    });
    _persistSlides();
  }

  void _moveSlide(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _slides.length) return;
    setState(() {
      final item = _slides.removeAt(index);
      _slides.insert(target, item);
      _selectedIndex = target;
    });
    _persistSlides();
  }

  void _openGoLive() {
    if (_slides.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _GoLivePresentationScreen(
          slides: List<TeachSlide>.from(_slides),
          initialIndex: _selectedIndex,
          initialTheme: _presTheme,
          initialBlackout: _blackout,
          initialClearText: _clearText,
          onIndexChanged: (idx) {
            if (mounted) {
              setState(() {
                _selectedIndex = idx;
                _syncEditorToSelected();
              });
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final gold = AppTheme.goldFor(brightness);
    final surface = isDark ? AppTheme.navySurface : AppTheme.parchmentSurface;
    final container = isDark ? AppTheme.navyContainer : AppTheme.parchmentContainer;
    final textColor = isDark ? const Color(0xFFE8EDF7) : AppTheme.lightInk;
    final isWide = MediaQuery.of(context).size.width >= 820;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.present_to_all_rounded, color: gold, size: 22),
            const SizedBox(width: 10),
            const Text('Teach Mode', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Simple', style: TextStyle(fontSize: 12))),
              ButtonSegment(value: true, label: Text('Full Console', style: TextStyle(fontSize: 12))),
            ],
            selected: {_fullConsole},
            onSelectionChanged: (sel) {
              final next = sel.first;
              setState(() => _fullConsole = next);
              StorageService.instance.setTeachFullConsole(next);
            },
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? (isDark ? AppTheme.navyBackground : Colors.white)
                    : textColor,
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected) ? gold : container,
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: _slides.isEmpty ? null : _openGoLive,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Go Live'),
            style: FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: isDark ? AppTheme.navyBackground : Colors.white,
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 310,
                  child: _buildScheduleColumn(surface, container, gold, textColor),
                ),
                VerticalDivider(width: 1, color: gold.withValues(alpha: 0.2)),
                Expanded(
                  child: _buildStageAndEditor(surface, container, gold, textColor, isDark),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                _buildStagePreviewCard(gold),
                const SizedBox(height: 12),
                _buildQuickControls(container, gold, textColor, isDark),
                const SizedBox(height: 16),
                _buildScriptureQuickAdd(container, gold, textColor),
                const SizedBox(height: 12),
                _buildTemplatesRow(container, gold, textColor),
                const SizedBox(height: 16),
                if (_slides.isNotEmpty) ...[
                  _buildSlideEditor(surface, container, gold, textColor),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Slide Schedule (${_slides.length})',
                  style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                ..._buildSlideTiles(container, gold, textColor),
              ],
            ),
    );
  }

  Widget _buildScheduleColumn(
    Color surface,
    Color container,
    Color gold,
    Color textColor,
  ) {
    return Container(
      color: surface,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildScriptureQuickAdd(container, gold, textColor),
          const SizedBox(height: 10),
          _buildTemplatesRow(container, gold, textColor),
          const SizedBox(height: 12),
          Text(
            'Schedule (${_slides.length})',
            style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: _buildSlideTiles(container, gold, textColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStageAndEditor(
    Color surface,
    Color container,
    Color gold,
    Color textColor,
    bool isDark,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStagePreviewCard(gold),
          const SizedBox(height: 12),
          _buildQuickControls(container, gold, textColor, isDark),
          const SizedBox(height: 18),
          if (_slides.isNotEmpty) _buildSlideEditor(surface, container, gold, textColor),
        ],
      ),
    );
  }

  Widget _buildScriptureQuickAdd(Color container, Color gold, Color textColor) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _scriptureRefController,
            onSubmitted: (_) => _addScriptureFromInput(),
            style: TextStyle(color: textColor, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Add Scripture (e.g. John 3:16)',
              hintStyle: TextStyle(color: textColor.withValues(alpha: 0.45), fontSize: 12.5),
              filled: true,
              fillColor: container,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: gold.withValues(alpha: 0.25)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton.filled(
          tooltip: 'Add KJV Scripture Slide',
          onPressed: _addScriptureFromInput,
          icon: const Icon(Icons.add_rounded, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: gold,
            foregroundColor: AppTheme.navyBackground,
          ),
        ),
      ],
    );
  }

  Widget _buildTemplatesRow(Color container, Color gold, Color textColor) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _templateChip('Welcome', TeachSlideKind.welcome, container, gold, textColor),
        _templateChip('Point', TeachSlideKind.point, container, gold, textColor),
        _templateChip('Scripture', TeachSlideKind.scripture, container, gold, textColor),
        _templateChip('Video / Link', TeachSlideKind.media, container, gold, textColor),
        if (_fullConsole) ...[
          _templateChip('Call to Action', TeachSlideKind.callToAction, container, gold, textColor),
          _templateChip('Blank', TeachSlideKind.blank, container, gold, textColor),
        ],
      ],
    );
  }

  Widget _templateChip(
    String label,
    TeachSlideKind kind,
    Color container,
    Color gold,
    Color textColor,
  ) {
    return ActionChip(
      avatar: Icon(Icons.add_circle_outline, size: 15, color: gold),
      label: Text(label, style: TextStyle(color: textColor, fontSize: 11.5)),
      backgroundColor: container,
      side: BorderSide(color: gold.withValues(alpha: 0.25)),
      visualDensity: VisualDensity.compact,
      onPressed: () => _addTemplate(kind),
    );
  }

  List<Widget> _buildSlideTiles(Color container, Color gold, Color textColor) {
    return [
      for (int i = 0; i < _slides.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Material(
            color: i == _selectedIndex ? gold.withValues(alpha: 0.18) : container,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                setState(() {
                  _selectedIndex = i;
                  _syncEditorToSelected();
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: i == _selectedIndex ? gold : gold.withValues(alpha: 0.15),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      '${i + 1}.',
                      style: TextStyle(
                        color: gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _slides[i].title.isEmpty ? 'Untitled' : _slides[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          if (_slides[i].body.isNotEmpty)
                            Text(
                              _slides[i].body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor.withValues(alpha: 0.6),
                                fontSize: 11.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_fullConsole) ...[
                      IconButton(
                        icon: Icon(Icons.arrow_upward, size: 15, color: textColor.withValues(alpha: 0.6)),
                        onPressed: i > 0 ? () => _moveSlide(i, -1) : null,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                      ),
                      IconButton(
                        icon: Icon(Icons.arrow_downward, size: 15, color: textColor.withValues(alpha: 0.6)),
                        onPressed: i < _slides.length - 1 ? () => _moveSlide(i, 1) : null,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                      ),
                    ],
                    IconButton(
                      icon: Icon(Icons.delete_outline, size: 16, color: textColor.withValues(alpha: 0.55)),
                      onPressed: () => _deleteSlide(i),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _buildStagePreviewCard(Color gold) {
    final slide = _slides.isNotEmpty ? _slides[_selectedIndex] : null;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: _SlideCanvas(
        slide: slide,
        theme: _presTheme,
        blackout: _blackout,
        clearText: _clearText,
        isFullscreen: false,
      ),
    );
  }

  Widget _buildQuickControls(
    Color container,
    Color gold,
    Color textColor,
    bool isDark,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: _selectedIndex > 0
              ? () {
                  setState(() {
                    _selectedIndex--;
                    _syncEditorToSelected();
                  });
                }
              : null,
          icon: const Icon(Icons.skip_previous_rounded, size: 18),
          label: const Text('Prev'),
        ),
        OutlinedButton.icon(
          onPressed: _selectedIndex < _slides.length - 1
              ? () {
                  setState(() {
                    _selectedIndex++;
                    _syncEditorToSelected();
                  });
                }
              : null,
          icon: const Icon(Icons.skip_next_rounded, size: 18),
          label: const Text('Next'),
        ),
        if (_fullConsole) ...[
          FilterChip(
            label: const Text('Blackout'),
            selected: _blackout,
            onSelected: (v) => setState(() => _blackout = v),
            selectedColor: gold.withValues(alpha: 0.25),
          ),
          FilterChip(
            label: const Text('Clear Text'),
            selected: _clearText,
            onSelected: (v) => setState(() => _clearText = v),
            selectedColor: gold.withValues(alpha: 0.25),
          ),
          DropdownButton<PresentationTheme>(
            value: _presTheme,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: PresentationTheme.navyGold, child: Text('Navy & Gold')),
              DropdownMenuItem(value: PresentationTheme.deepBlack, child: Text('Deep Black')),
              DropdownMenuItem(value: PresentationTheme.warmParchment, child: Text('Parchment')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _presTheme = v);
            },
          ),
        ],
      ],
    );
  }

  Widget _buildSlideEditor(
    Color surface,
    Color container,
    Color gold,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: gold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Edit Slide ${_selectedIndex + 1}',
            style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 13.5),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleController,
            onChanged: (_) => _updateCurrentSlide(),
            style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              labelText: 'Slide Title / Reference',
              filled: true,
              fillColor: container,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          if (_slides.isNotEmpty && _slides[_selectedIndex].kind == TeachSlideKind.media) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _urlController,
              onChanged: (_) => _updateCurrentSlide(),
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                labelText: 'YouTube or Website URL',
                hintText: 'https://www.youtube.com/watch?v=... or https://example.com',
                prefixIcon: Icon(Icons.link_rounded, color: gold, size: 19),
                filled: true,
                fillColor: container,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 6),
            Builder(
              builder: (_) {
                final resolved = MediaUrlService.resolveMediaUrl(_urlController.text);
                final label = resolved == null
                    ? 'Enter a valid YouTube or https:// website link'
                    : resolved.kind == MediaKind.youtube
                        ? 'YouTube video ready (embeds on web, opens on desktop)'
                        : 'Website link ready (embeds on web, opens on desktop)';
                final icon = resolved == null
                    ? Icons.error_outline_rounded
                    : resolved.kind == MediaKind.youtube
                        ? Icons.ondemand_video_rounded
                        : Icons.public_rounded;
                return Row(
                  children: [
                    Icon(icon, size: 15, color: resolved == null ? Colors.orangeAccent : gold),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: resolved == null
                              ? Colors.orangeAccent
                              : textColor.withValues(alpha: 0.72),
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _bodyController,
            onChanged: (_) => _updateCurrentSlide(),
            maxLines: 4,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              labelText: 'Slide Body',
              filled: true,
              fillColor: container,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlideCanvas extends StatelessWidget {
  final TeachSlide? slide;
  final PresentationTheme theme;
  final bool blackout;
  final bool clearText;
  final bool isFullscreen;

  const _SlideCanvas({
    required this.slide,
    required this.theme,
    required this.blackout,
    required this.clearText,
    required this.isFullscreen,
  });

  @override
  Widget build(BuildContext context) {
    if (blackout) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: isFullscreen ? null : BorderRadius.circular(14),
        ),
      );
    }

    final Color bg;
    final Color accent;
    final Color bodyColor;
    switch (theme) {
      case PresentationTheme.navyGold:
        bg = AppTheme.navyBackground;
        accent = AppTheme.goldDark;
        bodyColor = const Color(0xFFF3F6FC);
      case PresentationTheme.deepBlack:
        bg = const Color(0xFF050507);
        accent = AppTheme.goldBright;
        bodyColor = Colors.white;
      case PresentationTheme.warmParchment:
        bg = AppTheme.parchmentBackground;
        accent = AppTheme.goldLight;
        bodyColor = AppTheme.lightInk;
    }

    return Container(
      padding: EdgeInsets.all(isFullscreen ? 48 : 24),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: isFullscreen ? null : BorderRadius.circular(14),
        border: isFullscreen ? null : Border.all(color: accent.withValues(alpha: 0.4), width: 1.5),
      ),
      child: clearText || slide == null
          ? const SizedBox.shrink()
          : slide!.kind == TeachSlideKind.media
              ? _buildMediaStage(context, accent, bodyColor)
              : Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isFullscreen ? 1100 : 620),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (slide!.title.isNotEmpty)
                      Text(
                        slide!.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: accent,
                          fontSize: isFullscreen ? 36 : 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    if (slide!.title.isNotEmpty && slide!.body.isNotEmpty)
                      SizedBox(height: isFullscreen ? 24 : 12),
                    if (slide!.body.isNotEmpty)
                      Text(
                        slide!.body,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: bodyColor,
                          fontSize: isFullscreen ? 30 : 15.5,
                          height: 1.5,
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
  Widget _buildMediaStage(BuildContext context, Color accent, Color bodyColor) {
    final resolved = MediaUrlService.resolveMediaUrl(slide!.url);
    if (resolved == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_off_rounded, color: accent, size: isFullscreen ? 56 : 36),
            const SizedBox(height: 10),
            Text(
              slide!.title.isNotEmpty ? slide!.title : 'Media Slide',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: isFullscreen ? 28 : 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Paste a valid YouTube or https:// website link in the slide editor.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: bodyColor.withValues(alpha: 0.75),
                fontSize: isFullscreen ? 16 : 12.5,
              ),
            ),
          ],
        ),
      );
    }

    if (isFullscreen) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120, maxHeight: 680),
          child: MediaEmbedView(
            media: resolved,
            title: slide!.title,
            isLiveStage: true,
          ),
        ),
      );
    }

    // Stage preview card (shows YouTube thumbnail or website badge without auto-playing audio)
    final isYouTube = resolved.kind == MediaKind.youtube;
    final thumbUrl = resolved.thumbnailUrl;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (thumbUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 120,
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          thumbUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: AppTheme.navyContainer,
                            alignment: Alignment.center,
                            child: Icon(Icons.ondemand_video_rounded, color: accent, size: 38),
                          ),
                        ),
                        Container(
                          color: Colors.black.withValues(alpha: 0.25),
                          alignment: Alignment.center,
                          child: Icon(Icons.play_circle_fill_rounded, color: accent, size: 40),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Icon(
                isYouTube ? Icons.ondemand_video_rounded : Icons.public_rounded,
                color: accent,
                size: 40,
              ),
            const SizedBox(height: 10),
            Text(
              slide!.title.isNotEmpty
                  ? slide!.title
                  : (isYouTube ? 'YouTube Video' : 'Website'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              resolved.url,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: bodyColor.withValues(alpha: 0.72),
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  isYouTube ? 'YouTube · shown on stage in Go Live' : 'Website · shown on stage in Go Live',
                  style: TextStyle(
                    color: bodyColor.withValues(alpha: 0.65),
                    fontSize: 11,
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final uri = Uri.tryParse(resolved.url);
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  icon: Icon(Icons.open_in_new_rounded, size: 14, color: accent),
                  label: Text('Open Link', style: TextStyle(color: accent, fontSize: 11.5)),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoLivePresentationScreen extends StatefulWidget {
  final List<TeachSlide> slides;
  final int initialIndex;
  final PresentationTheme initialTheme;
  final bool initialBlackout;
  final bool initialClearText;
  final ValueChanged<int>? onIndexChanged;

  const _GoLivePresentationScreen({
    required this.slides,
    required this.initialIndex,
    required this.initialTheme,
    required this.initialBlackout,
    required this.initialClearText,
    this.onIndexChanged,
  });

  @override
  State<_GoLivePresentationScreen> createState() => _GoLivePresentationScreenState();
}

class _GoLivePresentationScreenState extends State<_GoLivePresentationScreen> {
  late int _index;
  late bool _blackout;
  late bool _clearText;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _blackout = widget.initialBlackout;
    _clearText = widget.initialClearText;
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _next() {
    if (_index < widget.slides.length - 1) {
      setState(() => _index++);
      widget.onIndexChanged?.call(_index);
    }
  }

  void _prev() {
    if (_index > 0) {
      setState(() => _index--);
      widget.onIndexChanged?.call(_index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (event is! KeyDownEvent) return;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.space) {
          _next();
        } else if (key == LogicalKeyboardKey.arrowLeft) {
          _prev();
        } else if (key == LogicalKeyboardKey.keyB) {
          setState(() => _blackout = !_blackout);
        } else if (key == LogicalKeyboardKey.keyC) {
          setState(() => _clearText = !_clearText);
        } else if (key == LogicalKeyboardKey.escape) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _next,
                child: _SlideCanvas(
                  slide: widget.slides[_index],
                  theme: widget.initialTheme,
                  blackout: _blackout,
                  clearText: _clearText,
                  isFullscreen: true,
                ),
              ),
            ),
            // Subtle bottom control strip
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppTheme.goldDark.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Previous (←)',
                          onPressed: _index > 0 ? _prev : null,
                          icon: const Icon(Icons.chevron_left, color: Colors.white),
                        ),
                        Text(
                          '${_index + 1} / ${widget.slides.length}',
                          style: const TextStyle(color: AppTheme.goldDark, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          tooltip: 'Next (→)',
                          onPressed: _index < widget.slides.length - 1 ? _next : null,
                          icon: const Icon(Icons.chevron_right, color: Colors.white),
                        ),
                        IconButton(
                          tooltip: 'Blackout (B)',
                          onPressed: () => setState(() => _blackout = !_blackout),
                          icon: Icon(
                            Icons.visibility_off_outlined,
                            color: _blackout ? AppTheme.goldDark : Colors.white70,
                            size: 19,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Clear Text (C)',
                          onPressed: () => setState(() => _clearText = !_clearText),
                          icon: Icon(
                            Icons.layers_clear_outlined,
                            color: _clearText ? AppTheme.goldDark : Colors.white70,
                            size: 19,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Exit Live (Esc)',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_fullscreen_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
