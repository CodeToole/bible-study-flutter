import 'package:material_ui/material_ui.dart';

/// Highlight color definition matching the React Bible Study App's 24-color palette.
class HighlightSwatch {
  final String id;
  final String label;
  final Color color;

  const HighlightSwatch({
    required this.id,
    required this.label,
    required this.color,
  });
}

/// Cohesive Navy + Gold theme system (Dark & Light) matching the React Bible Study App.
class AppTheme {
  AppTheme._();

  // Signature Dark Navy + Warm Gold palette
  static const Color navyBackground = Color(0xFF091122);
  static const Color navySurface = Color(0xFF101B33);
  static const Color navyContainer = Color(0xFF182645);
  static const Color goldDark = Color(0xFFE2B95B);
  static const Color goldBright = Color(0xFFF3D37A);
  static const Color redLetterDark = Color(0xFFFF7B72);
  static const Color redLetterDarkHighlighted = Color(0xFFFFAAA2);

  // Warm Parchment + Navy-Gold Light palette
  static const Color parchmentBackground = Color(0xFFF4EFE3);
  static const Color parchmentSurface = Color(0xFFFFFBF2);
  static const Color parchmentContainer = Color(0xFFEBE3D2);
  static const Color goldLight = Color(0xFF8A6716);
  static const Color redLetterLight = Color(0xFF9E1B1B);
  static const Color lightInk = Color(0xFF182238);

  /// 24 highlight colors matching React src/types/study.ts & src/index.css.
  static const List<HighlightSwatch> highlightSwatches = [
    HighlightSwatch(id: 'yellow', label: 'Yellow', color: Color(0xFFF6D860)),
    HighlightSwatch(id: 'amber', label: 'Amber', color: Color(0xFFF2B544)),
    HighlightSwatch(id: 'orange', label: 'Orange', color: Color(0xFFF28C3A)),
    HighlightSwatch(id: 'coral', label: 'Coral', color: Color(0xFFF47B62)),
    HighlightSwatch(id: 'pink', label: 'Pink', color: Color(0xFFEE9CBC)),
    HighlightSwatch(id: 'rose', label: 'Rose', color: Color(0xFFE0557A)),
    HighlightSwatch(id: 'purple', label: 'Purple', color: Color(0xFFA878E0)),
    HighlightSwatch(id: 'indigo', label: 'Indigo', color: Color(0xFF6F74E0)),
    HighlightSwatch(id: 'blue', label: 'Blue', color: Color(0xFF7EB0EA)),
    HighlightSwatch(id: 'teal', label: 'Teal', color: Color(0xFF3FB8AA)),
    HighlightSwatch(id: 'green', label: 'Green', color: Color(0xFF8DCE6A)),
    HighlightSwatch(id: 'lime', label: 'Lime', color: Color(0xFFBCD84A)),
    // Extended 12 colors (24 total)
    HighlightSwatch(id: 'red', label: 'Red', color: Color(0xFFE5534B)),
    HighlightSwatch(id: 'peach', label: 'Peach', color: Color(0xFFF6A97A)),
    HighlightSwatch(id: 'gold', label: 'Gold', color: Color(0xFFE0C04A)),
    HighlightSwatch(id: 'olive', label: 'Olive', color: Color(0xFFA8B04A)),
    HighlightSwatch(id: 'mint', label: 'Mint', color: Color(0xFF6FD39A)),
    HighlightSwatch(id: 'aqua', label: 'Aqua', color: Color(0xFF4FD1C5)),
    HighlightSwatch(id: 'cyan', label: 'Cyan', color: Color(0xFF45C2E0)),
    HighlightSwatch(id: 'sky', label: 'Sky', color: Color(0xFF6FB1F2)),
    HighlightSwatch(id: 'violet', label: 'Violet', color: Color(0xFF9B7CF0)),
    HighlightSwatch(id: 'magenta', label: 'Magenta', color: Color(0xFFD86FD0)),
    HighlightSwatch(id: 'fuchsia', label: 'Fuchsia', color: Color(0xFFE86AA8)),
    HighlightSwatch(id: 'slate', label: 'Slate', color: Color(0xFF9AA6B8)),
  ];

  static Color redLetterFor(Brightness brightness, {bool isHighlighted = false}) {
    if (brightness == Brightness.dark) {
      return isHighlighted ? redLetterDarkHighlighted : redLetterDark;
    }
    return redLetterLight;
  }

  static Color goldFor(Brightness brightness) {
    return brightness == Brightness.dark ? goldDark : goldLight;
  }

  static ThemeData darkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: navyBackground,
      primaryColor: goldDark,
      canvasColor: navyBackground,
      cardColor: navySurface,
      dialogTheme: const DialogThemeData(backgroundColor: navySurface),
      colorScheme: const ColorScheme.dark(
        primary: goldDark,
        secondary: goldBright,
        surface: navySurface,
        error: redLetterDark,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: navySurface,
        foregroundColor: Color(0xFFF3F6FC),
        elevation: 0,
        iconTheme: IconThemeData(color: goldDark),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: navySurface,
        selectedItemColor: goldDark,
        unselectedItemColor: Colors.white54,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelStyle: TextStyle(fontSize: 11),
        type: BottomNavigationBarType.fixed,
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: navySurface,
        selectedIconTheme: IconThemeData(color: goldDark),
        unselectedIconTheme: IconThemeData(color: Colors.white54),
        selectedLabelTextStyle: TextStyle(color: goldDark, fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelTextStyle: TextStyle(color: Colors.white54, fontSize: 11),
      ),
      useMaterial3: true,
    );
  }

  static ThemeData lightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: parchmentBackground,
      primaryColor: goldLight,
      canvasColor: parchmentBackground,
      cardColor: parchmentSurface,
      dialogTheme: const DialogThemeData(backgroundColor: parchmentSurface),
      colorScheme: const ColorScheme.light(
        primary: goldLight,
        secondary: Color(0xFFB8902F),
        surface: parchmentSurface,
        onSurface: lightInk,
        error: redLetterLight,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: parchmentSurface,
        foregroundColor: lightInk,
        elevation: 0,
        iconTheme: IconThemeData(color: goldLight),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: parchmentSurface,
        selectedItemColor: goldLight,
        unselectedItemColor: Color(0xFF6B7280),
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelStyle: TextStyle(fontSize: 11),
        type: BottomNavigationBarType.fixed,
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: parchmentSurface,
        selectedIconTheme: IconThemeData(color: goldLight),
        unselectedIconTheme: IconThemeData(color: Color(0xFF6B7280)),
        selectedLabelTextStyle: TextStyle(color: goldLight, fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelTextStyle: TextStyle(color: Color(0xFF6B7280), fontSize: 11),
      ),
      useMaterial3: true,
    );
  }
}
