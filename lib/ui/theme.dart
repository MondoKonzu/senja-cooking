import 'package:flutter/material.dart';

/// The app's look, from the palette in `palette`: ink navy, deep teal,
/// orange, aqua and saffron. Orange is the main color but only ever a
/// fill (buttons, FAB, checkboxes, the nav indicator, favorites) with ink
/// on it, since orange text on a light surface is unreadable. Accent text,
/// links and focus use teal. Headings use Young Serif, everything else
/// Figtree (both bundled in assets/fonts).
abstract final class AppTheme {
  static const _serif = 'YoungSerif';
  static const _sans = 'Figtree';

  static const _ink = Color(0xFF11222C);
  static const _deepTeal = Color(0xFF1C5858);
  static const _orange = Color(0xFFF69000);
  static const _aqua = Color(0xFF53B1B1);
  static const _saffron = Color(0xFFF6C624);

  /// Collection tiles and photo-less recipes cycle through the palette
  /// at full strength, in both modes.
  /// Collections can pick any color; these and the extra glazes after them
  /// are the quick picks.
  static const _glazes = KitchenColors(glazes: [
    Glaze(_orange, _ink),
    Glaze(_deepTeal, Color(0xFFF4F7F7)),
    Glaze(_saffron, _ink),
    Glaze(_aqua, _ink),
  ], extraGlazes: [
    Glaze(Color(0xFFB5482A), Color(0xFFFFFFFF)), // terracotta
    Glaze(Color(0xFF6B7A2E), Color(0xFFFFFFFF)), // olive
    Glaze(Color(0xFF9C3D63), Color(0xFFFFFFFF)), // berry
    Glaze(Color(0xFF5B4B8A), Color(0xFFFFFFFF)), // plum
  ]);

  static final light = _build(const ColorScheme(
    brightness: Brightness.light,
    primary: _orange,
    onPrimary: _ink,
    primaryContainer: Color(0xFFFFE1B8),
    onPrimaryContainer: _ink,
    secondary: _deepTeal,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: _saffron,
    onSecondaryContainer: _ink,
    tertiary: _aqua,
    onTertiary: _ink,
    tertiaryContainer: Color(0xFFCDE8E8),
    onTertiaryContainer: _ink,
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),
    surface: Color(0xFFF4F7F7), // sea mist
    onSurface: _ink,
    onSurfaceVariant: Color(0xFF4A5D66),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFEEF3F3),
    surfaceContainer: Color(0xFFE8EEEF),
    surfaceContainerHigh: Color(0xFFE2E9EA),
    surfaceContainerHighest: Color(0xFFDBE4E5),
    outline: Color(0xFF7F9299),
    outlineVariant: Color(0xFFD3DDDF),
    inverseSurface: _ink,
    onInverseSurface: Color(0xFFE8EFF0),
    inversePrimary: _orange,
    surfaceTint: Colors.transparent,
  ), _glazes);

  static final dark = _build(const ColorScheme(
    brightness: Brightness.dark,
    primary: _orange,
    onPrimary: _ink,
    primaryContainer: Color(0xFF7A4800),
    onPrimaryContainer: Color(0xFFFFDDB3),
    secondary: _aqua,
    onSecondary: _ink,
    secondaryContainer: _deepTeal,
    onSecondaryContainer: Color(0xFFD6F0F0),
    tertiary: _saffron,
    onTertiary: _ink,
    tertiaryContainer: Color(0xFF5A4800),
    onTertiaryContainer: Color(0xFFFFE68A),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: _ink,
    onSurface: Color(0xFFE6EEF0),
    onSurfaceVariant: Color(0xFFA9BCC3),
    surfaceContainerLowest: Color(0xFF0C1A22),
    surfaceContainerLow: Color(0xFF162A35),
    surfaceContainer: Color(0xFF1A2F3B),
    surfaceContainerHigh: Color(0xFF213844),
    surfaceContainerHighest: Color(0xFF29424F),
    outline: Color(0xFF7A8F98),
    outlineVariant: Color(0xFF2E4653),
    inverseSurface: Color(0xFFE6EEF0),
    onInverseSurface: _ink,
    inversePrimary: _deepTeal,
    surfaceTint: Colors.transparent,
  ), _glazes);

  static ThemeData _build(ColorScheme scheme, KitchenColors kitchen) {
    final dark = scheme.brightness == Brightness.dark;
    // Raised surfaces are white paper in light mode, and sit a
    // step above the background in dark mode.
    final paper =
        dark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest;
    final base = ThemeData(colorScheme: scheme, fontFamily: _sans);
    TextStyle serif(double size, double height) => TextStyle(
        fontFamily: _serif,
        fontWeight: FontWeight.w400,
        fontSize: size,
        height: height,
        letterSpacing: -0.2);
    final text = base.textTheme.copyWith(
      displaySmall: serif(34, 1.15),
      headlineMedium: serif(28, 1.2),
      headlineSmall: serif(24, 1.25),
      titleLarge: serif(21, 1.3),
      titleMedium: base.textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
      titleSmall: base.textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
      labelLarge: base.textTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.1),
    ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
    final hairline = BorderSide(color: scheme.outlineVariant);

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [kitchen],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.headlineSmall,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: paper,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 72,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) =>
            text.labelMedium?.copyWith(
                letterSpacing: 0,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w500)),
      ),
      cardTheme: CardThemeData(
        color: paper,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: hairline),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: paper,
        selectedColor: scheme.secondaryContainer,
        side: WidgetStateBorderSide.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? BorderSide(color: scheme.secondaryContainer)
                : hairline),
        shape: const StadiumBorder(),
        labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w500),
        iconTheme: IconThemeData(color: scheme.secondary, size: 18),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(paper),
        elevation: const WidgetStatePropertyAll(0),
        side: WidgetStatePropertyAll(hairline),
        hintStyle: WidgetStatePropertyAll(
            text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: hairline),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: hairline),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.secondary, width: 2),
        ),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) =>
            TextStyle(
                color: states.contains(WidgetState.error)
                    ? scheme.error
                    : states.contains(WidgetState.focused)
                        ? scheme.secondary
                        : scheme.onSurfaceVariant)),
      ),
      // Orange text is unreadable on light surfaces, so text and outlined
      // buttons use teal; filled buttons keep orange with ink on it.
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: scheme.secondary)),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(foregroundColor: scheme.secondary)),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.secondary,
        selectionHandleColor: scheme.secondary,
        selectionColor: scheme.secondary.withValues(alpha: 0.3),
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: text.bodyLarge
            ?.copyWith(fontWeight: FontWeight.w600, height: 1.3),
        subtitleTextStyle:
            text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        selectedColor: scheme.onSurface,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: paper,
        titleTextStyle: text.titleLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle:
            text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        actionTextColor: scheme.inversePrimary,
      ),
      dividerTheme: DividerThemeData(
          color: scheme.outlineVariant, thickness: 1, space: 24),
    );
  }
}

/// A tile color and the ink that reads on it.
class Glaze {
  const Glaze(this.background, this.foreground);

  /// Any [background], with dark or light ink, whichever reads better.
  factory Glaze.on(Color background) => Glaze(
        background,
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark
            ? const Color(0xFFF4F7F7)
            : AppTheme._ink,
      );

  final Color background;
  final Color foreground;
}

/// Colors outside [ColorScheme]: the ceramic glazes that collection tiles
/// and photo-less recipes cycle through.
class KitchenColors extends ThemeExtension<KitchenColors> {
  const KitchenColors({required this.glazes, this.extraGlazes = const []});

  /// Cycled through by [glazeFor].
  final List<Glaze> glazes;

  /// Never cycled; only offered as quick picks for collections.
  final List<Glaze> extraGlazes;

  /// The quick picks in the collection color sheet.
  List<Glaze> get swatches => [...glazes, ...extraGlazes];

  /// A stable glaze for [seed], so an item keeps its color.
  Glaze glazeFor(int seed) => glazes[seed % glazes.length];

  /// A collection's chosen [color] (opaque ARGB, see `Collections.color`),
  /// or the automatic one from its [id] when there is none or it's invalid.
  Glaze collectionGlaze(int id, int? color) =>
      color != null && color >= 0xFF000000 && color <= 0xFFFFFFFF
          ? Glaze.on(Color(color))
          : glazeFor(id);

  static KitchenColors of(BuildContext context) =>
      Theme.of(context).extension<KitchenColors>()!;

  @override
  KitchenColors copyWith({List<Glaze>? glazes, List<Glaze>? extraGlazes}) =>
      KitchenColors(
        glazes: glazes ?? this.glazes,
        extraGlazes: extraGlazes ?? this.extraGlazes,
      );

  @override
  KitchenColors lerp(KitchenColors? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}
