import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 토큰으로 구성한 라이트 테마(DESIGN.md 11.1). `fromSeed`는 쓰지 않는다.
/// 버튼·칩·입력칸·카드·시트·AppBar의 기본 모양은 여기서 한 번에 정하고,
/// 화면 코드는 스타일을 따로 덮어쓰지 않는다.
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.ink,
    onPrimary: AppColors.paper,
    // 선택된 칩·세그먼트는 먹색 바탕에 흰 글자.
    secondary: AppColors.ink,
    onSecondary: AppColors.paper,
    secondaryContainer: AppColors.ink,
    onSecondaryContainer: AppColors.paper,
    // "최적 가성비" 표시 바탕. 그 위 글자는 항상 ink.
    tertiary: AppColors.mark,
    onTertiary: AppColors.ink,
    tertiaryContainer: AppColors.mark,
    onTertiaryContainer: AppColors.ink,
    error: AppColors.warn,
    onError: AppColors.paper,
    surface: AppColors.paper,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.inkSub,
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: AppColors.paper,
    surfaceContainerLow: AppColors.paper,
    surfaceContainer: AppColors.paperSunk,
    surfaceContainerHigh: AppColors.paperSunk,
    surfaceContainerHighest: AppColors.paperSunk,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
  );

  // Material이 쓰는 텍스트 역할을 여섯 단계(5.2)에 대응시킨다.
  final textTheme = TextTheme(
    displayLarge: AppText.figureXL,
    displayMedium: AppText.figureL,
    displaySmall: AppText.figureL,
    headlineLarge: AppText.title,
    headlineMedium: AppText.title,
    headlineSmall: AppText.title,
    titleLarge: AppText.title,
    titleMedium: AppText.bodyStrong,
    titleSmall: AppText.labelStrong,
    bodyLarge: AppText.body,
    bodyMedium: AppText.body,
    bodySmall: AppText.caption.copyWith(color: AppColors.inkSub),
    labelLarge: AppText.bodyStrong,
    labelMedium: AppText.label,
    labelSmall: AppText.caption,
  );

  final buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
    RoundedRectangleBorder(borderRadius: AppRadius.boxAll),
  );
  const buttonSize = WidgetStatePropertyAll<Size>(Size(64, AppSize.button));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppFont.family,
    textTheme: textTheme,
    scaffoldBackgroundColor: AppColors.paper,
    canvasColor: AppColors.paper,
    dividerColor: AppColors.line,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: AppText.title,
    ),
    // 주 버튼: 먹색 바탕 + 흰 글자(5.1). 높이 56.
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: buttonSize,
        shape: buttonShape,
        elevation: const WidgetStatePropertyAll(0),
        textStyle: WidgetStatePropertyAll(AppText.bodyStrong),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.line : AppColors.ink,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.inkSub : AppColors.paper,
        ),
      ),
    ),
    // 낮춘 주 버튼: 투명 바탕 + ink 1 테두리. 높이는 그대로 56.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: buttonSize,
        shape: buttonShape,
        textStyle: WidgetStatePropertyAll(AppText.bodyStrong),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.inkSub : AppColors.ink,
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => BorderSide(
            color: s.contains(WidgetState.disabled) ? AppColors.line : AppColors.ink,
            width: AppStroke.thin,
          ),
        ),
      ),
    ),
    // 글자 버튼: 터치 영역 48.
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, AppSize.touch)),
        shape: buttonShape,
        textStyle: WidgetStatePropertyAll(AppText.bodyStrong),
        foregroundColor: const WidgetStatePropertyAll(AppColors.ink),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.square(AppSize.touch)),
        foregroundColor: const WidgetStatePropertyAll(AppColors.ink),
      ),
    ),
    // 그림자 없음. 감싸는 상자는 가는 선으로만(4.1).
    cardTheme: CardThemeData(
      color: AppColors.paper,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.boxAll,
        side: const BorderSide(color: AppColors.line, width: AppStroke.thin),
      ),
    ),
    // 칩: 테두리 칩, 반경 8(알약 모양 아님). 켜지면 ink 바탕.
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.paper,
      selectedColor: AppColors.ink,
      disabledColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      pressElevation: 0,
      showCheckmark: false,
      side: const BorderSide(color: AppColors.line, width: AppStroke.thin),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.boxAll),
      labelStyle: AppText.label,
      secondaryLabelStyle: AppText.label.copyWith(color: AppColors.paper),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.paperSunk,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s16),
      hintStyle: AppText.body.copyWith(color: AppColors.inkSub),
      labelStyle: AppText.label.copyWith(color: AppColors.inkSub),
      floatingLabelStyle: AppText.label.copyWith(color: AppColors.inkSub),
      border: OutlineInputBorder(borderRadius: AppRadius.boxAll, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: AppRadius.boxAll, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.boxAll,
        borderSide: const BorderSide(color: AppColors.ink, width: AppStroke.thin),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppRadius.boxAll,
        borderSide: const BorderSide(color: AppColors.warn, width: AppStroke.thin),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppRadius.boxAll,
        borderSide: const BorderSide(color: AppColors.warn, width: AppStroke.strong),
      ),
      errorStyle: AppText.caption.copyWith(color: AppColors.warn),
    ),
    // 시트: 위쪽 모서리 20, 그림자 없음, 배경 어둡게만.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.sheetTop),
      clipBehavior: Clip.antiAlias,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: AppStroke.thin, space: AppStroke.thin),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.ink,
      titleTextStyle: AppText.body,
      subtitleTextStyle: AppText.label.copyWith(color: AppColors.inkSub),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.ink),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: AppText.label.copyWith(color: AppColors.paper),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.boxAll),
    ),
  );
}
