import 'package:flutter/material.dart';

/// Цвета как в веб-версии (packages/shared/src/styles.css), светлая и тёмная палитры.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.fg,
    required this.muted,
    required this.primary,
    required this.primarySoft,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
  });

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color border;
  final Color fg;
  final Color muted;
  final Color primary;
  final Color primarySoft;
  final Color success;
  final Color successSoft;
  final Color danger;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;

  static const light = Palette(
    bg: Color(0xFFF6F7FB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF1F3F9),
    border: Color(0xFFE3E6EF),
    fg: Color(0xFF0F1729),
    muted: Color(0xFF5D6680),
    primary: Color(0xFF4F46E5),
    primarySoft: Color(0xFFEEF0FF),
    success: Color(0xFF059669),
    successSoft: Color(0xFFE7F8F1),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0xFFFDEEEE),
    warning: Color(0xFFB45309),
    warningSoft: Color(0xFFFDF4E3),
  );

  static const dark = Palette(
    bg: Color(0xFF0B0F1A),
    surface: Color(0xFF121829),
    surface2: Color(0xFF1A2236),
    border: Color(0xFF263049),
    fg: Color(0xFFE7EAF3),
    muted: Color(0xFF95A0BB),
    primary: Color(0xFF818CF8),
    primarySoft: Color(0xFF1E2347),
    success: Color(0xFF34D399),
    successSoft: Color(0xFF0F2A22),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF2F1517),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF2C2310),
  );

  static const gold = Color(0xFFF5B301);
  static const silver = Color(0xFF9CA3AF);
  static const bronze = Color(0xFFC2773A);

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) => t < 0.5 || other is! Palette ? this : other;
}

extension PaletteContext on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>() ?? Palette.light;
}

ThemeData buildTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF4F46E5), brightness: brightness).copyWith(
    primary: p.primary,
    onPrimary: brightness == Brightness.dark ? p.bg : Colors.white,
    primaryContainer: p.primarySoft,
    onPrimaryContainer: p.primary,
    surface: p.surface,
    onSurface: p.fg,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface2,
    surfaceContainerHighest: p.surface2,
    outline: p.border,
    outlineVariant: p.border,
    error: p.danger,
  );
  final radius = BorderRadius.circular(14);
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);

  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    extensions: [p],
    dividerColor: p.border,
    hintColor: p.muted,
    textTheme: base.textTheme.apply(bodyColor: p.fg, displayColor: p.fg),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.fg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.fg),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.border)),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.primarySoft,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11.5,
          letterSpacing: -0.1,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? p.primary : p.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: states.contains(WidgetState.selected) ? p.primary : p.muted),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: p.border),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: p.primarySoft,
        selectedForegroundColor: p.primary,
        side: BorderSide(color: p.border),
        visualDensity: VisualDensity.compact,
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      side: BorderSide(color: p.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    listTileTheme: ListTileThemeData(iconColor: p.muted, textColor: p.fg),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface, surfaceTintColor: Colors.transparent),
    tabBarTheme: TabBarThemeData(
      labelColor: p.primary,
      unselectedLabelColor: p.muted,
      indicatorColor: p.primary,
      dividerColor: p.border,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
  );
}

/// Оформление поля ввода в общем стиле.
InputDecoration fieldDecoration(BuildContext context, String label, {IconData? icon, String? error, String? hint, String? suffix}) {
  final p = context.palette;
  OutlineInputBorder border(Color color) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color));
  return InputDecoration(
    labelText: label.isEmpty ? null : label,
    hintText: hint,
    suffixText: suffix,
    errorText: error,
    errorMaxLines: 3,
    alignLabelWithHint: true,
    prefixIcon: icon == null ? null : Icon(icon),
    filled: true,
    fillColor: p.surface,
    border: border(p.border),
    enabledBorder: border(p.border),
    focusedBorder: border(p.primary),
    errorBorder: border(p.danger),
    focusedErrorBorder: border(p.danger),
  );
}
