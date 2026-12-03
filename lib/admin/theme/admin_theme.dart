import 'package:flutter/material.dart';

/// Palette and typography lifted from the standalone admin console
/// (web/admin/css/styles.css), which in turn mirrors
/// lib/theme/app_colors.dart. Keeping the raw values here makes the Flutter
/// port visually identical to the HTML prototype.
class AdminColors {
  const AdminColors._();

  // Forest / sage
  static const forest950 = Color(0xFF0F2114);
  static const forest900 = Color(0xFF16281B);
  static const forest800 = Color(0xFF1B3323);
  static const forest700 = Color(0xFF23422A);
  static const forest600 = Color(0xFF2E5136);
  static const forest500 = Color(0xFF3A5A40);
  static const sage500 = Color(0xFF6FA276);
  static const sage400 = Color(0xFFABD0AF);
  static const sage300 = Color(0xFFC7ECCA);
  static const sage100 = Color(0xFFEBF3EC);
  static const sage50 = Color(0xFFF4F9F4);

  // Warm earth
  static const earth700 = Color(0xFF703800);
  static const earth500 = Color(0xFFA45A12);
  static const amber400 = Color(0xFFFFB781);
  static const amber300 = Color(0xFFFFDCC5);
  static const amber100 = Color(0xFFFFF4E9);

  // Ink
  static const ink = Color(0xFF0E1C2C);
  static const inkSoft = Color(0xFF3C4A43);
  static const muted = Color(0xFF68756D);
  static const muted2 = Color(0xFF8A9690);

  // Surfaces
  static const bg = Color(0xFFF4F7FB);
  static const bgSoft = Color(0xFFF8F9FF);
  static const surface = Color(0xFFFFFFFF);
  static const surface2 = Color(0xFFFBFCFE);
  static const line = Color(0xFFDDE6EF);
  static const lineSoft = Color(0xFFEDF1F6);
  static const blueSoft = Color(0xFFEEF4FF);

  // Semantic
  static const ok = Color(0xFF256B36);
  static const okBg = Color(0xFFE4F4E7);
  static const okLine = Color(0xFFC6E5CC);
  static const warn = Color(0xFF8A5300);
  static const warnBg = Color(0xFFFFF1DE);
  static const warnLine = Color(0xFFF3D9B6);
  static const danger = Color(0xFFB3261E);
  static const dangerBg = Color(0xFFFFDAD6);
  static const dangerLine = Color(0xFFF2C4BF);
  static const info = Color(0xFF1F5B8F);
  static const infoBg = Color(0xFFE8F2FC);
  static const infoLine = Color(0xFFC9DFF3);
}

class AdminTheme {
  const AdminTheme._();

  static const double radius = 16;
  static const double radiusSm = 10;
  static const double sidebarWidth = 264;

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AdminColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AdminColors.forest700,
        brightness: Brightness.light,
      ).copyWith(
        primary: AdminColors.forest700,
        onPrimary: Colors.white,
        secondary: AdminColors.sage500,
        surface: AdminColors.surface,
        onSurface: AdminColors.ink,
        error: AdminColors.danger,
      ),
    );

    final text = base.textTheme.copyWith(
      displayLarge: const TextStyle(
        fontSize: 64,
        fontWeight: FontWeight.w600,
        letterSpacing: -2.2,
        height: 0.98,
        color: AdminColors.ink,
      ),
      headlineLarge: const TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.8,
        height: 1.15,
        color: AdminColors.ink,
      ),
      headlineMedium: const TextStyle(
        fontSize: 23,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.55,
        height: 1.2,
        color: AdminColors.ink,
      ),
      headlineSmall: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.35,
        height: 1.25,
        color: AdminColors.ink,
      ),
      titleLarge: const TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: AdminColors.ink,
      ),
      titleMedium: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: AdminColors.ink,
      ),
      titleSmall: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: AdminColors.ink,
      ),
      bodyLarge: const TextStyle(fontSize: 15, height: 1.5, color: AdminColors.ink),
      bodyMedium: const TextStyle(fontSize: 13.5, height: 1.5, color: AdminColors.inkSoft),
      bodySmall: const TextStyle(fontSize: 12, height: 1.5, color: AdminColors.muted),
      labelLarge: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      labelMedium: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AdminColors.muted),
      labelSmall: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AdminColors.muted),
    );

    return base.copyWith(
      textTheme: text,
      dividerColor: AdminColors.lineSoft,
      dividerTheme: const DividerThemeData(color: AdminColors.lineSoft, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AdminColors.forest700,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          elevation: 0,
        ).copyWith(
          overlayColor: const WidgetStatePropertyAll(Color(0x1AFFFFFF)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AdminColors.inkSoft,
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          side: const BorderSide(color: AdminColors.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          elevation: 0,
        ).copyWith(
          overlayColor: const WidgetStatePropertyAll(AdminColors.sage50),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered)) {
              return const BorderSide(color: Color(0xFFB9C8BA));
            }
            return const BorderSide(color: AdminColors.line);
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return AdminColors.muted2;
            if (states.contains(WidgetState.hovered)) return AdminColors.forest700;
            return AdminColors.inkSoft;
          }),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return const Color(0xFFF7F9FB);
            if (states.contains(WidgetState.hovered)) return AdminColors.sage50;
            return Colors.white;
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AdminColors.inkSoft,
          textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AdminColors.muted,
          highlightColor: const Color(0xFFEDF2F8),
          hoverColor: const Color(0xFFEDF2F8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AdminColors.surface2,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFA3ADA7)),
        labelStyle: const TextStyle(fontSize: 12, color: AdminColors.inkSoft),
        floatingLabelStyle: const TextStyle(fontSize: 12, color: AdminColors.forest600),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AdminColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AdminColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AdminColors.forest500, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AdminColors.dangerLine),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AdminColors.danger, width: 1.4),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AdminColors.surface2,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AdminColors.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AdminColors.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AdminColors.forest500, width: 1.4),
          ),
        ),
        menuStyle: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(Colors.white),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titleTextStyle: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: AdminColors.ink,
        ),
        contentTextStyle: const TextStyle(fontSize: 13.5, height: 1.55, color: AdminColors.inkSoft),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AdminColors.forest900,
        contentTextStyle: TextStyle(color: Color(0xFFF1F7F0), fontSize: 12.5),
        behavior: SnackBarBehavior.floating,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(AdminColors.line),
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AdminColors.forest900,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: const TextStyle(fontSize: 11.5, color: Color(0xFFF1F7F0)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        waitDuration: const Duration(milliseconds: 450),
      ),
      splashFactory: NoSplash.splashFactory,
    );
  }
}

/// Text styles that do not belong to the Material scale.
class AdminText {
  const AdminText._();

  static const eyebrow = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.5,
    color: AdminColors.forest600,
  );

  static const eyebrowLight = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.5,
    color: AdminColors.sage400,
  );

  static const mono = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Cascadia Code', 'Consolas', 'Courier New'],
    fontSize: 11.5,
    letterSpacing: -0.1,
    color: AdminColors.inkSoft,
  );

  static const kpiLabel = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
    color: AdminColors.muted,
  );

  static const tableHead = TextStyle(
    fontSize: 9.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.75,
    color: AdminColors.muted,
  );
}
