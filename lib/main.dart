import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'clarity_bootstrap.dart'
    if (dart.library.js_interop) 'clarity_bootstrap_web.dart';
import 'models/verse.dart';
import 'screens/reader_screen.dart';
import 'screens/study_notes_screen.dart';
import 'screens/teach_mode_screen.dart';
import 'services/bible_service.dart';
import 'services/share_link_service.dart';
import 'services/auth_sync_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(buildAppWithClarity(const BibleStudyApp()));
}

class BibleStudyApp extends StatefulWidget {
  const BibleStudyApp({super.key});

  // Backwards-compatible palette constants (Navy + Gold)
  static const Color darkBackground = AppTheme.navyBackground;
  static const Color darkSurface = AppTheme.navySurface;
  static const Color darkContainer = AppTheme.navyContainer;
  static const Color goldAccent = AppTheme.goldDark;
  static const Color crimsonRed = AppTheme.redLetterDark;

  @override
  State<BibleStudyApp> createState() => _BibleStudyAppState();
}

class _BibleStudyAppState extends State<BibleStudyApp> {
  ThemeMode _themeMode = ThemeMode.dark;

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
  }

  void _toggleTheme() {
    final next = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    StorageService.instance.setThemeMode(next);
    setState(() => _themeMode = next);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bible Study App',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      home: AppRootContainer(
        onThemeLoaded: _setThemeMode,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

class AppRootContainer extends StatefulWidget {
  final ValueChanged<ThemeMode>? onThemeLoaded;
  final VoidCallback? onToggleTheme;

  const AppRootContainer({
    super.key,
    this.onThemeLoaded,
    this.onToggleTheme,
  });

  @override
  State<AppRootContainer> createState() => _AppRootContainerState();
}

class _AppRootContainerState extends State<AppRootContainer> {
  bool _isLoading = true;
  String _loadingMessage =
      'Loading King James Version dataset in background isolate...';

  int _currentIndex = 0;
  int _activeBookId = 1; // Default: Genesis
  int _activeChapter = 1;
  ({int book, int chapter, int startVerse, int endVerse})? _pendingDeepLink;

  final GlobalKey<ReaderScreenState> _readerKey = GlobalKey<ReaderScreenState>();
  final GlobalKey<StudyNotesScreenState> _notesKey =
      GlobalKey<StudyNotesScreenState>();

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
    try {
      await StorageService.instance.init();
      await AuthSyncService.instance.init();
      widget.onThemeLoaded?.call(StorageService.instance.themeMode);
      setState(() => _loadingMessage = 'Decoding canonical scriptures...');
      await BibleService.instance.load();

      // Check for Flutter Web deep link like /bible/PRO.27.17 or #/bible/PRO.27.17-19
      if (kIsWeb) {
        final candidates = [Uri.base.path, Uri.base.fragment];
        for (final candidate in candidates) {
          if (candidate.isEmpty) continue;
          final parsed = ShareLinkService.parseShareLink(candidate);
          if (parsed.status == ShareLinkStatus.ok) {
            _activeBookId = parsed.bookNumber!;
            _activeChapter = parsed.chapter!;
            _pendingDeepLink = (
              book: parsed.bookNumber!,
              chapter: parsed.chapter!,
              startVerse: parsed.startVerse!,
              endVerse: parsed.endVerse!,
            );
            break;
          }
        }
      }

      setState(() => _isLoading = false);

      if (_pendingDeepLink != null) {
        final link = _pendingDeepLink!;
        _pendingDeepLink = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _readerKey.currentState?.jumpToRange(
            link.book,
            link.chapter,
            link.startVerse,
            link.endVerse,
          );
        });
      }
    } catch (e) {
      debugPrint('Error initializing services: $e');
      setState(() {
        _loadingMessage =
            'An error occurred while initializing application data.';
      });
    }
  }

  void _navigateToScripture(int bookId, int chapter) {
    setState(() {
      _activeBookId = bookId;
      _activeChapter = chapter;
      _currentIndex = 0;
    });
    _readerKey.currentState?.jumpTo(bookId, chapter);
  }

  void _handleSendToNotes(List<Verse> verses) {
    setState(() => _currentIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notesKey.currentState?.publicInsertVerses(verses);
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final gold = AppTheme.goldFor(brightness);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: BibleStudyApp.darkBackground,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: AppTheme.navySurface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.goldDark, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.goldDark.withValues(alpha: 0.25),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.auto_stories,
                    color: AppTheme.goldDark,
                    size: 38,
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Bible Study Universal',
                  style: TextStyle(
                    color: Color(0xFFE8EDF7),
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _loadingMessage,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 160,
                  child: LinearProgressIndicator(
                    color: AppTheme.goldDark,
                    backgroundColor: AppTheme.navyContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isDesktop = MediaQuery.of(context).size.width >= 840;
    final bodyStack = IndexedStack(
      index: _currentIndex,
      children: [
        ReaderScreen(
          key: _readerKey,
          initialBookId: _activeBookId,
          initialChapter: _activeChapter,
          onSendToNotes: _handleSendToNotes,
          onToggleTheme: widget.onToggleTheme,
        ),
        StudyNotesScreen(
          key: _notesKey,
          onNavigateToScripture: _navigateToScripture,
        ),
        const TeachModeScreen(),
      ],
    );

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _currentIndex,
              onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Icon(Icons.auto_stories, color: gold, size: 28),
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book_rounded),
                  label: Text('Scripture'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.edit_note_outlined),
                  selectedIcon: Icon(Icons.edit_note_rounded),
                  label: Text('Notes'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.present_to_all_outlined),
                  selectedIcon: Icon(Icons.present_to_all_rounded),
                  label: Text('Teach'),
                ),
              ],
            ),
            VerticalDivider(width: 1, color: gold.withValues(alpha: 0.2)),
            Expanded(child: bodyStack),
          ],
        ),
      );
    }

    return Scaffold(
      body: bodyStack,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: gold.withValues(alpha: 0.18), width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.menu_book_rounded),
              label: 'Scripture',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.edit_note_rounded),
              label: 'Study Notes',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.present_to_all_rounded),
              label: 'Teach',
            ),
          ],
        ),
      ),
    );
  }
}
