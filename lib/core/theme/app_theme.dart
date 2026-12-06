import 'package:material_ui/material_ui.dart';

/// English Buddy pastel design system.
class AppColors {
  static const lavender = Color(0xFFDCD2F7);
  static const mint = Color(0xFFC8EFDC);
  static const sky = Color(0xFFCDE8FA);
  static const peach = Color(0xFFFFDAC7);
  static const yellow = Color(0xFFFFF1B8);
  static const cream = Color(0xFFFFF9F2);
  static const text = Color(0xFF30344A);
  static const textSoft = Color(0xFF5A5F78);
  // Deeper accents that keep >= 4.5:1 contrast with white text / pastel backgrounds.
  static const purple = Color(0xFF6A4FC9);
  static const green = Color(0xFF1F8A5B);
  static const blue = Color(0xFF2370B5);
  static const orange = Color(0xFFC4561F);
  static const pink = Color(0xFFC23E7A);
  static const gold = Color(0xFFE0A100);

  static const pastels = [lavender, mint, sky, peach, yellow];
  static Color pastel(int i) => pastels[i % pastels.length];
}

class AppTheme {
  static const fontFamily = 'Nunito';
  static const devanagari = 'NotoSansDevanagari';

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.purple,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.purple,
      secondary: AppColors.green,
      surface: AppColors.cream,
      onSurface: AppColors.text,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: const [devanagari],
      scaffoldBackgroundColor: AppColors.cream,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
        fontFamily: fontFamily,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.text,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: [devanagari],
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 56),
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          foregroundColor: AppColors.text,
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 17, fontWeight: FontWeight.w700),
          side: const BorderSide(color: AppColors.purple, width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.lavender,
        height: 72,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.text),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}

/// Text style helpers.
class AppText {
  static const title = TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.text);
  static const heading = TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.text);
  static const body = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text);
  static const small = TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSoft);
  static const marathi = TextStyle(
    fontFamily: AppTheme.devanagari,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
    height: 1.5,
  );
}
