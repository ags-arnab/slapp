// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/slap_service.dart';
import '../../core/services/calibration_service.dart';
import '../../shared/widgets/widgets.dart';
import '../settings/calibration_screen.dart';
import 'controllers/home_controller.dart';
import 'widgets/home_header.dart';
import 'widgets/main_toggle_button.dart';
import 'widgets/action_card.dart';
import 'widgets/detection_settings_card.dart';
import 'widgets/how_it_works_card.dart';
import 'widgets/battery_warning_card.dart';
import 'widgets/dnd_warning_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final HomeController _controller;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;
  final SlapService _slapService = SlapService();
  final CalibrationService _calibrationService = CalibrationService();

  bool _useManualOverride = false;
  bool _isCalibrated = false;
  double _manualLowThreshold = 7.0;
  double _manualMediumThreshold = 5.0;
  double _manualHighThreshold = 3.5;
  double _calibratedLowThreshold = 7.0;
  double _calibratedMediumThreshold = 5.0;
  double _calibratedHighThreshold = 3.5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = HomeController();
    _controller.addListener(_onControllerChanged);
    _controller.initialize();
    refreshSettings();

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.refresh();
      refreshSettings();
    }
  }

  /// Reload detection settings - can be called externally when tab becomes active
  Future<void> refreshSettings() async {
    await _calibrationService.initialize();
    final useOverride = await _slapService.getUseManualOverride();
    final manualLow = await _slapService.getLowThreshold();
    final manualMedium = await _slapService.getMediumThreshold();
    final manualHigh = await _slapService.getHighThreshold();
    final calibrationData = _calibrationService.calibrationData;
    if (mounted) {
      setState(() {
        _useManualOverride = useOverride;
        _isCalibrated = _calibrationService.isCalibrated;
        _manualLowThreshold = manualLow;
        _manualMediumThreshold = manualMedium;
        _manualHighThreshold = manualHigh;
        _calibratedLowThreshold = calibrationData.lowThreshold;
        _calibratedMediumThreshold = calibrationData.mediumThreshold;
        _calibratedHighThreshold = calibrationData.highThreshold;
      });
    }
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: _controller.isLoading
            ? _buildLoading(colorScheme)
            : _buildContent(context, colorScheme),
      ),
    );
  }

  Widget _buildLoading(ColorScheme colorScheme) {
    return Center(child: CircularProgressIndicator(color: colorScheme.primary));
  }

  Widget _buildContent(BuildContext context, ColorScheme colorScheme) {
    final needsDnd =
        (_controller.currentAction == SlapAction.silence ||
            _controller.currentAction == SlapAction.silenceThenEnd) &&
        !_controller.hasDndAccess;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: HomeHeader(
            controller: _controller,
            pulseAnimation: _pulseAnimation,
          ),
        ),
        SliverToBoxAdapter(
          child: MainToggleButton(
            controller: _controller,
            pulseAnimation: _pulseAnimation,
          ),
        ),

        if (!_controller.permissions.allGranted)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: PermissionCard(
                permissions: _controller.permissions,
                onRequestPermissions: _controller.requestPermissions,
              ),
            ),
          ),

        if (needsDnd)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: DndWarningCard(
                onRequestDndAccess: () => _controller.requestDndAccess(),
              ),
            ),
          ),

        if (_controller.permissions.allGranted &&
            _controller.needsBatteryOptimization)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: BatteryWarningCard(
                onRequestOptimization: () =>
                    _controller.requestBatteryOptimization(),
              ),
            ),
          ),
        SliverToBoxAdapter(child: _buildControlsSection(context, colorScheme)),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Widget _buildControlsSection(BuildContext context, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Settings',
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ActionCard(controller: _controller),
          const SizedBox(height: 16),
          DetectionSettingsCard(
            useManualOverride: _useManualOverride,
            isCalibrated: _isCalibrated,
            manualLowThreshold: _manualLowThreshold,
            manualMediumThreshold: _manualMediumThreshold,
            manualHighThreshold: _manualHighThreshold,
            calibratedLowThreshold: _calibratedLowThreshold,
            calibratedMediumThreshold: _calibratedMediumThreshold,
            calibratedHighThreshold: _calibratedHighThreshold,
            slapService: _slapService,
            onCalibrate: () async {
              final result = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (context) => const CalibrationScreen(),
                ),
              );
              if (result == true) {
                refreshSettings();
              }
            },
            onManualOverrideChanged: (value) {
              setState(() => _useManualOverride = value);
              _slapService.setUseManualOverride(value);
            },
            onManualLowChanged: (v) =>
                setState(() => _manualLowThreshold = v),
            onManualMediumChanged: (v) =>
                setState(() => _manualMediumThreshold = v),
            onManualHighChanged: (v) =>
                setState(() => _manualHighThreshold = v),
          ),
          const SizedBox(height: 16),
          const HowItWorksCard(),
        ],
      ),
    );
  }
}
