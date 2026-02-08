// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color brandPrimary = Color(0xFF0891B2);
  static const Color brandSecondary = Color(0xFF06B6D4);

  static const ColorScheme lightColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0891B2),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFCCF4FF),
    onPrimaryContainer: Color(0xFF003545),
    secondary: Color(0xFF06B6D4),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFD4F7FF),
    onSecondaryContainer: Color(0xFF003845),
    tertiary: Color(0xFF7C3AED),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFEDE9FE),
    onTertiaryContainer: Color(0xFF2E1065),
    error: Color(0xFFDC2626),
    onError: Colors.white,
    errorContainer: Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFF7F1D1D),
    surface: Color(0xFFFAFAFA),
    onSurface: Color(0xFF171717),
    surfaceContainerHighest: Color(0xFFE5E5E5),
    onSurfaceVariant: Color(0xFF525252),
    outline: Color(0xFF737373),
    outlineVariant: Color(0xFFD4D4D4),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFF262626),
    onInverseSurface: Color(0xFFF5F5F5),
    inversePrimary: Color(0xFF67E8F9),
    surfaceTint: Color(0xFF0891B2),
  );

  static const ColorScheme darkColorScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF67E8F9),
    onPrimary: Color(0xFF003545),
    primaryContainer: Color(0xFF0E7490),
    onPrimaryContainer: Color(0xFFCCF4FF),
    secondary: Color(0xFF22D3EE),
    onSecondary: Color(0xFF003845),
    secondaryContainer: Color(0xFF0E7490),
    onSecondaryContainer: Color(0xFFD4F7FF),
    tertiary: Color(0xFFA78BFA),
    onTertiary: Color(0xFF2E1065),
    tertiaryContainer: Color(0xFF5B21B6),
    onTertiaryContainer: Color(0xFFEDE9FE),
    error: Color(0xFFFCA5A5),
    onError: Color(0xFF7F1D1D),
    errorContainer: Color(0xFFB91C1C),
    onErrorContainer: Color(0xFFFEE2E2),
    surface: Color(0xFF0A0A0A),
    onSurface: Color(0xFFF5F5F5),
    surfaceContainerHighest: Color(0xFF262626),
    onSurfaceVariant: Color(0xFFA3A3A3),
    outline: Color(0xFF737373),
    outlineVariant: Color(0xFF404040),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFFF5F5F5),
    onInverseSurface: Color(0xFF262626),
    inversePrimary: Color(0xFF0891B2),
    surfaceTint: Color(0xFF67E8F9),
  );

  static const Color successLight = Color(0xFF16A34A);
  static const Color successDark = Color(0xFF4ADE80);
  static const Color successContainerLight = Color(0xFFDCFCE7);
  static const Color successContainerDark = Color(0xFF166534);

  static const Color warningLight = Color(0xFFD97706);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color warningContainerLight = Color(0xFFFEF3C7);
  static const Color warningContainerDark = Color(0xFF92400E);

  static const Color infoLight = Color(0xFF2563EB);
  static const Color infoDark = Color(0xFF60A5FA);
  static const Color infoContainerLight = Color(0xFFDBEAFE);
  static const Color infoContainerDark = Color(0xFF1E40AF);

  static Color cardLight = const Color(0xFFFFFFFF);
  static Color cardDark = const Color(0xFF171717);

  static Color elevatedLight = const Color(0xFFF5F5F5);
  static Color elevatedDark = const Color(0xFF1F1F1F);

  static Color subtleLight = const Color(0xFFF0F0F0);
  static Color subtleDark = const Color(0xFF262626);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandPrimary, brandSecondary],
  );

  static LinearGradient disabledGradientLight = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Colors.grey.shade400, Colors.grey.shade500],
  );

  static const LinearGradient disabledGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF404040), Color(0xFF525252)],
  );
}

extension SemanticColors on ColorScheme {
  Color get success => brightness == Brightness.light
      ? AppColors.successLight
      : AppColors.successDark;

  Color get successContainer => brightness == Brightness.light
      ? AppColors.successContainerLight
      : AppColors.successContainerDark;

  Color get warning => brightness == Brightness.light
      ? AppColors.warningLight
      : AppColors.warningDark;

  Color get warningContainer => brightness == Brightness.light
      ? AppColors.warningContainerLight
      : AppColors.warningContainerDark;

  Color get info => brightness == Brightness.light
      ? AppColors.infoLight
      : AppColors.infoDark;

  Color get infoContainer => brightness == Brightness.light
      ? AppColors.infoContainerLight
      : AppColors.infoContainerDark;

  Color get card => brightness == Brightness.light
      ? AppColors.cardLight
      : AppColors.cardDark;

  Color get elevated => brightness == Brightness.light
      ? AppColors.elevatedLight
      : AppColors.elevatedDark;

  Color get subtle => brightness == Brightness.light
      ? AppColors.subtleLight
      : AppColors.subtleDark;

  LinearGradient get primaryGradient => AppColors.primaryGradient;

  LinearGradient get disabledGradient => brightness == Brightness.light
      ? AppColors.disabledGradientLight
      : AppColors.disabledGradientDark;
}
