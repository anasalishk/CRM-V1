import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// FMT brand palette — same hues as the web dashboard (globals.css).
class Fmt {
  static const blue = Color(0xFF1A56DB);
  static const blueDeep = Color(0xFF1548C0);
  static const orange = Color(0xFFF97316);
  static const orangeF = Color(0xFFFF7A1F);
  static const ink = Color(0xFF0F172A);
  static const paper = Color(0xFFFAF8F5);
  static const mint = Color(0xFF10B981);
  static const coral = Color(0xFFE5484D);
  static const saffron = Color(0xFFF5A524);
  static const lilac = Color(0xFF8B5CF6);
  static const readTick = Color(0xFF38BDF8);

  // Dark surfaces — navy-tinted FMT ink, not grey.
  static const night = Color(0xFF0B1220);
  static const nightCard = Color(0xFF131C2E);
  static const nightRaised = Color(0xFF1A2438);
}

/// Colours that differ between light and dark and are used all over the
/// chat UI. Read with `ChatColors.of(context)`.
class ChatColors extends ThemeExtension<ChatColors> {
  final Color wallpaper;
  final Color wallpaperDot;
  final Color inBubble;
  final Color inText;
  final Color outBubble;
  final Color outText;
  final Color meta;
  final Color outMeta;
  final Color dateChip;
  final Color composer;
  final Color subtle;
  final Color divider;

  const ChatColors({
    required this.wallpaper,
    required this.wallpaperDot,
    required this.inBubble,
    required this.inText,
    required this.outBubble,
    required this.outText,
    required this.meta,
    required this.outMeta,
    required this.dateChip,
    required this.composer,
    required this.subtle,
    required this.divider,
  });

  static ChatColors of(BuildContext context) =>
      Theme.of(context).extension<ChatColors>()!;

  static const light = ChatColors(
    wallpaper: Color(0xFFF3EFE9),
    wallpaperDot: Color(0x141A56DB),
    inBubble: Colors.white,
    inText: Fmt.ink,
    outBubble: Color(0xFFDCE8FF),
    outText: Fmt.ink,
    meta: Color(0xFF7B8394),
    outMeta: Color(0xFF5B6C8F),
    dateChip: Color(0xF2FFFFFF),
    composer: Colors.white,
    subtle: Color(0xFFF1EEE9),
    divider: Color(0xFFECE8E2),
  );

  static const dark = ChatColors(
    wallpaper: Color(0xFF0A101C),
    wallpaperDot: Color(0x1A7FA6F5),
    inBubble: Fmt.nightRaised,
    inText: Color(0xFFE8ECF4),
    outBubble: Color(0xFF1E3F8A),
    outText: Colors.white,
    meta: Color(0xFF8A94A8),
    outMeta: Color(0xFFB4C6EE),
    dateChip: Color(0xF21A2438),
    composer: Fmt.nightCard,
    subtle: Fmt.nightRaised,
    divider: Color(0xFF1F2A40),
  );

  @override
  ChatColors copyWith() => this;

  @override
  ChatColors lerp(ThemeExtension<ChatColors>? other, double t) {
    if (other is! ChatColors) return this;
    return t < 0.5 ? this : other;
  }
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Fmt.blue,
    brightness: brightness,
  ).copyWith(
    primary: dark ? const Color(0xFF6E9BFF) : Fmt.blue,
    onPrimary: Colors.white,
    secondary: Fmt.orange,
    onSecondary: Colors.white,
    surface: dark ? Fmt.night : Fmt.paper,
    onSurface: dark ? const Color(0xFFE8ECF4) : Fmt.ink,
    surfaceContainerHighest: dark ? Fmt.nightRaised : const Color(0xFFF1EEE9),
    surfaceContainerHigh: dark ? Fmt.nightCard : Colors.white,
    surfaceContainer: dark ? Fmt.nightCard : Colors.white,
    surfaceContainerLow: dark ? Fmt.nightCard : Colors.white,
    outlineVariant: dark ? const Color(0xFF243049) : const Color(0xFFE6E1DA),
    error: Fmt.coral,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: 'Poppins',
    scaffoldBackgroundColor: scheme.surface,
    splashFactory: InkSparkle.splashFactory,
    extensions: [dark ? ChatColors.dark : ChatColors.light],
  );

  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Fmt.night,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.white,
            ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? Fmt.nightCard : Colors.white,
      indicatorColor: (dark ? const Color(0xFF6E9BFF) : Fmt.blue)
          .withValues(alpha: 0.14),
      surfaceTintColor: Colors.transparent,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Fmt.nightRaised : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
            fontFamily: 'Poppins', fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? Fmt.nightCard : Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? Fmt.nightRaised : Fmt.ink,
      contentTextStyle:
          const TextStyle(fontFamily: 'Poppins', color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerTheme: DividerThemeData(
      color: dark ? ChatColors.dark.divider : ChatColors.light.divider,
      thickness: 1,
      space: 1,
    ),
  );
}
