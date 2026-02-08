// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CalibrationData {
  final double lowThreshold;
  final double mediumThreshold;
  final double highThreshold;
  final DateTime calibratedAt;

  const CalibrationData({
    required this.lowThreshold,
    required this.mediumThreshold,
    required this.highThreshold,
    required this.calibratedAt,
  });

  factory CalibrationData.defaults() {
    return CalibrationData(
      lowThreshold: 7.0,
      mediumThreshold: 5.0,
      highThreshold: 3.5,
      calibratedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'lowThreshold': lowThreshold,
    'mediumThreshold': mediumThreshold,
    'highThreshold': highThreshold,
    'calibratedAt': calibratedAt.toIso8601String(),
  };

  factory CalibrationData.fromJson(Map<String, dynamic> json) {
    return CalibrationData(
      lowThreshold: (json['lowThreshold'] as num).toDouble(),
      mediumThreshold: (json['mediumThreshold'] as num).toDouble(),
      highThreshold: (json['highThreshold'] as num).toDouble(),
      calibratedAt: DateTime.parse(json['calibratedAt'] as String),
    );
  }

  double getThresholdForSensitivity(double sensitivity) {
    // Map sensitivity to thresholds:
    // 0.0 (low sensitivity) -> lowThreshold (harder slap needed)
    // 0.5 (medium) -> mediumThreshold
    // 1.0 (high sensitivity) -> highThreshold (lighter slap triggers)
    if (sensitivity <= 0.5) {
      // Interpolate between low and medium
      final t = sensitivity * 2;
      return lowThreshold + (mediumThreshold - lowThreshold) * t;
    } else {
      // Interpolate between medium and high
      final t = (sensitivity - 0.5) * 2;
      return mediumThreshold + (highThreshold - mediumThreshold) * t;
    }
  }

  @override
  String toString() =>
      'CalibrationData(low: $lowThreshold, medium: $mediumThreshold, high: $highThreshold)';
}

enum CalibrationLevel { low, medium, high }

extension CalibrationLevelExt on CalibrationLevel {
  String get label => switch (this) {
    CalibrationLevel.low => 'Hard Slap',
    CalibrationLevel.medium => 'Medium Slap',
    CalibrationLevel.high => 'Light Tap',
  };

  String get instruction => switch (this) {
    CalibrationLevel.low => 'Give a FIRM slap on the back of your phone',
    CalibrationLevel.medium => 'Give a moderate slap on the back',
    CalibrationLevel.high => 'Give a gentle tap on the back',
  };

  String get emoji => switch (this) {
    CalibrationLevel.low => '💥',
    CalibrationLevel.medium => '✋',
    CalibrationLevel.high => '👆',
  };
}

class CalibrationService {
  static const String _calibrationKey = 'slap_calibration_data';
  static const String _onboardingCompleteKey = 'onboarding_complete';
  static const MethodChannel _channel = MethodChannel(
    'com.appeonbd.slapp/slap',
  );

  CalibrationData? _calibrationData;
  SharedPreferences? _prefs;

  CalibrationData get calibrationData =>
      _calibrationData ?? CalibrationData.defaults();

  bool get isCalibrated => _calibrationData != null;

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    await _loadCalibration();
  }

  Future<void> _loadCalibration() async {
    final jsonStr = _prefs?.getString(_calibrationKey);
    if (jsonStr != null) {
      try {
        final json = jsonDecode(jsonStr) as Map<String, dynamic>;
        _calibrationData = CalibrationData.fromJson(json);
      } catch (e) {
        _calibrationData = null;
      }
    }
  }

  Future<void> _saveCalibration(CalibrationData data) async {
    _calibrationData = data;
    final jsonStr = jsonEncode(data.toJson());
    await _prefs?.setString(_calibrationKey, jsonStr);
  }

  Future<bool> isOnboardingComplete() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs?.getBool(_onboardingCompleteKey) ?? false;
  }

  Future<void> setOnboardingComplete() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setBool(_onboardingCompleteKey, true);
  }

  Future<void> resetOnboarding() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.remove(_onboardingCompleteKey);
    await _prefs?.remove(_calibrationKey);
    _calibrationData = null;
  }

  Future<bool> startCalibrationMode() async {
    try {
      final result = await _channel.invokeMethod<bool>('startCalibration');
      return result ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<void> stopCalibrationMode() async {
    try {
      await _channel.invokeMethod('stopCalibration');
    } on PlatformException catch (_) {}
  }

  Future<double?> getLastGForce() async {
    try {
      final result = await _channel.invokeMethod<double>('getLastGForce');
      return result;
    } catch (e) {
      return null;
    }
  }

  Future<bool> hasSlapDetected() async {
    try {
      final result = await _channel.invokeMethod<bool>('hasSlapDetected');
      return result ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<double?> getConfirmedPeak() async {
    try {
      final result = await _channel.invokeMethod<double>('getConfirmedPeak');
      return result;
    } catch (e) {
      return null;
    }
  }

  Future<void> resetForNextSample() async {
    try {
      await _channel.invokeMethod('resetForNextSample');
    } on PlatformException catch (_) {}
  }

  Future<double?> recordCalibrationSample() async {
    try {
      final result = await _channel.invokeMethod<double>(
        'recordCalibrationSample',
      );
      return result;
    } catch (e) {
      return null;
    }
  }

  Future<void> completeCalibration({
    required double lowSample,
    required double mediumSample,
    required double highSample,
  }) async {
    // Set threshold at 70% of the recorded value to allow for natural variation
    final data = CalibrationData(
      lowThreshold: lowSample * 0.7,
      mediumThreshold: mediumSample * 0.7,
      highThreshold: highSample * 0.7,
      calibratedAt: DateTime.now(),
    );

    await _saveCalibration(data);

    try {
      await _channel.invokeMethod('setCalibration', {
        'lowThreshold': data.lowThreshold,
        'mediumThreshold': data.mediumThreshold,
        'highThreshold': data.highThreshold,
      });
    } on PlatformException catch (_) {}
  }

  Future<CalibrationData> complete6SlapCalibration(List<double> samples) async {
    final validSamples = samples.where((s) => s >= 2.0).toList();

    if (validSamples.length < 4) {
      throw Exception('Not enough valid slaps (need at least 4)');
    }

    final average = validSamples.reduce((a, b) => a + b) / validSamples.length;

    final data = CalibrationData(
      lowThreshold: average * 1.3,
      mediumThreshold: average,
      highThreshold: average * 0.7,
      calibratedAt: DateTime.now(),
    );

    await _saveCalibration(data);

    try {
      await _channel.invokeMethod('setCalibration', {
        'lowThreshold': data.lowThreshold,
        'mediumThreshold': data.mediumThreshold,
        'highThreshold': data.highThreshold,
      });
    } on PlatformException catch (_) {}

    return data;
  }

  Future<void> syncCalibrationToNative() async {
    if (_calibrationData == null) return;

    try {
      await _channel.invokeMethod('setCalibration', {
        'lowThreshold': _calibrationData!.lowThreshold,
        'mediumThreshold': _calibrationData!.mediumThreshold,
        'highThreshold': _calibrationData!.highThreshold,
      });
    } on PlatformException catch (_) {}
  }

  Future<double?> getLastSoundLevel() async {
    try {
      final result = await _channel.invokeMethod<double>('getLastSoundLevel');
      return result;
    } catch (e) {
      return null;
    }
  }

  Future<void> setSoundThreshold(double thresholdDb) async {
    try {
      await _channel.invokeMethod('setSoundThreshold', {
        'threshold': thresholdDb,
      });
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setDouble('sound_threshold_db', thresholdDb);
    } on PlatformException catch (_) {}
  }

  Future<double> getSoundThreshold() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs?.getDouble('sound_threshold_db') ?? 75.0;
  }
}
