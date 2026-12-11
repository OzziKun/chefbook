import 'package:material_ui/material_ui.dart';

/// Базовые цветовые константы бренда ChefBook
abstract final class ChefPalette {
  // Dark Theme Surfaces
  static const darkBg = Color(0xFF121216);
  static const darkCard = Color(0xFF1C1C22);
  static const darkSurface = Color(0xFF22222A);
  static const darkElevated = Color(0xFF26262F);
  static const darkHighest = Color(0xFF30303C);
  static const darkTextPrimary = Color(0xFFF4F4F6);
  static const darkTextSecondary = Color(0xFFA1A1AA);
  static const darkOutline = Color(0xFF636370);
  static const darkDivider = Color(0xFF2D2D38);

  // Light Theme Surfaces
  static const lightBg = Color(0xFFF7F5F0);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightSurface = Color(0xFFF1EDE5);
  static const lightElevated = Color(0xFFE8E2D7);
  static const lightHighest = Color(0xFFDDD5C7);
  static const lightTextPrimary = Color(0xFF1D1B20);
  static const lightTextSecondary = Color(0xFF5F5B66);
  static const lightOutline = Color(0xFF8C8794);
  static const lightDivider = Color(0xFFE2DCD0);

  // Brand Accents
  static const terracottaDark = Color(0xFFF06A3E);
  static const terracottaLight = Color(0xFFD9542A);
  static const emeraldDark = Color(0xFF34D399);
  static const emeraldLight = Color(0xFF059669);
  static const tealPrepDark = Color(0xFF2DD4BF);
  static const tealPrepLight = Color(0xFF0D9488);
  static const heartDark = Color(0xFFFB7185);
  static const heartLight = Color(0xFFE11D48);

  // Photo overlay pill
  static const photoPillScrim = Color(0xC7121216);

  // Note card accent colors (6 presets)
  static const List<Color> noteAccentColors = [
    Color(0xFFF06A3E), // Terracotta
    Color(0xFF38BDF8), // Sky
    Color(0xFF34D399), // Emerald
    Color(0xFFFBBF24), // Amber
    Color(0xFFB06AB3), // Plum
    Color(0xFF2DD4BF), // Teal
  ];
}

/// 6 кураторских градиентов для карточек рецептов без фото
abstract final class ChefCardGradients {
  static const List<List<Color>> presets = [
    [Color(0xFFDF7A78), Color(0xFF8F484A)], // 0: Rose Terracotta
    [Color(0xFF4CB6AC), Color(0xFF246D6A)], // 1: Teal Emerald
    [Color(0xFFC7D554), Color(0xFF6E7F29)], // 2: Olive Lime
    [Color(0xFFB06AB3), Color(0xFF5B326B)], // 3: Plum Berry
    [Color(0xFFF2A65A), Color(0xFFA95620)], // 4: Saffron Amber
    [Color(0xFF6E85B7), Color(0xFF374469)], // 5: Slate Indigo
  ];

  static const List<String> names = [
    'Терракотовая роза',
    'Морской шалфей',
    'Оливковый лайм',
    'Сливовая ягода',
    'Шафрановый мёд',
    'Грифельный индиго',
  ];

  static LinearGradient byIndex(int index) {
    final pair = presets[index.abs() % presets.length];
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: pair,
    );
  }
}

/// Семантические токены БЖУ, Заготовок и Таймеров (ThemeExtension)
@immutable
class ChefSemanticColors extends ThemeExtension<ChefSemanticColors> {
  const ChefSemanticColors({
    required this.protein,
    required this.proteinBg,
    required this.fat,
    required this.fatBg,
    required this.carbs,
    required this.carbsBg,
    required this.kcal,
    required this.kcalBg,
    required this.prepBadge,
    required this.prepBadgeBg,
    required this.favorite,
    required this.timerRunning,
    required this.timerPaused,
    required this.timerDone,
  });

  final Color protein;
  final Color proteinBg;
  final Color fat;
  final Color fatBg;
  final Color carbs;
  final Color carbsBg;
  final Color kcal;
  final Color kcalBg;
  final Color prepBadge;
  final Color prepBadgeBg;
  final Color favorite;
  final Color timerRunning;
  final Color timerPaused;
  final Color timerDone;

  static const dark = ChefSemanticColors(
    protein: Color(0xFF38BDF8),
    proteinBg: Color(0xFF132B3A),
    fat: Color(0xFFFBBF24),
    fatBg: Color(0xFF352A11),
    carbs: Color(0xFFFB7185),
    carbsBg: Color(0xFF3A1922),
    kcal: Color(0xFF34D399),
    kcalBg: Color(0xFF123328),
    prepBadge: Color(0xFF5EEAD4),
    prepBadgeBg: Color(0xFF133432),
    favorite: Color(0xFFFB7185),
    timerRunning: Color(0xFFF06A3E),
    timerPaused: Color(0xFFFBBF24),
    timerDone: Color(0xFF34D399),
  );

  static const light = ChefSemanticColors(
    protein: Color(0xFF0284C7),
    proteinBg: Color(0xFFE0F2FE),
    fat: Color(0xFFD97706),
    fatBg: Color(0xFFFEF3C7),
    carbs: Color(0xFFE11D48),
    carbsBg: Color(0xFFFFE4E6),
    kcal: Color(0xFF059669),
    kcalBg: Color(0xFFD1FAE5),
    prepBadge: Color(0xFF0F766E),
    prepBadgeBg: Color(0xFFCCFBF1),
    favorite: Color(0xFFE11D48),
    timerRunning: Color(0xFFD9542A),
    timerPaused: Color(0xFFD97706),
    timerDone: Color(0xFF059669),
  );

  static ChefSemanticColors of(BuildContext context) {
    return Theme.of(context).extension<ChefSemanticColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  @override
  ChefSemanticColors copyWith({
    Color? protein,
    Color? proteinBg,
    Color? fat,
    Color? fatBg,
    Color? carbs,
    Color? carbsBg,
    Color? kcal,
    Color? kcalBg,
    Color? prepBadge,
    Color? prepBadgeBg,
    Color? favorite,
    Color? timerRunning,
    Color? timerPaused,
    Color? timerDone,
  }) {
    return ChefSemanticColors(
      protein: protein ?? this.protein,
      proteinBg: proteinBg ?? this.proteinBg,
      fat: fat ?? this.fat,
      fatBg: fatBg ?? this.fatBg,
      carbs: carbs ?? this.carbs,
      carbsBg: carbsBg ?? this.carbsBg,
      kcal: kcal ?? this.kcal,
      kcalBg: kcalBg ?? this.kcalBg,
      prepBadge: prepBadge ?? this.prepBadge,
      prepBadgeBg: prepBadgeBg ?? this.prepBadgeBg,
      favorite: favorite ?? this.favorite,
      timerRunning: timerRunning ?? this.timerRunning,
      timerPaused: timerPaused ?? this.timerPaused,
      timerDone: timerDone ?? this.timerDone,
    );
  }

  @override
  ChefSemanticColors lerp(
    covariant ThemeExtension<ChefSemanticColors>? other,
    double t,
  ) {
    if (other is! ChefSemanticColors) return this;
    return ChefSemanticColors(
      protein: Color.lerp(protein, other.protein, t)!,
      proteinBg: Color.lerp(proteinBg, other.proteinBg, t)!,
      fat: Color.lerp(fat, other.fat, t)!,
      fatBg: Color.lerp(fatBg, other.fatBg, t)!,
      carbs: Color.lerp(carbs, other.carbs, t)!,
      carbsBg: Color.lerp(carbsBg, other.carbsBg, t)!,
      kcal: Color.lerp(kcal, other.kcal, t)!,
      kcalBg: Color.lerp(kcalBg, other.kcalBg, t)!,
      prepBadge: Color.lerp(prepBadge, other.prepBadge, t)!,
      prepBadgeBg: Color.lerp(prepBadgeBg, other.prepBadgeBg, t)!,
      favorite: Color.lerp(favorite, other.favorite, t)!,
      timerRunning: Color.lerp(timerRunning, other.timerRunning, t)!,
      timerPaused: Color.lerp(timerPaused, other.timerPaused, t)!,
      timerDone: Color.lerp(timerDone, other.timerDone, t)!,
    );
  }
}

/// Material 3 ColorSchemes для Dark (default) и Light тем
abstract final class ChefColorSchemes {
  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: ChefPalette.terracottaDark,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFF3D2118),
    onPrimaryContainer: Color(0xFFFFB89E),
    secondary: ChefPalette.emeraldDark,
    onSecondary: Color(0xFF062E20),
    secondaryContainer: Color(0xFF14352A),
    onSecondaryContainer: Color(0xFFA7F3D0),
    tertiary: ChefPalette.tealPrepDark,
    onTertiary: Color(0xFF062E2B),
    tertiaryContainer: Color(0xFF133432),
    onTertiaryContainer: Color(0xFF99F6E4),
    error: Color(0xFFFB7185),
    onError: Color(0xFF4C0519),
    errorContainer: Color(0xFF3F1720),
    onErrorContainer: Color(0xFFFECDD3),
    surface: ChefPalette.darkBg,
    onSurface: ChefPalette.darkTextPrimary,
    onSurfaceVariant: ChefPalette.darkTextSecondary,
    surfaceContainerLowest: Color(0xFF0C0C0F),
    surfaceContainerLow: ChefPalette.darkCard,
    surfaceContainer: ChefPalette.darkSurface,
    surfaceContainerHigh: ChefPalette.darkElevated,
    surfaceContainerHighest: ChefPalette.darkHighest,
    outline: ChefPalette.darkOutline,
    outlineVariant: ChefPalette.darkDivider,
    shadow: Colors.black,
    scrim: Color(0xCC000000),
    inverseSurface: ChefPalette.lightBg,
    onInverseSurface: ChefPalette.lightTextPrimary,
    inversePrimary: ChefPalette.terracottaLight,
  );

  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: ChefPalette.terracottaLight,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFFFE6DC),
    onPrimaryContainer: Color(0xFF7A270B),
    secondary: ChefPalette.emeraldLight,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFD1FAE5),
    onSecondaryContainer: Color(0xFF065F46),
    tertiary: ChefPalette.tealPrepLight,
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFCCFBF1),
    onTertiaryContainer: Color(0xFF115E59),
    error: Color(0xFFDC2626),
    onError: Colors.white,
    errorContainer: Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFF991B1B),
    surface: ChefPalette.lightBg,
    onSurface: ChefPalette.lightTextPrimary,
    onSurfaceVariant: ChefPalette.lightTextSecondary,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: ChefPalette.lightCard,
    surfaceContainer: ChefPalette.lightSurface,
    surfaceContainerHigh: ChefPalette.lightElevated,
    surfaceContainerHighest: ChefPalette.lightHighest,
    outline: ChefPalette.lightOutline,
    outlineVariant: ChefPalette.lightDivider,
    shadow: Color(0x1F1D1B20),
    scrim: Color(0x99000000),
    inverseSurface: ChefPalette.darkCard,
    onInverseSurface: ChefPalette.darkTextPrimary,
    inversePrimary: ChefPalette.terracottaDark,
  );
}

/// Единые радиусы и отступы
abstract final class ChefTokens {
  static const double spaceXxs = 4;
  static const double spaceXs = 8;
  static const double spaceSm = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 20;
  static const double spaceXl = 24;
  static const double spaceXxl = 32;

  static const double radiusXs = 8;
  static const double radiusSm = 12;
  static const double radiusCard = 16;
  static const double radiusLg = 20;
  static const double radiusSheet = 24;
  static const double radiusPill = 999;

  static const double minTouchTarget = 48;
  static const double navBarHeight = 68;
  static const double timerBarHeight = 56;
}

/// Специальные кухонные числовые стили (табличные цифры)
abstract final class ChefTextStyles {
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle weightHero(BuildContext context) => TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: Theme.of(context).colorScheme.onSurface,
        fontFeatures: tabular,
      );

  static TextStyle ingredientQty(BuildContext context, {Color? color}) =>
      TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: color ?? Theme.of(context).colorScheme.onSurface,
        fontFeatures: tabular,
      );

  static TextStyle timerClock(BuildContext context, {Color? color}) =>
      TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.15,
        color: color ?? Theme.of(context).colorScheme.onSurface,
        fontFeatures: tabular,
      );
}

/// Конструктор Material 3 ThemeData (Dark + Light)
abstract final class ChefTheme {
  static ThemeData dark() => _build(ChefColorSchemes.dark, ChefSemanticColors.dark);
  static ThemeData light() => _build(ChefColorSchemes.light, ChefSemanticColors.light);

  static ThemeData _build(ColorScheme cs, ChefSemanticColors semantic) {
    final isDark = cs.brightness == Brightness.dark;

    final textTheme = TextTheme(
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.4,
        color: cs.onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.2,
        color: cs.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.30,
        color: cs.onSurface,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.28,
        color: cs.onSurface,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.50,
        color: cs.onSurface,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.42,
        color: cs.onSurface,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.35,
        letterSpacing: 0.1,
        color: cs.onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.20,
        letterSpacing: 0.1,
        color: cs.onSurface,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.15,
        letterSpacing: 0.2,
        color: cs.onSurface,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.10,
        letterSpacing: 0.2,
        color: cs.onSurfaceVariant,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: cs.brightness,
      colorScheme: cs,
      scaffoldBackgroundColor: cs.surface,
      textTheme: textTheme,
      extensions: [semantic],
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: cs.surfaceContainerLow,
        elevation: isDark ? 0 : 1,
        shadowColor: cs.shadow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
          side: BorderSide(color: cs.outlineVariant, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(ChefTokens.radiusSheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusLg),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: ChefTokens.navBarHeight,
        backgroundColor: cs.surfaceContainerLow,
        indicatorColor: cs.primaryContainer,
        surfaceTintColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? cs.primary : cs.onSurfaceVariant,
            overflow: TextOverflow.fade,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cs.surfaceContainerLow,
        indicatorColor: cs.primaryContainer,
        selectedIconTheme: IconThemeData(color: cs.onPrimaryContainer),
        unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: cs.primary,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: cs.onSurfaceVariant,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
          borderSide: BorderSide(color: cs.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
          borderSide: BorderSide(color: cs.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
        hintStyle: TextStyle(color: cs.outline, fontSize: 14),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cs.surfaceContainer,
        selectedColor: cs.primaryContainer,
        labelStyle: textTheme.labelMedium,
        side: BorderSide(color: cs.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: cs.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        contentTextStyle: textTheme.bodyMedium,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
        ),
      ),
    );
  }
}
