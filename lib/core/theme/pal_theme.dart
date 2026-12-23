import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of PAL. Orange marks the one thing to do or look at; green only
/// means done.
@immutable
class PalColors extends ThemeExtension<PalColors> {
  const PalColors({
    required this.background,
    required this.surface,
    required this.control,
    required this.raised,
    required this.line,
    required this.ink,
    required this.soft,
    required this.faint,
    required this.accent,
    required this.accentText,
    required this.accentWash,
    required this.good,
    required this.goodWash,
    required this.caution,
    required this.cautionWash,
    required this.danger,
    required this.body,
    required this.bodyMuscle,
    required this.bodyHair,
  });

  static const light = PalColors(
    background: Color(0xFFF4F5F7),
    surface: Color(0xFFFFFFFF),
    control: Color(0xFFE7E9ED),
    raised: Color(0xFFFFFFFF),
    line: Color(0xFFD9DDE3),
    ink: Color(0xFF121417),
    soft: Color(0xFF565E69),
    faint: Color(0xFF7A828E),
    accent: Color(0xFFFF5A1F),
    accentText: Color(0xFFC23A08),
    accentWash: Color(0xFFFFE9E0),
    good: Color(0xFF15764F),
    goodWash: Color(0xFFDDF3E9),
    caution: Color(0xFF835F00),
    cautionWash: Color(0xFFFFF1C9),
    danger: Color(0xFFC22B2B),
    body: Color(0xFFE1E4E9),
    bodyMuscle: Color(0xFFC9CED6),
    bodyHair: Color(0xFF8B93A0),
  );

  static const dark = PalColors(
    background: Color(0xFF121417),
    surface: Color(0xFF1B1E23),
    control: Color(0xFF2A2F37),
    raised: Color(0xFF4A515C),
    line: Color(0xFF343A43),
    ink: Color(0xFFF4F5F7),
    soft: Color(0xFFA9B1BC),
    faint: Color(0xFF7D8692),
    accent: Color(0xFFFF5A1F),
    accentText: Color(0xFFFF8456),
    accentWash: Color(0xFF3A2119),
    good: Color(0xFF45CF93),
    goodWash: Color(0xFF173026),
    caution: Color(0xFFF2C230),
    cautionWash: Color(0xFF352C10),
    danger: Color(0xFFFF7070),
    body: Color(0xFF2C3138),
    bodyMuscle: Color(0xFF454C57),
    bodyHair: Color(0xFF6B7482),
  );

  final Color background;

  /// Panels and sheets.
  final Color surface;

  /// Buttons and fields that are not the main action.
  final Color control;

  /// The chosen part of a [control].
  final Color raised;
  final Color line;
  final Color ink;

  /// Text that explains.
  final Color soft;

  /// Empty and switched-off parts. Too light for text that must be read.
  final Color faint;

  /// Fills only. Use [accentText] for words and small icons.
  final Color accent;
  final Color accentText;
  final Color accentWash;
  final Color good;
  final Color goodWash;
  final Color caution;
  final Color cautionWash;
  final Color danger;
  final Color body;
  final Color bodyMuscle;
  final Color bodyHair;

  /// Text on [accent], in both themes.
  Color get onAccent => const Color(0xFF121417);

  @override
  PalColors copyWith() => this;

  @override
  PalColors lerp(PalColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return PalColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      control: mix(control, other.control),
      raised: mix(raised, other.raised),
      line: mix(line, other.line),
      ink: mix(ink, other.ink),
      soft: mix(soft, other.soft),
      faint: mix(faint, other.faint),
      accent: mix(accent, other.accent),
      accentText: mix(accentText, other.accentText),
      accentWash: mix(accentWash, other.accentWash),
      good: mix(good, other.good),
      goodWash: mix(goodWash, other.goodWash),
      caution: mix(caution, other.caution),
      cautionWash: mix(cautionWash, other.cautionWash),
      danger: mix(danger, other.danger),
      body: mix(body, other.body),
      bodyMuscle: mix(bodyMuscle, other.bodyMuscle),
      bodyHair: mix(bodyHair, other.bodyHair),
    );
  }
}

extension PalContext on BuildContext {
  PalColors get pal => Theme.of(this).extension<PalColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Text styles that Material has no name for.
extension PalText on TextTheme {
  /// Big numbers that must be read from an arm's length.
  TextStyle get figure => displayMedium!;

  /// Numbers that stand under each other.
  TextStyle get column => titleMedium!.copyWith(
        fontFamily: 'BarlowCondensed',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// The theme with headings that grow less than other text when someone sets
/// text very large. At twice the size they would fill the screen and break in
/// the middle of words.
ThemeData withCalmHeadings(ThemeData theme, TextScaler scaler) {
  final grown = scaler.scale(16) / 16 - 1;
  if (grown < .15) return theme;
  TextStyle calm(TextStyle? style, double share) {
    final size = style!.fontSize!;
    final wanted = size * (1 + grown * share);
    // Phones can scale big text less than small text, so this looks for the
    // size that ends up right instead of dividing once.
    var base = size;
    for (var i = 0; i < 4; i++) {
      base *= wanted / scaler.scale(base);
    }
    return style.copyWith(fontSize: base);
  }

  final text = theme.textTheme;
  return theme.copyWith(
    textTheme: text.copyWith(
      displaySmall: calm(text.displaySmall, .3),
      headlineLarge: calm(text.headlineLarge, .3),
      headlineMedium: calm(text.headlineMedium, .4),
      headlineSmall: calm(text.headlineSmall, .5),
      titleLarge: calm(text.titleLarge, .75),
    ),
  );
}

/// Centres a button's words when they take more than one line.
Widget _centred(BuildContext context, Set<WidgetState> states, Widget? child) =>
    DefaultTextStyle.merge(
      textAlign: TextAlign.center,
      child: child ?? const SizedBox.shrink(),
    );

ThemeData palTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? PalColors.dark : PalColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.accentWash,
    onPrimaryContainer: c.ink,
    secondary: c.ink,
    onSecondary: c.background,
    secondaryContainer: c.control,
    onSecondaryContainer: c.ink,
    error: c.danger,
    onError: dark ? const Color(0xFF121417) : Colors.white,
    surface: c.background,
    onSurface: c.ink,
    onSurfaceVariant: c.soft,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surface,
    surfaceContainerHighest: c.control,
    outline: c.faint,
    outlineVariant: c.line,
    inverseSurface: c.ink,
    onInverseSurface: c.background,
    inversePrimary: c.accent,
    shadow: Colors.black,
    scrim: Colors.black,
    surfaceTint: Colors.transparent,
  );

  TextStyle condensed(double size, FontWeight weight, [double height = 1.05]) =>
      TextStyle(
        fontFamily: 'BarlowCondensed',
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: 0,
        color: c.ink,
      );
  TextStyle plain(double size, FontWeight weight, Color color,
          [double height = 1.4]) =>
      TextStyle(
        fontFamily: 'Barlow',
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: 0,
        color: color,
      );
  final text = TextTheme(
    displayLarge: condensed(76, FontWeight.w700, 1),
    displayMedium: condensed(44, FontWeight.w600, 1),
    displaySmall: condensed(34, FontWeight.w600),
    headlineLarge: condensed(40, FontWeight.w600),
    headlineMedium: condensed(32, FontWeight.w600, 1.1),
    headlineSmall: condensed(26, FontWeight.w600, 1.15),
    titleLarge: plain(20, FontWeight.w600, c.ink, 1.25),
    titleMedium: plain(17, FontWeight.w600, c.ink, 1.3),
    titleSmall: plain(15, FontWeight.w600, c.ink, 1.3),
    bodyLarge: plain(17, FontWeight.w400, c.ink),
    bodyMedium: plain(16, FontWeight.w400, c.ink),
    bodySmall: plain(14.5, FontWeight.w400, c.soft, 1.35),
    labelLarge: plain(17, FontWeight.w600, c.ink, 1.2),
    labelMedium: plain(14.5, FontWeight.w600, c.ink, 1.2),
    labelSmall: plain(13, FontWeight.w500, c.soft, 1.2),
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: 'Barlow',
    textTheme: text,
    splashFactory: InkSparkle.splashFactory,
    extensions: [c],
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.ink, size: 24),
    appBarTheme: AppBarThemeData(
      backgroundColor: c.background,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 4,
      titleTextStyle: text.titleLarge,
      systemOverlayStyle: (dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.control,
        disabledForegroundColor: c.faint,
        minimumSize: const Size(64, 56),
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: text.labelLarge,
      ).copyWith(foregroundBuilder: _centred),
    ),
    // The quiet button: same size, no colour.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.control,
        foregroundColor: c.ink,
        disabledBackgroundColor: c.control,
        disabledForegroundColor: c.faint,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: const Size(64, 52),
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: text.labelLarge,
      ).copyWith(foregroundBuilder: _centred),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.ink,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: buttonShape,
        textStyle: text.labelLarge?.copyWith(fontSize: 16),
      ).copyWith(foregroundBuilder: _centred),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.ink,
        minimumSize: const Size(48, 48),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.control,
      hintStyle: text.bodyLarge?.copyWith(color: c.soft),
      prefixIconColor: c.soft,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.accent, width: 2),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? c.onAccent : c.surface),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? c.accent : c.faint),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.accent,
      inactiveTrackColor: c.control,
      thumbColor: c.accent,
      overlayColor: c.accent.withValues(alpha: .15),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      modalBackgroundColor: c.surface,
      showDragHandle: true,
      dragHandleColor: c.line,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      elevation: 0,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.background),
      actionTextColor: dark ? const Color(0xFFC23A08) : const Color(0xFFFF8456),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      linearTrackColor: c.control,
      circularTrackColor: c.control,
    ),
  );
}
