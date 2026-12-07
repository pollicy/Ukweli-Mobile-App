import 'package:material_ui/material_ui.dart';

/// Consistent spacing scale across every Ukweli screen.
abstract final class UkweliSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  static const double cardRadius = 16;
  static const double chipRadius = 12;
  static const double buttonRadius = 14;
}

/// Semantic color extension for Ukweli's three equal knowledge pillars
/// and safety actions — eliminates scattered hex literals in widgets.
@immutable
class UkweliPalette extends ThemeExtension<UkweliPalette> {
  const UkweliPalette({
    required this.lawAccent,
    required this.lawTint,
    required this.customaryAccent,
    required this.customaryTint,
    required this.storyAccent,
    required this.storyTint,
    required this.quickExit,
    required this.quickExitTint,
    required this.success,
    required this.successTint,
  });

  final Color lawAccent;
  final Color lawTint;
  final Color customaryAccent;
  final Color customaryTint;
  final Color storyAccent;
  final Color storyTint;
  final Color quickExit;
  final Color quickExitTint;
  final Color success;
  final Color successTint;

  static const UkweliPalette light = UkweliPalette(
    lawAccent: Color(0xFF27446E),
    lawTint: Color(0xFFEEF3F9),
    customaryAccent: Color(0xFF8F5A12),
    customaryTint: Color(0xFFFAF2E4),
    storyAccent: Color(0xFF27634E),
    storyTint: Color(0xFFECF5F1),
    quickExit: Color(0xFF8C2332),
    quickExitTint: Color(0xFFFBECEF),
    success: Color(0xFF27634E),
    successTint: Color(0xFFE7F3EE),
  );

  @override
  UkweliPalette copyWith({
    Color? lawAccent,
    Color? lawTint,
    Color? customaryAccent,
    Color? customaryTint,
    Color? storyAccent,
    Color? storyTint,
    Color? quickExit,
    Color? quickExitTint,
    Color? success,
    Color? successTint,
  }) {
    return UkweliPalette(
      lawAccent: lawAccent ?? this.lawAccent,
      lawTint: lawTint ?? this.lawTint,
      customaryAccent: customaryAccent ?? this.customaryAccent,
      customaryTint: customaryTint ?? this.customaryTint,
      storyAccent: storyAccent ?? this.storyAccent,
      storyTint: storyTint ?? this.storyTint,
      quickExit: quickExit ?? this.quickExit,
      quickExitTint: quickExitTint ?? this.quickExitTint,
      success: success ?? this.success,
      successTint: successTint ?? this.successTint,
    );
  }

  @override
  UkweliPalette lerp(ThemeExtension<UkweliPalette>? other, double t) {
    if (other is! UkweliPalette) return this;
    return UkweliPalette(
      lawAccent: Color.lerp(lawAccent, other.lawAccent, t)!,
      lawTint: Color.lerp(lawTint, other.lawTint, t)!,
      customaryAccent: Color.lerp(customaryAccent, other.customaryAccent, t)!,
      customaryTint: Color.lerp(customaryTint, other.customaryTint, t)!,
      storyAccent: Color.lerp(storyAccent, other.storyAccent, t)!,
      storyTint: Color.lerp(storyTint, other.storyTint, t)!,
      quickExit: Color.lerp(quickExit, other.quickExit, t)!,
      quickExitTint: Color.lerp(quickExitTint, other.quickExitTint, t)!,
      success: Color.lerp(success, other.success, t)!,
      successTint: Color.lerp(successTint, other.successTint, t)!,
    );
  }
}

extension UkweliThemeX on BuildContext {
  UkweliPalette get palette =>
      Theme.of(this).extension<UkweliPalette>() ?? UkweliPalette.light;
}

/// Bespoke Afrofeminist editorial theme for Ukweli.
///
/// Warm paper surfaces, deep indigo-ink copy, grounded terracotta primary
/// actions, Lora display serif headings, Plus Jakarta Sans body legibility,
/// and 100% offline bundled fonts.
abstract final class UkweliTheme {
  static const Color _paper = Color(0xFFFAF6F0);
  static const Color _cardIvory = Color(0xFFFFFDF9);
  static const Color _linen = Color(0xFFF2EAE0);
  static const Color _linenDeep = Color(0xFFE9DFD2);
  static const Color _sandstoneBorder = Color(0xFFDFD4C4);
  static const Color _ink = Color(0xFF1E1D2B);
  static const Color _mutedInk = Color(0xFF5A5463);
  static const Color _terracotta = Color(0xFFA94425);
  static const Color _terracottaSoft = Color(0xFFF6E3DC);
  static const Color _sage = Color(0xFF27634E);
  static const Color _sageSoft = Color(0xFFE6F3EE);

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: _terracotta,
      onPrimary: _cardIvory,
      primaryContainer: _terracottaSoft,
      onPrimaryContainer: Color(0xFF5D2110),
      secondary: _sage,
      onSecondary: _cardIvory,
      secondaryContainer: _sageSoft,
      onSecondaryContainer: Color(0xFF153B2E),
      tertiary: Color(0xFF8F5A12),
      onTertiary: _cardIvory,
      tertiaryContainer: Color(0xFFFAF2E4),
      onTertiaryContainer: Color(0xFF4F3006),
      error: Color(0xFF9E2A2B),
      onError: _cardIvory,
      errorContainer: Color(0xFFFCEAEA),
      onErrorContainer: Color(0xFF5E1416),
      surface: _paper,
      onSurface: _ink,
      surfaceContainerLowest: _cardIvory,
      surfaceContainerLow: Color(0xFFF7F2EA),
      surfaceContainer: _linen,
      surfaceContainerHigh: _linenDeep,
      surfaceContainerHighest: Color(0xFFE2D6C6),
      onSurfaceVariant: _mutedInk,
      outline: Color(0xFFB5A794),
      outlineVariant: _sandstoneBorder,
      shadow: Color(0x1A1E1D2B),
      scrim: Color(0x521E1D2B),
      inverseSurface: _ink,
      onInverseSurface: _paper,
      inversePrimary: Color(0xFFE6987F),
    );

    const textTheme = TextTheme(
      headlineLarge: TextStyle(
        fontFamily: 'Lora',
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.22,
        letterSpacing: -0.3,
        color: _ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Lora',
        fontSize: 23,
        fontWeight: FontWeight.w600,
        height: 1.26,
        letterSpacing: -0.2,
        color: _ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'Lora',
        fontSize: 19,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: _ink,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Lora',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.32,
        color: _ink,
      ),
      titleMedium: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: _ink,
      ),
      titleSmall: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: _ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: _ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 14.2,
        fontWeight: FontWeight.w400,
        height: 1.52,
        color: _ink,
      ),
      bodySmall: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 12.8,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: _mutedInk,
      ),
      labelLarge: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.1,
        color: _ink,
      ),
      labelMedium: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.15,
        color: _mutedInk,
      ),
      labelSmall: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.35,
        color: _mutedInk,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: _paper,
      textTheme: textTheme,
      fontFamily: 'PlusJakartaSans',
      extensions: const [UkweliPalette.light],
      appBarTheme: const AppBarTheme(
        backgroundColor: _paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Lora',
          fontSize: 21,
          fontWeight: FontWeight.w600,
          color: _ink,
        ),
        iconTheme: IconThemeData(color: _ink),
      ),
      cardTheme: CardThemeData(
        color: _cardIvory,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          side: const BorderSide(color: _sandstoneBorder, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: _sandstoneBorder,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _terracotta,
          foregroundColor: _cardIvory,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(UkweliSpacing.buttonRadius),
          ),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _ink,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: _sandstoneBorder, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(UkweliSpacing.buttonRadius),
          ),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _cardIvory,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          borderSide: const BorderSide(color: _sandstoneBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          borderSide: const BorderSide(color: _sandstoneBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          borderSide: const BorderSide(color: _terracotta, width: 1.5),
        ),
        hintStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 14.5,
          color: _mutedInk,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _cardIvory,
        surfaceTintColor: Colors.transparent,
        indicatorColor: _terracottaSoft,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? _terracotta : _mutedInk,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? _terracotta : _mutedInk,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: _linen,
        selectedColor: _terracottaSoft,
        side: const BorderSide(color: _sandstoneBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
        ),
        labelStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: _ink,
        ),
      ),
    );
  }
}
