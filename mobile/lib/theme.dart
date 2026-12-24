import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Colours that Material's own scheme has no place for. The same values as the site's
/// src/styles/theme.css.
class Look extends ThemeExtension<Look> {
  const Look({
    required this.band,
    required this.page,
    required this.card,
    required this.line,
    required this.muted,
    required this.urgent,
    required this.soon,
    required this.good,
    required this.water,
    required this.land,
    required this.border,
  });

  /// The blue strip at the top.
  final Color band;
  final Color page;
  final Color card;
  final Color line;
  final Color muted;

  /// Three days or less.
  final Color urgent;

  /// A week or less.
  final Color soon;
  final Color good;

  /// The map.
  final Color water;
  final Color land;
  final Color border;

  static const light = Look(
    band: Color(0xFF003B95),
    page: Color(0xFFF5F5F5),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFE7E7E7),
    muted: Color(0xFF595959),
    urgent: Color(0xFFC40D18),
    soon: Color(0xFF8A5600),
    good: Color(0xFF007530),
    water: Color(0xFFD9E8F8),
    land: Color(0xFFFFFFFF),
    border: Color(0xFFBFCDDD),
  );
  static const dark = Look(
    band: Color(0xFF0A2656),
    page: Color(0xFF0B1320),
    card: Color(0xFF131E2F),
    line: Color(0xFF2B384C),
    muted: Color(0xFFA9B4C5),
    urgent: Color(0xFFFF9C9C),
    soon: Color(0xFFFFCB57),
    good: Color(0xFF6FD79A),
    water: Color(0xFF0E1A2B),
    land: Color(0xFF22324A),
    border: Color(0xFF3B4F6C),
  );

  Color deadline(int days) => switch (days) {
    < 0 => muted,
    <= 3 => urgent,
    <= 7 => soon,
    _ => muted,
  };

  @override
  Look copyWith() => this;

  @override
  Look lerp(Look? other, double t) => other == null || t < 0.5 ? this : other;
}

const sun = Color(0xFFFFB700);

extension LookOf on BuildContext {
  Look get look => Theme.of(this).extension<Look>()!;
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
}

/// Colour and icon of a kind of opening (src/lib/kinds.ts).
(Color, IconData) kindLook(BuildContext context, String kind) {
  final (color, icon) = switch (kind) {
    'youth_exchange' => (const Color(0xFFC04A05), Icons.groups_rounded),
    'training' => (const Color(0xFF006CE4), Icons.school_rounded),
    'volunteering' => (const Color(0xFF007530), Icons.volunteer_activism_rounded),
    'seminar' => (const Color(0xFF7A45D6), Icons.forum_rounded),
    'online' => (const Color(0xFF08708F), Icons.laptop_mac_rounded),
    _ => (const Color(0xFF8F5A00), Icons.category_rounded),
  };
  // Lighter on the dark page, so the same hue stays readable.
  return (Theme.of(context).brightness == Brightness.dark ? Color.lerp(color, Colors.white, 0.5)! : color, icon);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final look = dark ? Look.dark : Look.light;
  final ink = dark ? const Color(0xFFEDF0F5) : const Color(0xFF1A1A1A);
  final action = dark ? const Color(0xFF8AB8FF) : const Color(0xFF006CE4);
  final onAction = dark ? const Color(0xFF00224F) : Colors.white;

  final colors = ColorScheme.fromSeed(seedColor: const Color(0xFF006CE4), brightness: brightness).copyWith(
    primary: action,
    onPrimary: onAction,
    surface: look.card,
    onSurface: ink,
    onSurfaceVariant: look.muted,
    outline: dark ? const Color(0xFF5A6980) : const Color(0xFF868686),
    outlineVariant: look.line,
    surfaceTint: Colors.transparent,
    secondaryContainer: dark ? const Color(0xFF1D3C6B) : const Color(0xFFD6E6FF),
    onSecondaryContainer: dark ? const Color(0xFFDCE9FF) : const Color(0xFF003B95),
    error: look.urgent,
  );

  TextStyle style(double size, FontWeight weight, double height, {double spacing = 0, Color? color}) =>
      TextStyle(fontFamily: 'Onest', fontSize: size, fontWeight: weight, height: height, letterSpacing: spacing, color: color ?? ink);
  // Five sizes: 24 for the page, 20 for its parts, 16 to read, 14 beside it, 12 for the smallest labels.
  final text = TextTheme(
    headlineSmall: style(24, FontWeight.w700, 1.3, spacing: -0.4),
    titleLarge: style(20, FontWeight.w700, 1.35, spacing: -0.2),
    titleMedium: style(16, FontWeight.w600, 1.35),
    titleSmall: style(16, FontWeight.w500, 1.35),
    bodyLarge: style(16, FontWeight.w400, 1.55),
    bodyMedium: style(16, FontWeight.w400, 1.45),
    bodySmall: style(14, FontWeight.w400, 1.4, color: look.muted),
    labelLarge: style(16, FontWeight.w600, 1.3),
    labelMedium: style(14, FontWeight.w600, 1.3),
    labelSmall: style(12, FontWeight.w500, 1.3),
  );

  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  OutlineInputBorder field(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  return ThemeData(
    brightness: brightness,
    colorScheme: colors,
    fontFamily: 'Onest',
    textTheme: text,
    scaffoldBackgroundColor: look.page,
    extensions: [look],
    dividerTheme: DividerThemeData(color: look.line, thickness: 1, space: 1),
    appBarTheme: AppBarThemeData(
      backgroundColor: look.band,
      foregroundColor: Colors.white,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge!.copyWith(color: Colors.white),
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: look.card,
      indicatorColor: colors.secondaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelSmall!.copyWith(
          color: states.contains(WidgetState.selected) ? ink : look.muted,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52), shape: rounded, textStyle: text.labelLarge),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: rounded,
        side: BorderSide(color: colors.outline),
        foregroundColor: ink,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: text.labelLarge),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: look.card,
      selectedColor: colors.secondaryContainer,
      side: BorderSide(color: look.line),
      shape: const StadiumBorder(),
      labelStyle: text.labelMedium,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: look.card,
      hintStyle: text.bodyMedium!.copyWith(color: look.muted),
      border: field(colors.outline),
      enabledBorder: field(colors.outline),
      focusedBorder: field(action, 2),
      errorBorder: field(look.urgent),
      focusedErrorBorder: field(look.urgent, 2),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: const Color(0xFFD6E6FF),
      indicatorColor: sun,
      dividerColor: Colors.transparent,
      labelStyle: text.labelLarge,
      unselectedLabelStyle: text.labelLarge,
    ),
    listTileTheme: ListTileThemeData(iconColor: look.muted),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: action, foregroundColor: onAction, extendedTextStyle: text.labelLarge),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: look.card, showDragHandle: true),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
