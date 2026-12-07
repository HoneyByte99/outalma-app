import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ---------------------------------------------------------------------------
// Raw palette constants: used internally and as static fallbacks.
// These are light-mode values; dark-mode values live in OutalmaColors.dark.
// ---------------------------------------------------------------------------

abstract final class AppColors {
  // Brand: one teal, deep in light for white text, mint in dark.
  static const primary = Color(0xFF0B7563);
  static const primaryLight = Color(0xFF0E8A75);
  static const accent = Color(0xFF6FE8CC);
  static const accentLight = Color(0xFFB8F5E8);

  // Text
  static const primaryText = Color(0xFF0D1F2D);
  static const secondaryText = Color(0xFF5C7A8A);

  // Surfaces
  static const background = Color(0xFFF4F7F9);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFEDF2F5);

  // UI elements
  static const border = Color(0xFFCDD8DE);
  static const inputFill = Color(0xFFF4F7F9);

  // Card surface: warm white in light mode, distinct from grey background
  static const cardSurface = Color(0xFFFFFFFF);

  // Semantic
  static const success = Color(0xFF16A34A);
  static const successAccent = Color(0x1A16A34A);
  static const warning = Color(0xFFE8900A);
  static const error = Color(0xFFE03D3A);
  static const icons = Color(0xFF8AAAB8);
  static const shadow = Color(0x1F1B3A4B);
}

// ---------------------------------------------------------------------------
// ThemeExtension: injected by both light and dark ThemeData
// ---------------------------------------------------------------------------

class OutalmaColors extends ThemeExtension<OutalmaColors> {
  const OutalmaColors({
    required this.primary,
    required this.primaryLight,
    required this.accent,
    required this.accentLight,
    required this.primaryText,
    required this.secondaryText,
    required this.background,
    required this.surface,
    required this.cardSurface,
    required this.surfaceVariant,
    required this.border,
    required this.inputFill,
    required this.success,
    required this.successAccent,
    required this.warning,
    required this.error,
    required this.icons,
    required this.shadow,
    required this.statusInProgress,
    required this.star,
    required this.onFill,
    required this.trustVerifiedText,
    required this.trustPendingText,
    required this.trustRejectedText,
  });

  final Color primary;
  final Color primaryLight;
  final Color accent;
  final Color accentLight;
  final Color primaryText;
  final Color secondaryText;
  final Color background;
  final Color surface;

  /// Slightly tinted surface for cards/containers in light mode.
  /// Use this instead of [surface] for card-like containers to ensure
  /// they visually separate from the scaffold background.
  final Color cardSurface;
  final Color surfaceVariant;
  final Color border;
  final Color inputFill;
  final Color success;
  final Color successAccent;
  final Color warning;
  final Color error;
  final Color icons;
  final Color shadow;

  /// Booking "in progress" status accent (purple). Distinct from primary so the
  /// status chip reads as its own state in both light and dark modes.
  final Color statusInProgress;

  /// Rating star color (amber).
  final Color star;

  /// Text and icons on a saturated fill (primary, success, warning, error), which turn light in the dark theme.
  final Color onFill;

  /// Text and icon colors of the three identity trust states.
  ///
  /// They exist because the accent colors fail WCAG AA as TEXT on their own
  /// tinted pill in the light theme: `success` measures 2.89:1 there and
  /// `warning` 2.25:1, against the 4.5:1 that AA asks for body text, and the
  /// badge label is body text. These darkened variants measure 5.41:1, 5.76:1
  /// and 5.54:1 on the same pills. The pill, the icon and the label all use
  /// them, so a state is never carried by a colour that cannot be read.
  ///
  /// The dark theme needs no such variant (6.09:1 and 7.02:1 already), so these
  /// three simply mirror `success`, `warning` and `error` there.
  final Color trustVerifiedText;
  final Color trustPendingText;
  final Color trustRejectedText;

  /// Light palette: mirrors AppColors static values.
  static const light = OutalmaColors(
    primary: Color(0xFF0B7563),
    primaryLight: Color(0xFF0E8A75),
    accent: Color(0xFF6FE8CC),
    accentLight: Color(0xFFB8F5E8),
    primaryText: Color(0xFF0D1F2D),
    secondaryText: Color(0xFF5C7A8A),
    background: Color(0xFFF4F7F9),
    surface: Color(0xFFFFFFFF),
    cardSurface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFEDF2F5),
    border: Color(0xFFCDD8DE),
    inputFill: Color(0xFFF4F7F9),
    success: Color(0xFF16A34A),
    successAccent: Color(0x1A16A34A),
    warning: Color(0xFFE8900A),
    error: Color(0xFFE03D3A),
    trustVerifiedText: Color(0xFF157034),
    trustPendingText: Color(0xFF8A5200),
    trustRejectedText: Color(0xFFB3261E),
    icons: Color(0xFF8AAAB8),
    shadow: Color(0x1F1B3A4B),
    statusInProgress: Color(0xFF7B2FBE),
    star: Color(0xFFFBBF24),
    onFill: Color(0xFFFFFFFF),
  );

  /// Dark palette: mint accent on warm-neutral surfaces.
  ///
  /// Rebalanced (mai 2026) after UX review: previous palette was too saturated
  /// blue-navy, which made the app feel "tech terminal" instead of a service
  /// marketplace. New surfaces are slightly desaturated and warmer; borders
  /// are softened (less perceptible), secondary text is lighter for reduced
  /// fatigue on long reading sessions.
  static const dark = OutalmaColors(
    primary: Color(0xFF6FE8CC),
    primaryLight: Color(0xFF9FF2DF),
    accent: Color(0xFF0B7563),
    accentLight: Color(0xFF0E8A75),
    primaryText: Color(0xFFE5ECF1),
    secondaryText: Color(0xFF95A7B5),
    background: Color(0xFF121821),
    surface: Color(0xFF1A2029),
    cardSurface: Color(0xFF1F252F),
    surfaceVariant: Color(0xFF252C37),
    border: Color(0xFF2B323D),
    inputFill: Color(0xFF181E27),
    success: Color(0xFF2DD17A),
    successAccent: Color(0x1A2DD17A),
    warning: Color(0xFFFFBB33),
    error: Color(0xFFFF6B68),
    trustVerifiedText: Color(0xFF2DD17A),
    trustPendingText: Color(0xFFFFBB33),
    trustRejectedText: Color(0xFFFF6B68),
    icons: Color(0xFF7A8B98),
    shadow: Color(0x33000000),
    statusInProgress: Color(0xFFC79BF0),
    star: Color(0xFFFBBF24),
    onFill: Color(0xFF121821),
  );

  @override
  OutalmaColors copyWith({
    Color? primary,
    Color? primaryLight,
    Color? accent,
    Color? accentLight,
    Color? primaryText,
    Color? secondaryText,
    Color? background,
    Color? surface,
    Color? cardSurface,
    Color? surfaceVariant,
    Color? border,
    Color? inputFill,
    Color? success,
    Color? successAccent,
    Color? warning,
    Color? error,
    Color? icons,
    Color? shadow,
    Color? statusInProgress,
    Color? star,
    Color? onFill,
    Color? trustVerifiedText,
    Color? trustPendingText,
    Color? trustRejectedText,
  }) {
    return OutalmaColors(
      primary: primary ?? this.primary,
      primaryLight: primaryLight ?? this.primaryLight,
      accent: accent ?? this.accent,
      accentLight: accentLight ?? this.accentLight,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      cardSurface: cardSurface ?? this.cardSurface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      border: border ?? this.border,
      inputFill: inputFill ?? this.inputFill,
      success: success ?? this.success,
      successAccent: successAccent ?? this.successAccent,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      icons: icons ?? this.icons,
      shadow: shadow ?? this.shadow,
      statusInProgress: statusInProgress ?? this.statusInProgress,
      star: star ?? this.star,
      onFill: onFill ?? this.onFill,
      trustVerifiedText: trustVerifiedText ?? this.trustVerifiedText,
      trustPendingText: trustPendingText ?? this.trustPendingText,
      trustRejectedText: trustRejectedText ?? this.trustRejectedText,
    );
  }

  @override
  OutalmaColors lerp(OutalmaColors? other, double t) {
    if (other == null) return this;
    return OutalmaColors(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentLight: Color.lerp(accentLight, other.accentLight, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      border: Color.lerp(border, other.border, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      success: Color.lerp(success, other.success, t)!,
      successAccent: Color.lerp(successAccent, other.successAccent, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      icons: Color.lerp(icons, other.icons, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      statusInProgress: Color.lerp(
        statusInProgress,
        other.statusInProgress,
        t,
      )!,
      star: Color.lerp(star, other.star, t)!,
      onFill: Color.lerp(onFill, other.onFill, t)!,
      trustVerifiedText: Color.lerp(
        trustVerifiedText,
        other.trustVerifiedText,
        t,
      )!,
      trustPendingText: Color.lerp(
        trustPendingText,
        other.trustPendingText,
        t,
      )!,
      trustRejectedText: Color.lerp(
        trustRejectedText,
        other.trustRejectedText,
        t,
      )!,
    );
  }
}

// ---------------------------------------------------------------------------
// BuildContext convenience extension
// ---------------------------------------------------------------------------

extension OutalmaThemeX on BuildContext {
  OutalmaColors get oc => Theme.of(this).extension<OutalmaColors>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

// ---------------------------------------------------------------------------
// AppTheme factory
// ---------------------------------------------------------------------------

abstract final class AppTheme {
  static ThemeData light() {
    const oc = OutalmaColors.light;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.surface,
      secondary: AppColors.accent,
      onSecondary: AppColors.primaryText,
      surface: AppColors.surface,
      onSurface: AppColors.primaryText,
      error: AppColors.error,
      onError: AppColors.surface,
    );

    final textTheme = _buildTextTheme(oc);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      extensions: const [OutalmaColors.light],
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        // Headers sit on the page itself, like the iOS 26 bars around the glass tab bar.
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.primaryText,
        // Transparent app bars would otherwise get white status icons.
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.inter(
          color: AppColors.primaryText,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: const IconThemeData(color: AppColors.primaryText),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: GoogleFonts.inter(
          color: AppColors.secondaryText,
          fontSize: 15,
          fontWeight: FontWeight.w400,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.surface,
          minimumSize: const Size(double.infinity, 52),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(double.infinity, 52),
          shape: const StadiumBorder(),
          side: const BorderSide(color: AppColors.primary),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          foregroundColor: AppColors.primary,
          textStyle: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardSurface,
        elevation: 4,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 0,
      ),
      chipTheme: _chipTheme(oc, dark: false),
      checkboxTheme: _checkboxTheme(oc),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: AppColors.primaryText,
        contentTextStyle: GoogleFonts.inter(
          color: AppColors.surface,
          fontSize: 14,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.icons,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.secondaryText,
        indicatorColor: AppColors.primary,
        labelStyle: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }

  static ThemeData dark() {
    const oc = OutalmaColors.dark;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6FE8CC),
      brightness: Brightness.dark,
      primary: oc.primary,
      onPrimary: oc.background,
      secondary: oc.accent,
      onSecondary: oc.primaryText,
      surface: oc.surface,
      onSurface: oc.primaryText,
      error: oc.error,
      onError: oc.background,
    );

    final textTheme = _buildTextTheme(oc);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      extensions: const [OutalmaColors.dark],
      scaffoldBackgroundColor: oc.background,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: oc.background,
        scrolledUnderElevation: 0,
        foregroundColor: oc.primaryText,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.inter(
          color: oc.primaryText,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: oc.primaryText),
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: oc.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: GoogleFonts.inter(
          color: oc.secondaryText,
          fontSize: 15,
          fontWeight: FontWeight.w400,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: oc.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: oc.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: oc.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: oc.error, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: oc.primary,
          foregroundColor: oc.background,
          minimumSize: const Size(double.infinity, 52),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: oc.primary,
          minimumSize: const Size(double.infinity, 52),
          shape: const StadiumBorder(),
          side: BorderSide(color: oc.primary),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          foregroundColor: oc.primary,
          textStyle: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: oc.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: oc.border),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: oc.border, thickness: 1, space: 0),
      chipTheme: _chipTheme(oc, dark: true),
      checkboxTheme: _checkboxTheme(oc),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: oc.surfaceVariant,
        contentTextStyle: GoogleFonts.inter(
          color: oc.primaryText,
          fontSize: 14,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: oc.surface,
        selectedItemColor: oc.primary,
        unselectedItemColor: oc.icons,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: oc.primary,
        unselectedLabelColor: oc.secondaryText,
        indicatorColor: oc.primary,
        labelStyle: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }

  /// Choice chips as capsules: the glass track at rest, the neutral lens of the native tab bar once selected.
  static ChipThemeData _chipTheme(OutalmaColors oc, {required bool dark}) {
    bool on(Set<WidgetState> s) => s.contains(WidgetState.selected);
    return ChipThemeData(
      shape: const StadiumBorder(),
      showCheckmark: false,
      backgroundColor: oc.surface.withValues(alpha: 0.85),
      selectedColor: oc.primaryText.withValues(alpha: dark ? 0.14 : 0.07),
      side: WidgetStateBorderSide.resolveWith(
        (s) => on(s)
            ? const BorderSide(color: Colors.transparent, width: 0.5)
            : BorderSide(color: oc.border.withValues(alpha: 0.6), width: 0.5),
      ),
      labelStyle: GoogleFonts.inter(
        fontSize: 14,
        color: WidgetStateColor.resolveWith(
          (s) => on(s) ? oc.primary : oc.primaryText,
        ),
        fontWeight: FontWeight.w500,
      ),
      iconTheme: IconThemeData(size: 18, color: oc.icons),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );
  }

  /// Rounded boxes filled with the brand color, like the switches.
  static CheckboxThemeData _checkboxTheme(OutalmaColors oc) {
    return CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: WidgetStateBorderSide.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? BorderSide(color: oc.primary, width: 1.5)
            : BorderSide(
                color: s.contains(WidgetState.disabled)
                    ? oc.border
                    : oc.secondaryText,
                width: 1.5,
              ),
      ),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? (s.contains(WidgetState.disabled)
                  ? oc.primary.withValues(alpha: 0.4)
                  : oc.primary)
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(oc.onFill),
    );
  }

  static TextTheme _buildTextTheme(OutalmaColors oc) {
    return TextTheme(
      displayLarge: GoogleFonts.inter(
        fontSize: 64,
        fontWeight: FontWeight.w600,
        color: oc.primaryText,
      ),
      displayMedium: GoogleFonts.inter(
        fontSize: 44,
        fontWeight: FontWeight.w600,
        color: oc.primaryText,
      ),
      displaySmall: GoogleFonts.inter(
        fontSize: 36,
        fontWeight: FontWeight.w600,
        color: oc.primaryText,
      ),
      // Headings: page-level and section-level titles.
      headlineLarge: GoogleFonts.inter(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: oc.primaryText,
      ),
      headlineMedium: GoogleFonts.inter(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: oc.primaryText,
      ),
      headlineSmall: GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: oc.primaryText,
      ),
      // Titles: card/component-level. Wider gap between Large and Medium
      // so a card's primary line clearly outranks its secondary line.
      titleLarge: GoogleFonts.inter(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: oc.primaryText,
      ),
      titleMedium: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: oc.primaryText,
      ),
      titleSmall: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: oc.primaryText,
      ),
      labelLarge: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: oc.secondaryText,
      ),
      labelMedium: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: oc.secondaryText,
      ),
      labelSmall: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: oc.secondaryText,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: oc.primaryText,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: oc.primaryText,
      ),
      bodySmall: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: oc.secondaryText,
      ),
    );
  }
}
