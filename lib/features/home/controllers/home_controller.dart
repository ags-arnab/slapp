// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import '../../../core/services/slap_service.dart';

class HomeController extends ChangeNotifier {
  final SlapService _slapService;

  HomeController({SlapService? slapService})
    : _slapService = slapService ?? SlapService();

  ServiceState _serviceState = const ServiceState();
  PermissionStatus _permissions = const PermissionStatus();
  bool _isLoading = true;
  String? _error;
  bool _isBatteryOptimized =
      true;

  double _manualThreshold = 10.0;
  bool _soundDetectionEnabled = true;
  bool _hasMicPermission = false;
  bool _doubleTapMode = false;
  bool _hasDndAccess = false;

  bool _useManualOverride = false;
  double _lowThreshold = 7.0;
  double _mediumThreshold = 5.0;
  double _highThreshold = 3.5;

  ServiceState get serviceState => _serviceState;
  PermissionStatus get permissions => _permissions;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get needsBatteryOptimization =>
      _isBatteryOptimized;

  bool get isEnabled => _serviceState.isEnabled;
  bool get isRunning => _serviceState.isRunning;
  bool get isDetecting => _serviceState.isDetecting;
  SlapAction get currentAction => _serviceState.action;
  double get sensitivity => _serviceState.sensitivity;

  double get manualThreshold => _manualThreshold;
  bool get soundDetectionEnabled => _soundDetectionEnabled;
  bool get hasMicPermission => _hasMicPermission;
  bool get doubleTapMode => _doubleTapMode;
  bool get hasDndAccess => _hasDndAccess;

  bool get useManualOverride => _useManualOverride;
  double get lowThreshold => _lowThreshold;
  double get mediumThreshold => _mediumThreshold;
  double get highThreshold => _highThreshold;

  Future<void> initialize() async {
    _slapService.onStateChanged = _onServiceStateChanged;
    _slapService.onPermissionResult = _onPermissionResult;

    await _loadState();
  }

  Future<void> _loadState() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _permissions = await _slapService.getPermissionStatus();
      _serviceState = await _slapService.getState();
      final isIgnoringOptimization = await _slapService
          .checkBatteryOptimization();
      _isBatteryOptimized = !isIgnoringOptimization;

      _manualThreshold = await _slapService.getManualThreshold();
      _soundDetectionEnabled = await _slapService.getSoundDetection();
      _hasMicPermission = await _slapService.hasSoundPermission();
      _doubleTapMode = await _slapService.getDoubleTapMode();
      _hasDndAccess = await _slapService.hasDndAccess();

      _useManualOverride = await _slapService.getUseManualOverride();
      _lowThreshold = await _slapService.getLowThreshold();
      _mediumThreshold = await _slapService.getMediumThreshold();
      _highThreshold = await _slapService.getHighThreshold();
    } catch (e) {
      _error = 'Failed to load service state';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _onServiceStateChanged(ServiceState state) {
    _serviceState = state;
    notifyListeners();
  }

  void _onPermissionResult(bool granted, PermissionStatus permissions) {
    _permissions = permissions;
    notifyListeners();

    if (granted) {
      _slapService.startService();
    }
  }

  Future<void> toggleEnabled() async {
    if (!_permissions.allGranted) {
      await requestPermissions();
      return;
    }

    final newEnabled = !_serviceState.isEnabled;

    if (newEnabled &&
        (_serviceState.action == SlapAction.silence ||
            _serviceState.action == SlapAction.silenceThenEnd)) {
      if (!_hasDndAccess) {
        _hasDndAccess = await _slapService.hasDndAccess();
        if (!_hasDndAccess) {
          await _slapService.requestDndAccess();
          _hasDndAccess = await _slapService.hasDndAccess();
        }
      }
    }

    if (newEnabled && !_serviceState.isRunning) {
      await _slapService.startService();
    }

    await _slapService.setEnabled(newEnabled);

    _serviceState = _serviceState.copyWith(isEnabled: newEnabled);
    notifyListeners();
  }

  Future<void> setAction(SlapAction action) async {
    if (action == SlapAction.silence || action == SlapAction.silenceThenEnd) {
      if (!_hasDndAccess) {
        _hasDndAccess = await _slapService.hasDndAccess();
        if (!_hasDndAccess) {
          await _slapService.requestDndAccess();
          _hasDndAccess = await _slapService.hasDndAccess();
        }
      }
    }

    await _slapService.setAction(action);
    _serviceState = _serviceState.copyWith(action: action);
    notifyListeners();
  }

  Future<void> setSensitivity(double value) async {
    _serviceState = _serviceState.copyWith(sensitivity: value);
    notifyListeners();
  }

  Future<void> commitSensitivity(double value) async {
    await _slapService.setSensitivity(value);
  }

  Future<void> requestPermissions() async {
    await _slapService.requestPermissions();
  }

  Future<void> requestDndAccess() async {
    await _slapService.requestDndAccess();
    await Future.delayed(const Duration(seconds: 1));
    _hasDndAccess = await _slapService.hasDndAccess();
    notifyListeners();
  }

  Future<void> requestBatteryOptimization() async {
    await _slapService.requestBatteryOptimization();
    await Future.delayed(const Duration(seconds: 1));
    final isIgnoring = await _slapService.checkBatteryOptimization();
    _isBatteryOptimized = !isIgnoring;
    notifyListeners();
  }

  Future<void> setManualThreshold(double value) async {
    _manualThreshold = value;
    notifyListeners();
  }

  Future<void> commitManualThreshold(double value) async {
    await _slapService.setManualThreshold(value);
  }

  Future<void> setSoundDetection(bool enabled) async {
    if (enabled && !_hasMicPermission) {
      await _slapService.requestPermissions();
      _hasMicPermission = await _slapService.hasSoundPermission();
      if (!_hasMicPermission) {
        return;
      }
    }

    await _slapService.setSoundDetection(enabled);
    _soundDetectionEnabled = enabled;
    notifyListeners();
  }

  Future<void> setDoubleTapMode(bool enabled) async {
    await _slapService.setDoubleTapMode(enabled);
    _doubleTapMode = enabled;
    notifyListeners();
  }

  Future<void> setUseManualOverride(bool enabled) async {
    await _slapService.setUseManualOverride(enabled);
    _useManualOverride = enabled;
    notifyListeners();
  }

  void setLowThresholdValue(double value) {
    _lowThreshold = value;
    notifyListeners();
  }

  Future<void> commitLowThreshold(double value) async {
    await _slapService.setLowThreshold(value);
  }

  void setMediumThresholdValue(double value) {
    _mediumThreshold = value;
    notifyListeners();
  }

  Future<void> commitMediumThreshold(double value) async {
    await _slapService.setMediumThreshold(value);
  }

  void setHighThresholdValue(double value) {
    _highThreshold = value;
    notifyListeners();
  }

  Future<void> commitHighThreshold(double value) async {
    await _slapService.setHighThreshold(value);
  }

  Future<void> refresh() async {
    await _loadState();
  }

  @override
  void dispose() {
    _slapService.onStateChanged = null;
    _slapService.onPermissionResult = null;
    super.dispose();
  }
}
