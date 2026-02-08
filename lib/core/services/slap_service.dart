// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';

enum SlapAction {
  silence(0, 'Silence', 'Mute the incoming call ringer'),
  endCall(1, 'End Call', 'Reject the incoming call'),
  silenceThenEnd(2, 'Silence then End', 'First slap silences, second ends');

  const SlapAction(this.value, this.label, this.description);

  final int value;
  final String label;
  final String description;

  static SlapAction fromValue(int value) {
    return SlapAction.values.firstWhere(
      (action) => action.value == value,
      orElse: () => SlapAction.silence,
    );
  }
}

class ServiceState {
  final bool isRunning;
  final bool isEnabled;
  final bool isDetecting;
  final SlapAction action;
  final double sensitivity;
  final bool doubleTapMode;

  const ServiceState({
    this.isRunning = false,
    this.isEnabled = false,
    this.isDetecting = false,
    this.action = SlapAction.silence,
    this.sensitivity = 0.5,
    this.doubleTapMode = false,
  });

  factory ServiceState.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const ServiceState();

    return ServiceState(
      isRunning: map['isRunning'] as bool? ?? false,
      isEnabled: map['isEnabled'] as bool? ?? false,
      isDetecting: map['isDetecting'] as bool? ?? false,
      action: SlapAction.fromValue(map['action'] as int? ?? 0),
      sensitivity: (map['sensitivity'] as num?)?.toDouble() ?? 0.5,
      doubleTapMode: map['doubleTapMode'] as bool? ?? false,
    );
  }

  ServiceState copyWith({
    bool? isRunning,
    bool? isEnabled,
    bool? isDetecting,
    SlapAction? action,
    double? sensitivity,
    bool? doubleTapMode,
  }) {
    return ServiceState(
      isRunning: isRunning ?? this.isRunning,
      isEnabled: isEnabled ?? this.isEnabled,
      isDetecting: isDetecting ?? this.isDetecting,
      action: action ?? this.action,
      sensitivity: sensitivity ?? this.sensitivity,
      doubleTapMode: doubleTapMode ?? this.doubleTapMode,
    );
  }
}

class PermissionStatus {
  final bool phoneState;
  final bool answerCalls;
  final bool callPhone;
  final bool microphone;
  final bool notifications;

  const PermissionStatus({
    this.phoneState = false,
    this.answerCalls = false,
    this.callPhone = false,
    this.microphone = false,
    this.notifications = false,
  });

  factory PermissionStatus.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const PermissionStatus();

    return PermissionStatus(
      phoneState: map['phoneState'] as bool? ?? false,
      answerCalls: map['answerCalls'] as bool? ?? false,
      callPhone: map['callPhone'] as bool? ?? false,
      microphone: map['microphone'] as bool? ?? false,
      notifications: map['notifications'] as bool? ?? false,
    );
  }

  bool get allGranted => phoneState && answerCalls && notifications;
  bool get allGrantedWithMic => allGranted && microphone;
  bool get canSilence => phoneState;
  bool get canEndCall => phoneState && answerCalls;
  bool get canUseSoundDetection => microphone;
}

class SlapService {
  static final SlapService _instance = SlapService._internal();
  factory SlapService() => _instance;
  SlapService._internal();

  final MethodChannel _channel = const MethodChannel(AppConstants.channelName);

  void Function(ServiceState)? onStateChanged;
  void Function(bool granted, PermissionStatus permissions)? onPermissionResult;

  void initialize() {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onStateChanged':
        final state = ServiceState.fromMap(call.arguments as Map?);
        onStateChanged?.call(state);
      case 'onPermissionResult':
        if (call.arguments case final Map args) {
          final granted = args['granted'] as bool? ?? false;
          final permissions = PermissionStatus.fromMap(
            args['permissions'] as Map?,
          );
          onPermissionResult?.call(granted, permissions);
        }
    }
    return null;
  }

  Future<bool> startService() async {
    try {
      await _channel.invokeMethod('startService');
      return true;
    } on PlatformException catch (e) {
      _logError('startService', e);
      return false;
    }
  }

  Future<bool> stopService() async {
    try {
      await _channel.invokeMethod('stopService');
      return true;
    } on PlatformException catch (e) {
      _logError('stopService', e);
      return false;
    }
  }

  Future<bool> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod('setEnabled', {'enabled': enabled});
      return true;
    } on PlatformException catch (e) {
      _logError('setEnabled', e);
      return false;
    }
  }

  Future<bool> setAction(SlapAction action) async {
    try {
      await _channel.invokeMethod('setAction', {'action': action.value});
      return true;
    } on PlatformException catch (e) {
      _logError('setAction', e);
      return false;
    }
  }

  Future<bool> setSensitivity(double sensitivity) async {
    try {
      await _channel.invokeMethod('setSensitivity', {
        'sensitivity': sensitivity,
      });
      return true;
    } on PlatformException catch (e) {
      _logError('setSensitivity', e);
      return false;
    }
  }

  Future<bool> setDoubleTapMode(bool enabled) async {
    try {
      await _channel.invokeMethod('setDoubleTapMode', {'enabled': enabled});
      return true;
    } on PlatformException catch (e) {
      _logError('setDoubleTapMode', e);
      return false;
    }
  }

  Future<bool> getDoubleTapMode() async {
    try {
      final result = await _channel.invokeMethod('getDoubleTapMode');
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      _logError('getDoubleTapMode', e);
      return false;
    }
  }

  Future<ServiceState> getState() async {
    try {
      final result = await _channel.invokeMethod('getState');
      return ServiceState.fromMap(result as Map?);
    } on PlatformException catch (e) {
      _logError('getState', e);
      return const ServiceState();
    }
  }

  Future<void> requestPermissions() async {
    try {
      await _channel.invokeMethod('requestPermissions');
    } on PlatformException catch (e) {
      _logError('requestPermissions', e);
    }
  }

  Future<bool> checkPermissions() async {
    try {
      final result = await _channel.invokeMethod('checkPermissions');
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      _logError('checkPermissions', e);
      return false;
    }
  }

  Future<PermissionStatus> getPermissionStatus() async {
    try {
      final result = await _channel.invokeMethod('getPermissionStatus');
      return PermissionStatus.fromMap(result as Map?);
    } on PlatformException catch (e) {
      _logError('getPermissionStatus', e);
      return const PermissionStatus();
    }
  }

  Future<bool> checkBatteryOptimization() async {
    try {
      final result = await _channel.invokeMethod('checkBatteryOptimization');
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      _logError('checkBatteryOptimization', e);
      return false;
    }
  }

  Future<void> requestBatteryOptimization() async {
    try {
      await _channel.invokeMethod('requestBatteryOptimization');
    } on PlatformException catch (e) {
      _logError('requestBatteryOptimization', e);
    }
  }

  Future<bool> setManualThreshold(double threshold) async {
    try {
      await _channel.invokeMethod('setManualThreshold', {
        'threshold': threshold,
      });
      return true;
    } on PlatformException catch (e) {
      _logError('setManualThreshold', e);
      return false;
    }
  }

  Future<double> getManualThreshold() async {
    try {
      final result = await _channel.invokeMethod('getManualThreshold');
      return (result as num?)?.toDouble() ?? 10.0;
    } on PlatformException catch (e) {
      _logError('getManualThreshold', e);
      return 10.0;
    }
  }

  Future<bool> setSoundDetection(bool enabled) async {
    try {
      await _channel.invokeMethod('setSoundDetection', {'enabled': enabled});
      return true;
    } on PlatformException catch (e) {
      _logError('setSoundDetection', e);
      return false;
    }
  }

  Future<bool> getSoundDetection() async {
    try {
      final result = await _channel.invokeMethod('getSoundDetection');
      return result as bool? ?? true;
    } on PlatformException catch (e) {
      _logError('getSoundDetection', e);
      return true;
    }
  }

  Future<bool> setUseManualOverride(bool enabled) async {
    try {
      await _channel.invokeMethod('setUseManualOverride', {'enabled': enabled});
      return true;
    } on PlatformException catch (e) {
      _logError('setUseManualOverride', e);
      return false;
    }
  }

  Future<bool> getUseManualOverride() async {
    try {
      final result = await _channel.invokeMethod('getUseManualOverride');
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      _logError('getUseManualOverride', e);
      return false;
    }
  }

  Future<bool> setLowThreshold(double threshold) async {
    try {
      await _channel.invokeMethod('setLowThreshold', {'threshold': threshold});
      return true;
    } on PlatformException catch (e) {
      _logError('setLowThreshold', e);
      return false;
    }
  }

  Future<double> getLowThreshold() async {
    try {
      final result = await _channel.invokeMethod('getLowThreshold');
      return (result as num?)?.toDouble() ?? 7.0;
    } on PlatformException catch (e) {
      _logError('getLowThreshold', e);
      return 7.0;
    }
  }

  Future<bool> setMediumThreshold(double threshold) async {
    try {
      await _channel.invokeMethod('setMediumThreshold', {
        'threshold': threshold,
      });
      return true;
    } on PlatformException catch (e) {
      _logError('setMediumThreshold', e);
      return false;
    }
  }

  Future<double> getMediumThreshold() async {
    try {
      final result = await _channel.invokeMethod('getMediumThreshold');
      return (result as num?)?.toDouble() ?? 5.0;
    } on PlatformException catch (e) {
      _logError('getMediumThreshold', e);
      return 5.0;
    }
  }

  Future<bool> setHighThreshold(double threshold) async {
    try {
      await _channel.invokeMethod('setHighThreshold', {'threshold': threshold});
      return true;
    } on PlatformException catch (e) {
      _logError('setHighThreshold', e);
      return false;
    }
  }

  Future<double> getHighThreshold() async {
    try {
      final result = await _channel.invokeMethod('getHighThreshold');
      return (result as num?)?.toDouble() ?? 3.5;
    } on PlatformException catch (e) {
      _logError('getHighThreshold', e);
      return 3.5;
    }
  }

  Future<bool> hasSoundPermission() async {
    try {
      final result = await _channel.invokeMethod('hasSoundPermission');
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      _logError('hasSoundPermission', e);
      return false;
    }
  }

  Future<bool> hasDndAccess() async {
    try {
      final result = await _channel.invokeMethod('hasDndAccess');
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      _logError('hasDndAccess', e);
      return false;
    }
  }

  Future<void> requestDndAccess() async {
    try {
      await _channel.invokeMethod('requestDndAccess');
    } on PlatformException catch (e) {
      _logError('requestDndAccess', e);
    }
  }

  void _logError(String method, PlatformException e) {
    debugPrint('SlapService.$method error: ${e.message}');
  }
}
