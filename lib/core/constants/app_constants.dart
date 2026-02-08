// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

class AppConstants {
  AppConstants._();

  static const String appName = 'slApp';
  static const String appTagline = 'Slap to control calls';
  static const String appVersion = '1.0.0';

  static const String channelName = 'com.appeonbd.slapp/service';

  static const Duration animationFast = Duration(milliseconds: 200);
  static const Duration animationNormal = Duration(milliseconds: 300);
  static const Duration animationSlow = Duration(milliseconds: 500);
  static const Duration splashDuration = Duration(milliseconds: 2500);

  static const String prefEnabled = 'enabled';
  static const String prefAction = 'slap_action';
  static const String prefSensitivity = 'sensitivity';
  static const String prefFirstLaunch = 'first_launch';
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

class AppRadius {
  AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = 100;
}
