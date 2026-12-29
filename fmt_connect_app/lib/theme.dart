import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// FMT brand palette — same hues as the web dashboard (globals.css).
class Fmt {
  static const blue = Color(0xFF1A56DB);
  static const blueDeep = Color(0xFF1548C0);
  static const orange = Color(0xFFF97316);
  static const orangeF = Color(0xFFFF7A1F);
  static const ink = Color(0xFF0F172A);
  static const inkRaised = Color(0xFF1D2840);
  static const mist = Color(0xFFF3F5FA);
  static const mint = Color(0xFF10B981);
  static const coral = Color(0xFFE5484D);
  static const saffron = Color(0xFFF5A524);
  static const lilac = Color(0xFF8B5CF6);
  
  /// Seen ticks: sky blue would vanish on the blue bubble.
  static const readTick = Color(0xFF5CF2D6);

  // Dark surfaces — navy-tinted FMT ink, not grey.
  static const night = Color(0xFF0B1220);
  static const nightCard = Color(0xFF131C2E);
  static const nightRaised = Color(0xFF1C273D);
}

/// Colours that differ between light and dark. Read with
/// `ChatColors.of(context)`.
class ChatColors extends ThemeExtension<ChatColors> {
  /// Ink band at the top of every screen, and what sits on it.
  final Color header;
  final Color headerField;
  final Color headerMuted;

  /// The sheet the content lies on, and the page behind grouped cards.
  final Color sheet;
  final Color page;

  final Color wallpaper;
  final String doodle;
  final Color inBubble;
  final Color inText;
  final Color outBubble;
  final Color outText;

  /// Quotes, files and buttons inside a sent bubble.
  final Color outInset;
  final Color meta;
  final Color outMeta;
  final Color dateChip;
  final Color composer;
  final Color subtle;
  final Color divider;

  /// Orange that stays readable as small text.
  final Color accentText;

  const ChatColors({
    required this.header,
    required this.headerField,
    required this.headerMuted,
    required this.sheet,
    required this.page,
    required this.wallpaper,
    required this.doodle,
    required this.inBubble,
    required this.inText,
    required this.outBubble,
    required this.outText,
    required this.outInset,
    required this.meta,
    required this.outMeta,
    required this.dateChip,
    required this.composer,
    required this.subtle,
    required this.divider,
    required this.accentText,
  });

  static ChatColors of(BuildContext context) =>
      Theme.of(context).extension<ChatColors>()!;

  static const light = ChatColors(
    header: Fmt.ink,
    headerField: Fmt.inkRaised,
    headerMuted: Color(0xFFA3AEC4),
    sheet: Colors.white,
    page: Fmt.mist,
    wallpaper: Color(0xFFE9EEF8),
    doodle: 'assets/wallpaper/doodle_light.png',
    inBubble: Colors.white,
    inText: Fmt.ink,
    outBubble: Fmt.blue,
    outText: Colors.white,
    outInset: Color(0x29FFFFFF),
    meta: Color(0xFF667085),
    outMeta: Color(0xFFD3E0FF),
    dateChip: Color(0xF5FFFFFF),
    composer: Colors.white,
    subtle: Color(0xFFF0F3F9),
    divider: Color(0xFFE7EBF3),
    accentText: Color(0xFFBF4F06),
  );

  static const dark = ChatColors(
    header: Fmt.nightCard,
    headerField: Fmt.nightRaised,
    headerMuted: Color(0xFF94A0B8),
    sheet: Fmt.night,
    page: Fmt.night,
    wallpaper: Color(0xFF0A101C),
    doodle: 'assets/wallpaper/doodle_dark.png',
    inBubble: Fmt.nightRaised,
    inText: Color(0xFFE8ECF4),
    outBubble: Color(0xFF2350B8),
    outText: Colors.white,
    outInset: Color(0x24FFFFFF),
    meta: Color(0xFF94A0B8),
    outMeta: Color(0xFFC4D4FB),
    dateChip: Color(0xF21C273D),
    composer: Fmt.nightCard,
    subtle: Fmt.nightRaised,
    divider: Color(0xFF202B42),
    accentText: Color(0xFFFFA05C),
  );

  @override
  ChatColors copyWith() => this;

  @override
  ChatColors lerp(ThemeExtension<ChatColors>? other, double t) {
    if (other is! ChatColors) return this;
    return t < 0.5 ? this : other;
  }
}

/// Status bar sits on the ink header, so its icons are always light. The
/// navigation bar follows the theme.
SystemUiOverlayStyle overlayStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: dark ? Fmt.nightCard : Colors.white,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
  );
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final cc = dark ? ChatColors.dark : ChatColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: Fmt.blue,
    brightness: brightness,
  ).copyWith(
    primary: dark ? const Color(0xFF7BA4FF) : Fmt.blue,
    onPrimary: dark ? Fmt.ink : Colors.white,
    secondary: Fmt.orange,
    onSecondary: Colors.white,
    surface: cc.sheet,
    onSurface: cc.inText,
    onSurfaceVariant: cc.meta,
    surfaceContainerHighest: cc.subtle,
    surfaceContainerHigh: dark ? Fmt.nightCard : Colors.white,
    surfaceContainer: dark ? Fmt.nightCard : Colors.white,
    surfaceContainerLow: dark ? Fmt.nightCard : Colors.white,
    outlineVariant: cc.divider,
    error: Fmt.coral,
  );

  // Material spaces body text for Roboto; Poppins is already wide.
  const tight = TextStyle(letterSpacing: 0);

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: 'Poppins',
    textTheme: const TextTheme(
      titleLarge: tight,
      titleMedium: tight,
      titleSmall: tight,
      bodyLarge: tight,
      bodyMedium: tight,
      bodySmall: tight,
      labelLarge: tight,
      labelMedium: tight,
      labelSmall: tight,
    ),
    scaffoldBackgroundColor: cc.sheet,
    splashFactory: InkSparkle.splashFactory,
    extensions: [cc],
  );

  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: cc.header,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      systemOverlayStyle: overlayStyle(brightness),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? Fmt.nightCard : Colors.white,
      indicatorColor: scheme.primary.withValues(alpha: dark ? 0.2 : 0.1),
      surfaceTintColor: Colors.transparent,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : cc.meta,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : cc.meta,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cc.subtle,
      hintStyle: TextStyle(color: cc.meta, fontSize: 14.5),
      prefixIconColor: cc.meta,
      suffixIconColor: cc.meta,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: field(Colors.transparent),
      enabledBorder: field(Colors.transparent),
      focusedBorder: field(scheme.primary, 1.6),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Fmt.blue,
        foregroundColor: Colors.white,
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
      dragHandleColor: cc.divider,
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
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: cc.divider)),
        shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? (dark ? Fmt.nightRaised : Fmt.ink)
                : Colors.transparent),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? Colors.white : cc.meta),
        textStyle: const WidgetStatePropertyAll(TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            fontWeight: FontWeight.w500)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: cc.inText),
    ),
    dividerTheme: DividerThemeData(color: cc.divider, thickness: 1, space: 1),
  );
}
